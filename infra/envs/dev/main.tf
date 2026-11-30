module "environment" {
  source = "../../modules/environment"

  environment           = "dev"
  data_admin_object_ids = var.data_admin_object_ids

  tags = {
    project = "retail-customer-intelligence"
    owner   = "harshit"
  }
}
