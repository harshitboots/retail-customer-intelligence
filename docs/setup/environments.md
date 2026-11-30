# Environments

Three Azure Databricks workspaces in UK South, all attached to one regional Unity Catalog metastore (`metastore_azure_uksouth`). This follows the Databricks MLOps reference architecture ("deploy code").

Infrastructure is defined in Terraform (`infra/`). Workloads are defined as a Databricks Asset Bundle (`databricks.yml`, `resources/`).

## Environment summary

| | Dev | Staging | Prod |
|---|---|---|---|
| Resource group | `rg-retail-mlops-dev` | `rg-retail-mlops-staging` | `rg-retail-mlops-prod` |
| Workspace | `dbw-retail-mlops-dev` | `dbw-retail-mlops-staging` | `dbw-retail-mlops-prod` |
| Workspace URL | `adb-7405606371135349.9.azuredatabricks.net` | `adb-7405614495172407.7.azuredatabricks.net` | `adb-7405616309824361.1.azuredatabricks.net` |
| Workspace ID | `7405606371135349` | `7405614495172407` | `7405616309824361` |
| Lake (ADLS Gen2) | `stretailmlopsdev7128` | `stretailmlopsstagingvn60` | `stretailmlopsprod9y5r` |
| Access connector | `ac-retail-mlops-dev` | `ac-retail-mlops-staging` | `ac-retail-mlops-prod` |
| Catalog | `retail_ml_dev` | `retail_ml_staging` | `retail_ml_prod` |
| Unity Catalog setup | Manual (UI), to be brought under Terraform | Terraform | Terraform |
| How code arrives | Git folder (developers) | CD pipeline (service principal) | CD pipeline after approval (service principal) |

Terraform state: storage account `stretailmlopstfodjzo`, container `tfstate`, one key per environment (`dev.tfstate`, `staging.tfstate`, `prod.tfstate`). Entra ID access only, no access keys, versioning and 30-day soft delete.

## Data access model

Prod is the single source of truth for data. Lower environments read Prod data read-only and write only to their own catalog. This matches the reference architecture and how lower environments consume Prod data at work. The source data is pseudonymised (`user_id` is an opaque number).

| Workspace | Reads | Writes |
|---|---|---|
| Dev | `retail_ml_prod` (read-only binding), `retail_ml_dev` | `retail_ml_dev` only |
| Staging | `retail_ml_prod` (read-only binding), `retail_ml_staging` | `retail_ml_staging` only |
| Prod | `retail_ml_prod` | `retail_ml_prod`, by Prod service principals only |

- Each catalog is `ISOLATED` (workspace-bound). `retail_ml_prod` also has read-only bindings to the Dev and Staging workspaces (`infra/envs/prod/main.tf`).
- No human has write access to Prod storage. Unity Catalog reaches it only through the access connector's managed identity.
- Every query is audited in Unity Catalog system tables.

## Verification evidence (30 November 2026)

Run from the **Dev** workspace SQL Editor. Screenshots are in `docs/evidence/`.

| Test | Statement | Result | Proves |
|---|---|---|---|
| A | `SHOW SCHEMAS IN retail_ml_prod` | Schemas listed: `bronze`, `features`, `ml`, `monitoring`, `raw`, `silver` | Dev can read Prod |
| B | `CREATE TABLE retail_ml_prod.monitoring.write_test (x INT)` | `Catalog 'retail_ml_prod' has been designated as read-only in current workspace` | Dev cannot write Prod |
| C | `SHOW SCHEMAS IN retail_ml_staging` | `Catalog 'retail_ml_staging' is not accessible in current workspace` | Environment outputs stay isolated |

## Source data seed (one-off)

The seven REES46 monthly files (October 2019 to April 2020, `.csv.gz`) were first uploaded to the Dev landing volume, then copied into Prod landing as the single source of truth.

1. Temporarily bound `retail_ml_dev` to the Prod workspace, **read-only**.
2. Ran `00_bootstrap_copy_raw_to_prod` in the Prod workspace: copied `/Volumes/retail_ml_dev/raw/landing/` to `/Volumes/retail_ml_prod/raw/landing/`.
3. Removed the temporary binding.
4. Removed the temporary *Storage Blob Data Contributor* role of the human data admin on the Prod lake through Terraform (`data_admin_object_ids = []`).

The Dev copy of the raw files is kept for now and will be deleted once Prod ingestion runs.

## Change process

`feat/*` branch → pull request to `main` in Azure Repos (branch policy: 1 reviewer, comments resolved, squash merge, **CI must pass**) → merge. CD to Staging and Prod is added in Part 2.
