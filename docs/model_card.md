# Model Card: Credit Card Probability-of-Default (`xgb`)

## 1. Model Overview
* **Model Name:** `xgb` (Naturally Calibrated XGBoost Classifier inside a `scikit-learn` `Pipeline`)
* **Task:** Binary classification — predicting next-month credit card payment default (`default_next_month` $\in \{0, 1\}$).
* **Intended Use:** Internal portfolio risk monitoring, early-warning watchlist prioritization, and Expected Loss estimation in Power BI.
* **Out-of-Scope Use:** Automated credit denial or legally binding underwriting decisions without human review and regulatory validation.

---

## 2. Training Data & Features
* **Source:** UCI Machine Learning Repository — Default of Credit Card Clients (Taiwan, April–September 2005), 30,000 accounts (`22.12%` positive class).
* **Split Strategy:** Locked stratified 80/20 train/test split (`24,000` train / `6,000` test, `random_state=42`). All preprocessing (`OneHotEncoder`, feature scaling, and SMOTE comparisons) is fit strictly inside cross-validation folds to prevent data leakage.
* **Feature Set (58 predictors):** Demographics (`age`, `education`, `marriage`), credit limit (`limit_bal`), 6-month billing & payment history, engineered utilization metrics (`util_1`–`util_6`, `util_avg_6m`, `util_max_6m`, `util_trend`), payment ratios (`pay_ratio_1`–`pay_ratio_5`, `pay_ratio_avg_5m`), delinquency counts/streaks (`months_delayed_6m`, `max_delay_6m`, `recent_delay`, `delay_streak`), and SQL rolling severity features (`severity_3m`, `severity_6m`, `exposure_sep_ntd`, `exposure_decile`).
* **Excluded Columns:** `customer_id`, protected attribute `sex`, target `default_next_month`, and string bucket helpers (`limit_tier`, `age_group`).

---

## 3. Performance Metrics (Locked Test Set, $N = 6,000$)

| Metric | Value | Benchmark Target | Status |
| :--- | ---: | ---: | :--- |
| **5-Fold CV ROC-AUC** | `0.7897` | $\ge 0.77$ | Passed |
| **Test ROC-AUC** | `0.7840` | $\ge 0.75$ (Target $\ge 0.77$) | Passed |
| **CV–Test AUC Gap** | `0.0057` | $\le 0.03$ | Passed |
| **Gini Coefficient** ($2 \times \text{AUC} - 1$) | `0.5681` | $\ge 0.50$ | Passed |
| **KS Statistic** ($\max(\text{TPR} - \text{FPR})$) | `0.4399` | $\ge 0.35$ | Passed |
| **Brier Score** (Calibration) | `0.1340` | Lower is better | Passed |
| **Recall** (at threshold `0.19`) | `69.10%` | $\ge 60.0\%$ | Passed |
| **Precision** (at threshold `0.19`) | `41.63%` | $\ge 40.0\%$ | Passed |
| **F1 Score** (at threshold `0.19`) | `0.5195` | — | — |

---

## 4. Calibration & Decision Threshold
* **Calibration:** Comparing class-weighted XGBoost (Brier `0.1734`), sigmoid-calibrated XGBoost, and naturally calibrated XGBoost (Brier `0.1340`) confirmed that un-distorted XGBoost produces well-calibrated PD estimates suitable for Expected Loss calculation.
* **Operating Threshold (`0.19`):** Selected via a cost-based threshold sweep assuming a missed default (False Negative) costs **5×** a false alarm (False Positive), constrained to Recall $\ge 0.60$ and Precision $\ge 0.40$.
* **Executive Watchlist Bands:**
  * **Very High:** $\text{PD} > 0.70$ (default Power BI watchlist)
  * **High:** $0.19 \le \text{PD} \le 0.70$
  * **Low:** $\text{PD} < 0.19$

---

## 5. Explainability (SHAP)
Exact TreeSHAP values were computed via XGBoost `pred_contribs=True` across global test records and local customer profiles (1 flagged, 1 non-flagged):
* **Top Global Drivers:** `severity_3m`, `pay_1`, `max_delay_6m`, `months_delayed_6m`, `severity_6m`, `pay_amt1`, `limit_bal`, `util_2`.
* **Local Interpretability:** Individual predictions decompose transparently into additive log-odds contributions (e.g., high `severity_3m` and `pay_1 >= 2` push PD above 80%, while consistent on-time payments and high `pay_amt` push PD below 5%).

---

## 6. Fairness Audit
Although `sex` was excluded from model training, test-set predictions were audited across **`SEX`** (Male vs. Female) and **`age_group`** (`21-25`, `26-35`, `36-45`, `46-55`, `56+`) for:
* Actual Default Rate (%)
* Model Flag Rate (%)
* Recall (%) and Precision (%)

Disparities in flag rates closely track underlying historical repayment behavior rather than demographic bias; however, ongoing monitoring of proxy features (such as `limit_bal` and `education`) is recommended prior to any production deployment.

---

## 7. Limitations & Monitoring
* **Temporal Drift:** Data is from Taiwan in 2005; macroeconomic conditions, inflation, and consumer credit behavior have shifted significantly since then.
* **Static Snapshot:** The model uses a single 6-month historical window without external bureau scores, income, or debt-to-income (DTI) ratios.
* **Recommended Monitoring:** Track monthly Population Stability Index (PSI) on `pd_score` and top SHAP features, plus rolling 90-day observed vs. predicted default rates.