variable "environment" {
  type        = string
  description = "dev, staging or prod"
}

variable "storage_account_name" {
  type        = string
  description = "ADLS Gen2 account created by the environment module"
}

variable "access_connector_id" {
  type        = string
  description = "Azure resource ID of the environment's Databricks access connector"
}

variable "read_only_workspace_ids" {
  type        = list(number)
  description = "Other workspaces that may READ this catalog (e.g. Dev and Staging reading Prod)"
  default     = []
}

variable "schemas" {
  type = map(string)
  default = {
    raw        = "Landing volume for raw REES46 source files"
    bronze     = "Source rows as ingested, with file lineage"
    silver     = "Cleaned, typed, UTC events and quarantined rejects"
    features   = "Point-in-time customer feature snapshots and labels"
    ml         = "Registered models, predictions and evaluations"
    monitoring = "Quality, drift, alerts and release manifests"
  }
}

variable "catalog_grants" {
  type        = map(list(string))
  description = "Principal (application ID, user or group) => catalog-level privileges. Authoritative: anything not listed is revoked."
  default     = {}
}
