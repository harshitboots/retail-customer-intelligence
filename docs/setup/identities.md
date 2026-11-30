# Identities, access and release process

Humans develop in Dev. Machines deploy and run Staging and Prod. No secrets are stored anywhere: Azure DevOps signs in through workload identity federation, and Unity Catalog reaches storage through managed identities (access connectors).

## Service principals

| Name | Type | Application ID | Purpose |
|---|---|---|---|
| `sp-retail-mlops-deploy` | Microsoft Entra ID | `9ed26fe7-9b77-4b88-999a-26b4fd9c9f55` | Azure DevOps deploys bundles to Staging and Prod as this identity. Staging jobs also run as it |
| `sp-retail-mlops-prod-train` | Databricks-managed | `f97b1dde-218b-41cd-95a0-6541f2e3e1c5` | Runs Prod ingestion, feature and training jobs. The **only** writer of Prod data and models |
| `sp-retail-mlops-prod-score` | Databricks-managed | `0501d46d-97a0-42b0-b2f9-333b3c608ae1` | Runs Prod batch scoring and serving. Uses features and models, writes predictions and monitoring |

Only the deploy identity exists in Entra ID, because Azure DevOps has to sign in with it. The Prod run identities only run jobs inside Databricks, so they are Databricks-managed and add nothing to Azure.

Human developers are in the account-level group **`retail-mlops-developers`**.

## Keyless sign-in from Azure DevOps

1. App registration `sp-retail-mlops-deploy` in the Britcore.AI Limited tenant. **No client secret.**
2. Federated credential `ado-sc-retail-mlops-deploy` on that app registration (issuer and subject from Azure DevOps).
3. Azure DevOps service connection **`sc-retail-mlops-deploy`**: Azure Resource Manager, workload identity federation (manual), not granted to all pipelines.
4. The `AzureCLI@2` task signs in as the app; the Databricks CLI reuses that sign-in (`DATABRICKS_AUTH_TYPE=azure-cli`).

## Azure roles

| Principal | Scope | Role | Why |
|---|---|---|---|
| `sp-retail-mlops-deploy` | `rg-retail-mlops-staging` | Reader | Azure CLI sign-in needs to see the subscription |
| `sp-retail-mlops-deploy` | `rg-retail-mlops-prod` | Reader | Same; cannot change anything in Azure |

No human has a data role on the Prod lake. The temporary data-admin role used for the one-off data seed was removed through Terraform.

## Workspace access (account console)

| Principal | Dev | Staging | Prod |
|---|---|---|---|
| `sp-retail-mlops-deploy` | – | Admin | Admin |
| `sp-retail-mlops-prod-train` | – | – | User |
| `sp-retail-mlops-prod-score` | – | – | User |

The deploy identity has the **Use** role on `sp-retail-mlops-prod-train` and `sp-retail-mlops-prod-score`, so it can deploy jobs that run as them. It does not have Manage on them.

## Unity Catalog grants (Terraform, `infra/envs/*/main.tf`)

Catalog-level and authoritative: anything not listed is revoked. Privileges are inherited by schemas, tables, volumes and models.

**`retail_ml_prod`**

| Principal | Privileges |
|---|---|
| `sp-retail-mlops-deploy` | USE CATALOG, USE SCHEMA, BROWSE, SELECT, READ VOLUME (read only) |
| `sp-retail-mlops-prod-train` | USE CATALOG, USE SCHEMA, SELECT, MODIFY, READ VOLUME, CREATE TABLE, CREATE MODEL, EXECUTE |
| `sp-retail-mlops-prod-score` | USE CATALOG, USE SCHEMA, SELECT, EXECUTE, MODIFY, CREATE TABLE |
| `retail-mlops-developers` | USE CATALOG, USE SCHEMA, BROWSE, SELECT, READ VOLUME (read only) |

**`retail_ml_staging`**

| Principal | Privileges |
|---|---|
| `sp-retail-mlops-deploy` | ALL PRIVILEGES |
| `retail-mlops-developers` | USE CATALOG, USE SCHEMA, BROWSE, SELECT, READ VOLUME (read only) |

The training job registers models itself, so models are owned by the training identity and nobody else can add versions to them.

## Release process

```
feat/* ──PR──▶ main ──auto──▶ Staging   (runs as sp-retail-mlops-deploy)
 (CI)                └─ tag v* ─▶ approval ─▶ Prod (runs as sp-retail-mlops-prod-train)
```

1. **Develop** on a `feat/*` branch in the Dev Git folder or locally. Deploy to Dev yourself (`dev` target, runs as you).
2. **Pull request** to `main` in Azure Repos. Branch policy: 1 reviewer, comments resolved, squash merge, **CI must pass** (`.azuredevops/ci.yml`: ruff, pytest, Terraform fmt and validate).
3. **Merge** → pipeline `cd` (`.azuredevops/cd.yml`) deploys the bundle to **Staging** and runs the smoke test.
4. **Release:** create tag `vX.Y.Z` on `main` (Repos → Tags). Pipeline `cd` starts the **Prod** stage, which waits for approval on the `prod` environment (24-hour timeout).
5. **Approve** → deploy to Prod and smoke test.

What is running in Prod is always a tag. The deployed code is visible read-only in the Prod workspace under `/Workspace/Shared/.bundle/retail-customer-intelligence/prod`.

## Run identity evidence (30 November 2026)

`SELECT * FROM retail_ml_<env>.monitoring.smoke_test` in each workspace. Screenshots are in `docs/evidence/`.

| env | run_as | Deployed by | Time (UTC) |
|---|---|---|---|
| dev | `harshit@britcore.ai` | Developer, from the Git folder | 18:35:57 |
| staging | `9ed26fe7-9b77-4b88-999a-26b4fd9c9f55` (sp-retail-mlops-deploy) | `cd` pipeline on merge to `main` | 21:40:14 |
| prod | `f97b1dde-218b-41cd-95a0-6541f2e3e1c5` (sp-retail-mlops-prod-train) | `cd` pipeline from tag `v0.1.0`, after approval | 21:56:11 |
