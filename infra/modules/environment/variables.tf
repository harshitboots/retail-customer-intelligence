variable "environment" {
  type        = string
  description = "Environment name: dev, staging or prod"

  validation {
    condition     = contains(["dev", "staging", "prod"], var.environment)
    error_message = "environment must be dev, staging or prod."
  }
}

variable "name_prefix" {
  type        = string
  description = "Prefix used in every resource name"
  default     = "retail-mlops"
}

variable "location" {
  type    = string
  default = "uksouth"
}

variable "data_admin_object_ids" {
  type        = list(string)
  description = "Entra object IDs (users or principals) allowed to upload and read files in this environment's storage"
  default     = []
}

variable "tags" {
  type    = map(string)
  default = {}
}
