module "environment" {
  source = "../../modules/environment"

  environment           = "staging"
  data_admin_object_ids = var.data_admin_object_ids

  tags = {
    project = "retail-customer-intelligence"
    owner   = "harshit"
  }
}
