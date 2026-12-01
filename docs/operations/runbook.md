# Operations runbook: repeat-purchase model

Who this is for: whoever is on call for the model in Prod.
Dashboard: **Repeat purchase model: operations** (Prod workspace).

---

## 1. Normal weekly cycle

| Step | What happens | Where to check |
|---|---|---|
| 1 | `weekly_cycle` runs as `sp-retail-mlops-prod-score` | Jobs → weekly_cycle |
| 2 | Scores every eligible customer with the **Champion** alias | `ml.predictions` |
| 3 | Grades weeks whose 14-day label window has closed | `monitoring.model_quality` |
| 4 | Compares feature distributions with the reference weeks (PSI) | `monitoring.drift` |
| 5 | Writes alerts if any rule is breached | `monitoring.alerts` |

Healthy: job green, dashboard Alerts tile shows **✔ OK**, all PSI bars below 0.20.

---

## 2. Responding to an alert

| Alert | Likely meaning | First action |
|---|---|---|
| Precision below floor, **no input drift** | Concept drift: customer behaviour changed, inputs look the same | Check the business calendar; run `08_challenger` on recent data |
| Precision below floor, **with input drift** | Data or population changed | Check upstream data health (reconciliation table), then retrain |
| PSI above 0.20 on one feature | Possible pipeline issue | Check silver rejects and the source file manifest before touching the model |

Rule of thumb: **check the data before blaming the model.**

---

## 3. Releasing a new model version

1. Data scientist updates the notebook and `config/model.yml` in Dev and opens a PR.
2. CI passes, a reviewer approves, then squash merge. Staging deploys and retrains automatically.
3. Check the Staging run: gates passed, reproducibility within 0.005.
4. Create tag `vX.Y.Z` on `main`. Approve the `prod` stage in Azure DevOps.
5. Prod retrains and checks its gates. The new version becomes Champion, and the release manifest
   marks the previous one `superseded`.

If any gate fails, the job fails and **the Champion does not change**.

---

## 4. Challenger

`08_challenger` retrains on newer data and compares with the Champion on the same customers and
weeks (paired bootstrap). It only sets the `Challenger` alias. Promotion is a release (section 3),
never an automatic swap.

---

## 5. Rollback

Scoring always loads the model by alias, so rollback needs no redeploy.

1. Catalog Explorer → `retail_ml_prod.ml.repeat_purchase_14d` → previous good version → set alias
   **Champion**.
2. The next `weekly_cycle` run scores with that version. Confirm in the dashboard chart
   "Which model scored each week".
3. Record the rollback (reason, versions, time) in the incident ticket. Then fix forward with a new
   tagged release.

---

## 6. Audit questions and where to answer them

| Question | Source |
|---|---|
| Which model produced this prediction? | `ml.predictions.model_version`, `release_id` |
| What code trained it? | `monitoring.release_manifest.git_sha` |
| Who trained it? | `release_manifest.created_by` (service principal) |
| Did it pass its gates? | `release_manifest` metrics + MLflow run |
| Was the input data complete? | `silver.processing_log` (reconciliation), `bronze.source_manifest` |

Audit records are never edited. A mistake (for example a mistyped tag) is corrected by a new
record, and the old one stays.
