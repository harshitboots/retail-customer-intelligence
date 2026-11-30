# Dev Unity Catalog setup (manual, via UI)

**Environment:** Dev
**Workspace:** `dbw-retail-mlops-dev` (resource group `rg-retail-mlops-dev`, UK South)
**Metastore:** `metastore_azure_uksouth`
**Built:** 30 November 2026, manually through the Databricks UI
**Status:** To be codified in Terraform and reused for Staging and Prod. Use this file as the checklist for whether the code reproduces everything.

---

## 1. What Terraform already created (`infra/envs/dev`)

| Resource | Name | Purpose |
|---|---|---|
| Resource group | `rg-retail-mlops-dev` | Isolates the Dev environment |
| Databricks workspace (Premium) | `dbw-retail-mlops-dev` | Dev workspace |
| Managed resource group | `rg-retail-mlops-dev-dbw-managed` | Databricks-owned resources, predictable name |
| ADLS Gen2 storage account | `stretailmlopsdev7128` | Dev lake (hierarchical namespace on, no access keys, TLS 1.2) |
| Container | `managed` | Unity Catalog managed tables, volumes and models |
| Container | `landing` | Raw REES46 source files |
| Access connector | `ac-retail-mlops-dev` | System-assigned managed identity used by Unity Catalog |
| Role assignment | Storage Blob Data Contributor | Access connector → dev lake |
| Role assignment | Storage Blob Data Contributor | Data admin (me) → dev lake, for uploading source files |

---

## 2. Storage credential

| Setting | Value |
|---|---|
| Name | `cred_retail_mlops_dev` |
| Type | Azure Managed Identity |
| Access connector ID | `/subscriptions/<subscription-id>/resourceGroups/rg-retail-mlops-dev/providers/Microsoft.Databricks/accessConnectors/ac-retail-mlops-dev` |
| User-assigned identity | None (system-assigned) |
| Read only | No |
| Comment | Dev lake access via ac-retail-mlops-dev |

**Why:** Unity Catalog never holds storage keys. Access goes through the connector's managed identity.

---

## 3. External locations

| Name | URL | Credential | Comment |
|---|---|---|---|
| `loc_retail_mlops_dev_managed` | `abfss://managed@stretailmlopsdev7128.dfs.core.windows.net/` | `cred_retail_mlops_dev` | Dev catalog managed storage |
| `loc_retail_mlops_dev_landing` | `abfss://landing@stretailmlopsdev7128.dfs.core.windows.net/` | `cred_retail_mlops_dev` | Dev raw source files |

**Test connection result (both):** Read, List, Write, Delete, Path Exists and Hierarchical Namespace all succeeded.

**File events:** disabled on purpose. The source data arrives as monthly batch files, so Auto Loader directory listing is enough. Enabling file events would need extra roles on the access connector (Storage Account Contributor, EventGrid EventSubscription Contributor, Storage Queue Data Contributor) and the `Microsoft.EventGrid` resource provider. Principle: least privilege until a feature needs it.

**Note:** use the `abfss://<container>@<account>.dfs.core.windows.net/` format. The portal's `https://...blob.core.windows.net` URL is not accepted.

---

## 4. Catalog

| Setting | Value |
|---|---|
| Name | `retail_ml_dev` |
| Type | Standard |
| Managed location | `abfss://managed@stretailmlopsdev7128.dfs.core.windows.net/retail_ml_dev` |
| Comment | Retail customer intelligence - Dev. Deterministic customer-level sample of public REES46 events. No real customer data. |
| Workspace binding | "All workspaces have access" **off**. Bound only to `dbw-retail-mlops-dev` (Read & Write) |
| Owner | Me (to move to a group or service principal later) |

**Tags:**

| Key | Value |
|---|---|
| project | retail-customer-intelligence |
| environment | dev |
| owner | harshit |
| data_classification | public-sample |
| managed_by | manual-ui |

**Access model by environment:**

| Environment | Who can read |
|---|---|
| Dev | Developers group (open for development; data is a public sample) |
| Staging | CI/deployment principal; developers can read test results |
| Prod | Training and scoring principals only. No human read on customer-level data |

---

## 5. Schemas and volume

Run in the SQL Editor (Serverless Starter Warehouse):

```sql
USE CATALOG retail_ml_dev;

CREATE SCHEMA IF NOT EXISTS raw        COMMENT 'Landing volume for raw REES46 source files';
CREATE SCHEMA IF NOT EXISTS bronze     COMMENT 'Source rows as ingested, with file lineage';
CREATE SCHEMA IF NOT EXISTS silver     COMMENT 'Cleaned, typed, UTC events and quarantined rejects';
CREATE SCHEMA IF NOT EXISTS features   COMMENT 'Point-in-time customer feature snapshots and labels';
CREATE SCHEMA IF NOT EXISTS ml         COMMENT 'Registered models, predictions and evaluations';
CREATE SCHEMA IF NOT EXISTS monitoring COMMENT 'Quality, drift, alerts and release manifests';

-- External volume: raw files stay in our own landing container
CREATE EXTERNAL VOLUME IF NOT EXISTS raw.landing
  LOCATION 'abfss://landing@stretailmlopsdev7128.dfs.core.windows.net/rees46'
  COMMENT 'Raw REES46 monthly CSV files';
```

**Verified:**
- `SHOW SCHEMAS` → `bronze`, `default`, `features`, `information_schema`, `ml`, `monitoring`, `raw`, `silver`
- `SHOW VOLUMES IN retail_ml_dev.raw` → `landing`

| Schema | Holds |
|---|---|
| `raw` | Landing volume over the raw REES46 files |
| `bronze` | Source rows as ingested, plus file lineage |
| `silver` | Cleaned, typed, UTC-parsed events, plus quarantined rejects |
| `features` | Customer snapshot feature table (user_id + as_of) and labels |
| `ml` | Registered models, predictions, evaluation results |
| `monitoring` | Drift and quality metrics, alerts, release manifests |

**Why the volume is external:** dropping it removes only the Unity Catalog pointer; the raw files survive. Bronze onwards are managed tables in the `managed` container.

---

## 6. Housekeeping still to do

- [ ] Remove leftover metastore objects from the deleted workspace `dbw-retail-mlops-demo` (catalog, external location and credential named `dbw_retail_mlops_demo`).
- [ ] Leave the `databricks_demo_1` objects alone; they belong to the MIA trial workspace.
- [ ] Create the `retail-mlops-developers` group and grant it USE CATALOG, USE SCHEMA, SELECT and READ VOLUME on `retail_ml_dev`.
- [ ] Move catalog ownership from my user to a group or service principal.
- [ ] Once Prod exists, move the full raw files to Prod's landing area and keep only the deterministic customer sample in Dev.
- [ ] Codify sections 2–5 in Terraform, change the `managed_by` tag to `terraform`, and reuse for Staging and Prod.


## 7. prod details 
	| Dev | Staging | Prod
---|---|---|---
Workspace	| adb-7405606371135349.9 | adb-7405614495172407.7 | adb-7405616309824361.1
Lake	| stretailmlopsdev7128 | stretailmlopsstagingvn60 | stretailmlopsprod9y5r
Connector	| ac-retail-mlops-dev | ac-retail-mlops-staging | ac-retail-mlops-prod