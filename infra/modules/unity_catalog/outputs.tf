output "catalog_name" {
  value = databricks_catalog.this.name
}

output "landing_volume_path" {
  value = "/Volumes/${databricks_catalog.this.name}/raw/landing"
}
