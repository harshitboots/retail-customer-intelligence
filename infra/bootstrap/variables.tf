variable "subscription_id" {
  type        = string
  description = "Azure subscription for the demo"
}

variable "location" {
  type    = string
  default = "uksouth"
}

variable "resource_group_name" {
  type    = string
  default = "rg-retail-mlops-tfstate"
}

variable "tags" {
  type = map(string)
  default = {
    project    = "retail-customer-intelligence"
    owner      = "harshit"
    managed_by = "terraform"
    env        = "shared"
  }
}
