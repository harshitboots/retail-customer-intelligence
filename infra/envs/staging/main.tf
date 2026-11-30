locals {
  # Service principal application IDs (not secret) - see docs/setup/identities.md
  sp_deploy = "9ed26fe7-9b77-4b88-999a-26b4fd9c9f55"

  # Account-level group for human developers
  developers = "retail-mlops-developers"
}

module "environment" {
  source = "../../modules/environment"

  environment           = "staging"
  data_admin_object_ids = var.data_admin_object_ids

  tags = {
    project = "retail-customer-intelligence"
    owner   = "harshit"
  }
}

module "unity_catalog" {
  source = "../../modules/unity_catalog"

  environment          = "staging"
  storage_account_name = module.environment.storage_account_name
  access_connector_id  = module.environment.access_connector_id

  catalog_grants = {
    # Staging jobs are deployed and run by the deploy identity
    (local.sp_deploy) = ["ALL_PRIVILEGES"]

    # Developers can read Staging test results (read-only)
    (local.developers) = ["USE_CATALOG", "USE_SCHEMA", "BROWSE", "SELECT", "READ_VOLUME"]
  }
}