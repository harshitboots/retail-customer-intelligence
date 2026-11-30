output "resource_group_name" {
  value = azurerm_resource_group.this.name
}

output "workspace_name" {
  value = azurerm_databricks_workspace.this.name
}

output "workspace_resource_id" {
  value = azurerm_databricks_workspace.this.id
}

output "workspace_id" {
  description = "Numeric Databricks workspace ID (used for Unity Catalog bindings)"
  value       = azurerm_databricks_workspace.this.workspace_id
}

output "workspace_url" {
  value = "https://${azurerm_databricks_workspace.this.workspace_url}"
}

output "storage_account_name" {
  value = azurerm_storage_account.lake.name
}

output "managed_storage_url" {
  value = "abfss://${azurerm_storage_container.managed.name}@${azurerm_storage_account.lake.name}.dfs.core.windows.net/"
}

output "landing_storage_url" {
  value = "abfss://${azurerm_storage_container.landing.name}@${azurerm_storage_account.lake.name}.dfs.core.windows.net/"
}

output "access_connector_id" {
  value = azurerm_databricks_access_connector.this.id
}
