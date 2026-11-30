terraform {
  backend "azurerm" {
    resource_group_name  = "rg-retail-mlops-tfstate"
    storage_account_name = "stretailmlopstfodjzo"
    container_name       = "tfstate"
    key                  = "dev.tfstate"
    use_azuread_auth     = true
  }
}
