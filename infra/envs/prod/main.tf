locals {
  # Numeric workspace IDs (not secret). Dev and Staging READ Prod data;
  # only Prod identities write it - see docs/setup/environments.md
  dev_workspace_id     = 7405606371135349
  staging_workspace_id = 7405614495172407

  # Service principal application IDs (not secret) - see docs/setup/identities.md
  sp_deploy     = "9ed26fe7-9b77-4b88-999a-26b4fd9c9f55"
  sp_prod_train = "f97b1dde-218b-41cd-95a0-6541f2e3e1c5"
  sp_prod_score = "0501d46d-97a0-42b0-b2f9-333b3c608ae1"

  # Account-level group for human developers
  developers = "retail-mlops-developers"
}

module "environment" {
  source = "../../modules/environment"

  environment           = "prod"
  data_admin_object_ids = var.data_admin_object_ids

  tags = {
    project = "retail-customer-intelligence"
    owner   = "harshit"
  }
}

module "unity_catalog" {
  source = "../../modules/unity_catalog"

  environment             = "prod"
  storage_account_name    = module.environment.storage_account_name
  access_connector_id     = module.environment.access_connector_id
  read_only_workspace_ids = [local.dev_workspace_id, local.staging_workspace_id]

  catalog_grants = {
    # Deploy identity: read Prod data (Staging integration tests read Prod), no writes
    (local.sp_deploy) = ["USE_CATALOG", "USE_SCHEMA", "BROWSE", "SELECT", "READ_VOLUME"]

    # Training identity: the ONLY writer of Prod data and models (ingestion, features, training)
    (local.sp_prod_train) = [
      "USE_CATALOG", "USE_SCHEMA", "SELECT", "MODIFY", "READ_VOLUME",
      "CREATE_TABLE", "CREATE_MODEL", "EXECUTE",
    ]

    # Scoring identity: use features and models, write predictions and monitoring tables
    (local.sp_prod_score) = ["USE_CATALOG", "USE_SCHEMA", "SELECT", "EXECUTE", "MODIFY", "CREATE_TABLE"]

    # Developers: READ-ONLY on Prod (EDA and training in Dev read Prod data)
    (local.developers) = ["USE_CATALOG", "USE_SCHEMA", "BROWSE", "SELECT", "READ_VOLUME"]
  }
}