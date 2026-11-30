locals {
  catalog_name = "retail_ml_${var.environment}"
  base         = "retail_mlops_${var.environment}"
  lake         = "${var.storage_account_name}.dfs.core.windows.net"
}

# ---------- Identity Unity Catalog uses to reach this environment's lake ----------
resource "databricks_storage_credential" "lake" {
  name    = "cred_${local.base}"
  comment = "${var.environment} lake access via access connector (managed by Terraform)"

  azure_managed_identity {
    access_connector_id = var.access_connector_id
  }
}

# ---------- Governed storage paths ----------
resource "databricks_external_location" "managed" {
  name            = "loc_${local.base}_managed"
  url             = "abfss://managed@${local.lake}/"
  credential_name = databricks_storage_credential.lake.name
  comment         = "${var.environment} catalog managed storage"
}

resource "databricks_external_location" "landing" {
  name            = "loc_${local.base}_landing"
  url             = "abfss://landing@${local.lake}/"
  credential_name = databricks_storage_credential.lake.name
  comment         = "${var.environment} raw source files"
}

# ---------- Catalog: isolated, i.e. bound to the creating workspace ----------
resource "databricks_catalog" "this" {
  name           = local.catalog_name
  storage_root   = "abfss://managed@${local.lake}/${local.catalog_name}"
  isolation_mode = "ISOLATED"
  comment        = "Retail customer intelligence - ${var.environment}"

  properties = {
    project     = "retail-customer-intelligence"
    environment = var.environment
    managed_by  = "terraform"
  }

  depends_on = [databricks_external_location.managed]
}

# Extra READ-ONLY bindings (e.g. Prod catalog visible to Dev and Staging).
# The creating workspace is bound read-write automatically.
resource "databricks_workspace_binding" "read_only" {
  for_each = toset([for id in var.read_only_workspace_ids : tostring(id)])

  securable_name = databricks_catalog.this.name
  securable_type = "catalog"
  workspace_id   = tonumber(each.value)
  binding_type   = "BINDING_TYPE_READ_ONLY"
}

# ---------- Schemas ----------
resource "databricks_schema" "this" {
  for_each = var.schemas

  catalog_name = databricks_catalog.this.name
  name         = each.key
  comment      = each.value
}

# ---------- External landing volume: raw files stay in our own container ----------
resource "databricks_volume" "landing" {
  name             = "landing"
  catalog_name     = databricks_catalog.this.name
  schema_name      = databricks_schema.this["raw"].name
  volume_type      = "EXTERNAL"
  storage_location = "abfss://landing@${local.lake}/rees46"
  comment          = "Raw REES46 monthly CSV files"

  depends_on = [databricks_external_location.landing]
}

# ---------- Data access: catalog-level grants (inherited by schemas, tables, volumes, models) ----------
resource "databricks_grants" "catalog" {
  count   = length(var.catalog_grants) > 0 ? 1 : 0
  catalog = databricks_catalog.this.name

  dynamic "grant" {
    for_each = var.catalog_grants
    content {
      principal  = grant.key
      privileges = grant.value
    }
  }
}
