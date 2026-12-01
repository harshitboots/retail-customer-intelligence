# Retail repeat-purchase MLOps on Azure Databricks

An end-to-end MLOps reference implementation: a data scientist's model goes from a Dev notebook to a
governed, monitored, auditable production service. No hand-copied model files, no secrets, no manual
deployments.

The model (will a customer buy again in the next 14 days?) is deliberately ordinary. **The point of
this repo is the route to production around it**, which any future model can reuse.

---

## What this demonstrates

| Capability | How it is done here |
|---|---|
| Infrastructure as code | Terraform for 3 isolated environments (Dev, Staging, Prod), remote state, reusable modules |
| Governance | Unity Catalog: one catalog per environment, workspace bindings, grants managed in code |
| Realistic data access | Dev and Staging read **Prod data read-only**; they can never write to it |
| Identity | Service principals per duty (deploy / train / score); pipelines use **workload identity federation**, no client secrets |
| CI | Lint (ruff), unit tests (pytest), Terraform fmt + validate on every PR |
| CD | `main` → Staging automatically; tag `v*` → Prod after **human approval** |
| Model handoff | Data scientist freezes the recipe in `config/model.yml`; Prod **retrains** from it |
| Release gates | Must beat a recency baseline, bootstrap confidence interval above 0, **reproducibility within 0.005** of Dev |
| Traceability | Every prediction → model version → release → Git commit, in `monitoring.release_manifest` |
| Monitoring | Weekly scoring, evaluation only on **matured labels**, PSI drift, alerts, ops dashboard |
| Model lifecycle | MLflow in Unity Catalog with `Champion` / `Challenger` aliases |

---

## Architecture

```
                 Azure DevOps (Repos + Pipelines)
   feature branch ──PR──► CI (ruff · pytest · terraform validate)
                            │ squash merge to main
                            ▼
                   CD: deploy bundle ──► STAGING  (automatic)
                            │ tag v*  +  approval on environment "prod"
                            ▼
                   CD: deploy bundle ──► PROD

 ┌────────────── DEV ──────────────┐ ┌──────── STAGING ────────┐ ┌────────────── PROD ──────────────┐
 │ retail_ml_dev                   │ │ retail_ml_staging        │ │ retail_ml_prod                   │
 │ notebooks, experiments,         │ │ same code, same jobs,    │ │ bronze → silver → features       │
 │ model recipe frozen in          │ │ end-to-end test of the   │ │ retrain from model.yml           │
 │ config/model.yml                │ │ release                  │ │ gates → Champion → weekly score  │
 └──────────────┬──────────────────┘ └────────────┬────────────┘ │ monitoring + dashboard           │
                │       read-only binding          │              └────────────────┬─────────────────┘
                └──────────────────────────────────┴──── retail_ml_prod ◄──────────┘
```

Pattern: Databricks **"deploy code"**. Code is promoted, and each environment trains on its own
access path. The model artefact is never copied between environments.

---

## The handoff contract: `config/model.yml`

This is the single interface between data science and the platform.

| Section | Owned by | Contents |
|---|---|---|
| `model` / `data` | Data science | Model name, feature table, label |
| `training` | Data science | Frozen algorithm parameters, features, time splits, seed, Dev metrics |
| `gates` | Data science + MLOps | Primary metric, capacity, baseline to beat, reproducibility tolerance |
| `monitoring` | MLOps | Quality floor vs Dev, PSI threshold, drift features, reference weeks |

A new model reuses the same pipelines. It ships its own notebook and its own `model.yml`.

---

## Repository layout

```
infra/
  bootstrap/                 Terraform state storage (no shared keys, versioned, soft delete)
  modules/environment/       Resource group, workspace, ADLS Gen2, access connector
  modules/unity_catalog/     Credential, external locations, catalog, bindings, schemas, grants
  envs/{dev,staging,prod}/   One root module per environment
databricks.yml               Asset Bundle: targets dev / staging / prod, variables, run_as
resources/                   Jobs: smoke_test, data_pipeline, training, weekly_cycle
notebooks/
  01_inventory               Profile the raw data
  02_bronze_ingest           Raw → bronze, data contract, SHA-256 file manifest, idempotent
  03_silver_events           Typed, UTC, validated, quarantine with reasons, reconciliation gate
  04_features_labels         Point-in-time features, 14-day labels, leakage gates
  05_train_experiments       Dev experiments, freeze the recipe
  05b_overnight_search       Wider search, leaderboard + backtests
  06_train_register          Retrain from model.yml, gates, register, Champion, release manifest
  07_weekly_cycle            Score, evaluate matured labels, PSI drift, alerts
  08_challenger              Retrain on newer data, paired comparison, Challenger alias only
config/model.yml             Handoff contract
src/jobs/smoke_test.py       Post-deploy smoke test
tests/                       Bundle and config tests
.azuredevops/                ci.yml, cd.yml, templates/bundle-deploy.yml
docs/                        Setup, operations runbook, model card
```

---

## Data

Public REES46 multi-category e-commerce event log, Oct 2019 to Apr 2020: about **412 million events**
(view, cart, purchase) across 7 monthly files.

| Layer | Schema | Guarantees |
|---|---|---|
| Raw | `raw.landing` volume | Files exactly as received |
| Bronze | `bronze` | Data contract, lineage columns, SHA-256 manifest, idempotent reloads |
| Silver | `silver` | Typed, UTC, validated; 226 rejects quarantined with reasons; row counts reconcile 100% |
| Features | `features` | Weekly Monday cutoffs, 30-day window before cutoff, label window [cutoff, cutoff + 14 days) |

Leakage protection: features only use events **before** the cutoff, and labels only **after** it.
Gates in notebook 04 fail the job if this is violated.

---

## Results (Prod, release v5.0.1, model version 3)

| Metric | Value |
|---|---|
| Holdout precision@10% | 0.527 |
| Recency baseline precision@10% | 0.356 |
| Gain vs baseline | +17.1 points (bootstrap 95% CI excludes 0) |
| Reproducibility vs Dev | 0.00109 (gate 0.005) |

---

## Running it

| Action | How |
|---|---|
| Change code | Branch from up-to-date `main` → PR → CI must pass → 1 reviewer → squash merge |
| Release to Staging | Automatic on merge to `main` |
| Release to Prod | Create tag `vX.Y.Z` on `main` → approve the `prod` stage in Azure DevOps |
| Weekly scoring | Job `weekly_cycle` (parameter `simulated_now` replays history week by week) |
| Day-to-day operations | See [docs/operations/runbook.md](docs/operations/runbook.md) |

First-time environment setup: [docs/setup/environments.md](docs/setup/environments.md),
[docs/setup/identities.md](docs/setup/identities.md),
[docs/setup/dev-unity-catalog.md](docs/setup/dev-unity-catalog.md).

---

## Known limitations and next phase

**Known limitations**
- PSI uses quantile bins. Discrete count features (e.g. `occasions_30d`) need value-based bins.
- The bundle root under `/Workspace/Shared` should move to a permission-restricted path.
- The Dev Unity Catalog was created manually (documented); Staging and Prod are fully in Terraform.

**Next phase**
- Release agent: proposes promotion or rollback from the gates and monitoring; a human approves.
- Online serving API for real-time scoring.
- MLflow 3 deployment jobs.
- Multi-model template: a new model = notebook + `model.yml`, with no pipeline changes.
