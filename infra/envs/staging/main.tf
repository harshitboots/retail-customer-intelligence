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
}
