locals {
  # Numeric workspace IDs (not secret). Dev and Staging READ Prod data;
  # only Prod identities write it - see docs/setup/environments.md
  dev_workspace_id     = 7405606371135349
  staging_workspace_id = 7405614495172407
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
}
