locals {
  base         = "${var.name_prefix}-${var.environment}"
  storage_stub = "st${replace(var.name_prefix, "-", "")}${var.environment}"

  tags = merge(var.tags, {
    environment = var.environment
    managed_by  = "terraform"
  })
}

resource "random_string" "suffix" {
  length  = 4
  special = false
  upper   = false
}

# ---------- Resource group ----------
resource "azurerm_resource_group" "this" {
  name     = "rg-${local.base}"
  location = var.location
  tags     = local.tags
}

# ---------- Databricks workspace ----------
resource "azurerm_databricks_workspace" "this" {
  name                        = "dbw-${local.base}"
  resource_group_name         = azurerm_resource_group.this.name
  location                    = azurerm_resource_group.this.location
  sku                         = "premium"
  managed_resource_group_name = "rg-${local.base}-dbw-managed"
  tags                        = local.tags
}

# ---------- ADLS Gen2 storage for Unity Catalog ----------
resource "azurerm_storage_account" "lake" {
  name                            = "${local.storage_stub}${random_string.suffix.result}"
  resource_group_name             = azurerm_resource_group.this.name
  location                        = azurerm_resource_group.this.location
  account_tier                    = "Standard"
  account_replication_type        = "LRS"
  is_hns_enabled                  = true
  min_tls_version                 = "TLS1_2"
  shared_access_key_enabled       = false
  allow_nested_items_to_be_public = false
  tags                            = local.tags
}

# Catalog-managed tables, volumes and models
resource "azurerm_storage_container" "managed" {
  name                  = "managed"
  storage_account_id    = azurerm_storage_account.lake.id
  container_access_type = "private"
}

# Raw source files (REES46 monthly CSVs)
resource "azurerm_storage_container" "landing" {
  name                  = "landing"
  storage_account_id    = azurerm_storage_account.lake.id
  container_access_type = "private"
}

# ---------- Access connector: identity Unity Catalog uses to reach storage ----------
resource "azurerm_databricks_access_connector" "this" {
  name                = "ac-${local.base}"
  resource_group_name = azurerm_resource_group.this.name
  location            = azurerm_resource_group.this.location
  tags                = local.tags

  identity {
    type = "SystemAssigned"
  }
}

resource "azurerm_role_assignment" "connector_blob" {
  scope                = azurerm_storage_account.lake.id
  role_definition_name = "Storage Blob Data Contributor"
  principal_id         = azurerm_databricks_access_connector.this.identity[0].principal_id
}

# ---------- Human / pipeline data admins (e.g. you, for uploading source files) ----------
resource "azurerm_role_assignment" "data_admins" {
  for_each             = toset(var.data_admin_object_ids)
  scope                = azurerm_storage_account.lake.id
  role_definition_name = "Storage Blob Data Contributor"
  principal_id         = each.value
}
