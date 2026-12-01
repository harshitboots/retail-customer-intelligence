# Model card: repeat_purchase_14d

| | |
|---|---|
| Registered model | `retail_ml_prod.ml.repeat_purchase_14d` |
| Current Champion | Version 3, release v5.0.1 |
| Algorithm | XGBoost classifier, frozen parameters in `config/model.yml` |
| Owner | Data science (recipe) · MLOps (pipeline, gates, monitoring) |

## Intended use
Each Monday, rank active customers by their probability of purchasing again in the next 14 days, so
a campaign can target the top 10%.

**Not intended for:** decisions about an individual's eligibility, pricing or credit, or any use
without the weekly monitoring in place.

## Data
- REES46 public e-commerce events, Oct 2019 to Apr 2020; behavioural data only.
- No demographic or protected attributes are used.
- 15 features over a 30-day window before each cutoff (recency, purchase occasions, spend, views,
  carts and similar).
- Label: purchase within [cutoff, cutoff + 14 days).

## Evaluation
- Primary metric: **precision@10%**, which matches campaign capacity.
- Baseline: rank by recency (the simple rule a business would use without a model).

| Split | Weeks | Model | Baseline |
|---|---|---|---|
| Validation | 2020-01-20, 01-27 | 0.507 | — |
| Holdout (untouched) | 2020-02-17, 02-24 | 0.526 | 0.356 |

- Gain: +17 points, bootstrap 95% CI [0.166, 0.175].
- PR-AUC: 0.435.
- Prod retrain reproduces Dev within 0.0011.

## Release gates
1. Beats the recency baseline.
2. Lower bound of the gain confidence interval is above 0.
3. Prod retrain within 0.005 of the Dev metric.

## Known limitations
- March 2020 onwards: customer behaviour shifted. Precision falls while inputs look stable, which is
  concept drift. Monitoring is designed to catch this.
- `category_code` is often missing in early months, so `category_id` is used instead.
- Public dataset: results show the method, not Boots performance.

## Monitoring
Weekly precision on matured labels compared with Dev, PSI on key features (threshold 0.20), and
alerts on the operations dashboard. See `docs/operations/runbook.md`.
