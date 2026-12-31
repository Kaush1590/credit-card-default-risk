# Credit Card Default Risk Prediction & Portfolio Monitoring System

An end-to-end credit risk analytics and machine learning pipeline built on the **UCI Credit Card Clients Dataset** (30,000 accounts, NT$ currency). The system integrates **Python**, **PostgreSQL**, **XGBoost + SHAP**, and **Power BI** to estimate next-month Probability of Default (PD), quantify Expected Loss (EL), and surface high-risk accounts for proactive intervention.

---

## Executive Summary

* **Portfolio Size:** 30,000 credit card accounts | **Overall Default Rate:** `22.12%` (6,636 defaults)
* **Total Latest-Month Exposure (Sep 2005):** `NT$ 1.54B` (`NT$ 1,537,381,257`)
* **Champion Model (`xgb_v1.0`):** Naturally calibrated **XGBoost** tuned via 5-fold Stratified `RandomizedSearchCV` (`n_iter=30`), achieving **Test ROC-AUC = `0.7840`**, **KS = `0.4399`**, and **Recall = `69.10%`** at the cost-optimal threshold (`0.19`).
* **Financial Impact:** At the executive watchlist threshold (`PD >= 0.70`, `LGD = 75%`), the system isolates the highest-risk accounts representing **`NT$ 45.34M`** in Potential Capital at Risk.
* **Responsible AI:** Protected attribute `SEX` is strictly excluded from model training and audited post-hoc alongside `age_group` for fairness.

---

## System Architecture

```text
UCI Raw CSV (30k rows)
   │
   ▼
[Python: Cleaning & Feature Engineering] ──► data/processed/credit_clean.csv
   │
   ▼
[PostgreSQL: Normalized 5-Table Schema]  ──► customers, billing_history, repayment_status,
   │                                         customer_features, model_scores
   ▼
[SQL Analytics: 8 Business Queries]      ──► data/exports/model_features.csv (30,000 × 63)
   │
   ▼
[Python ML: XGBoost + SHAP + Fairness]   ──► models/pd_model.joblib + PostgreSQL model_scores
   │
   ▼
[Power BI Executive Risk Dashboard]      ──► 3 Interactive Pages + Customer Drill-Through
```

---

## Key Portfolio Findings

### 1. Default Rate by Credit Limit Tier (`limit_tier_default_rate.sql`)
Lower credit-limit accounts default at more than **2.2×** the rate of premium accounts, while premium accounts hold the largest share of total exposure:

| Credit Limit Tier | Customers | Defaults | Default Rate | Total Exposure (NT$) |
| :--- | ---: | ---: | ---: | ---: |
| **1-Low** ($\le 50\text{k}$) | 7,676 | 2,440 | **31.79%** | NT$ 172.10M |
| **2-Medium** ($\le 140\text{k}$) | 7,614 | 1,882 | **24.72%** | NT$ 374.88M |
| **3-High** ($\le 240\text{k}$) | 7,643 | 1,326 | **17.35%** | NT$ 428.76M |
| **4-Premium** ($> 240\text{k}$) | 7,067 | 988 | **13.98%** | NT$ 561.64M |

### 2. Model Comparison Summary (5-Fold Stratified CV & Locked 20% Test Set)

| Model | Threshold | CV AUC | Test AUC | CV–Test Gap | Gini | KS | Recall | Precision | F1 | Brier |
| :--- | ---: | ---: | ---: | ---: | ---: | ---: | ---: | ---: | ---: | ---: |
| M1: Logistic Regression (CW) | 0.50 | 0.7787 | 0.7700 | 0.0087 | 0.5400 | 0.4041 | 0.6059 | 0.4420 | 0.5111 | 0.1865 |
| M2: Random Forest (Tuned CW) | 0.50 | 0.7877 | 0.7791 | 0.0086 | 0.5582 | 0.4291 | 0.5983 | 0.4978 | 0.5435 | 0.1734 |
| M3a: XGBoost (Tuned CW) | 0.50 | 0.7893 | 0.7827 | 0.0066 | 0.5655 | 0.4299 | 0.6315 | 0.4630 | 0.5343 | 0.1734 |
| M3b: XGBoost + SMOTE | 0.50 | 0.7849 | 0.7776 | 0.0073 | 0.5552 | 0.4271 | 0.4047 | 0.6400 | 0.4958 | 0.1389 |
| **Champion: XGBoost (Calibrated)** | **0.19** | **0.7897** | **0.7840** | **0.0057** | **0.5681** | **0.4399** | **0.6910** | **0.4163** | **0.5195** | **0.1340** |

### 3. Top Risk Drivers (SHAP)
Recent and cumulative delinquency behavior dominates default risk: **`severity_3m`** (rolling 3-month delay sum), **`pay_1`** (most recent repayment status), **`max_delay_6m`**, **`months_delayed_6m`**, and **`severity_6m`**, followed by recent payment amount (`pay_amt1`), credit limit (`limit_bal`), and utilization (`util_2`).

---

## Dashboard Overview (`dashboard/credit_risk_dashboard.pbix`)

Connected live to PostgreSQL (`credit_risk`) with interactive **What-If Parameters** (`PD Threshold` and `LGD Assumption`):
1. **Page 1 – Portfolio Overview:** Executive KPIs (Exposure, Default Rate, Flagged Accounts, Capital at Risk) and default breakdowns by limit tier, age group, and education.
2. **Page 2 – Risk Drivers & Segments:** Default rate by consecutive delay streak and model risk bands, global/local SHAP explanations, and model benchmark table.
3. **Page 3 – High-Risk Watchlist:** Dynamically filtered account table controlled by the `PD Threshold` slider (default `0.70`), sorted by `pd_score` descending.
4. **Hidden Page – Customer Details:** Right-click drill-through from any `customer_id` on Page 3 to inspect individual exposure, utilization, and delay history.

---

## Repository Structure

```text
credit-card-default-risk/
├── data/
│   ├── raw/                  # Original UCI dataset (gitignored)
│   ├── processed/            # Cleaned & engineered CSV
│   └── exports/              # SQL exports (model_features.csv, risk_scores.csv, top100)
├── sql/
│   ├── schema.sql            # Normalized 5-table PostgreSQL DDL + constraints + indexes
│   └── *.sql                 # 8 analytical queries (CTEs & window functions)
├── notebooks/
│   ├── 01_eda_cleaning.ipynb
│   ├── 02_feature_engineering.ipynb
│   ├── 03_load_database.ipynb
│   └── 04_modeling.ipynb
├── models/
│   └── pd_model.joblib       # Serialized champion XGBoost pipeline
├── dashboard/
│   └── credit_risk_dashboard.pbix
├── docs/
│   ├── model_card.md         # Model governance, SHAP, & fairness audit
│   ├── DATASET_SUMMARY.md    # Data dictionary & schema summary
│   ├── ASSUMPTIONS.md        # Financial, modeling, & data assumptions
│   └── evidence/             # Verification screenshots (Weeks 1–4)
└── README.md
```

---

## Setup & Reproduction

1. **Environment:**
   ```bash
   python -m venv .venv
   source .venv/bin/activate  # Windows: .venv\Scripts\activate
   pip install -r requirements.txt
   ```
2. **Database Configuration:** Create a `.env` file in the project root (excluded from Git):
   ```env
   DB_HOST=localhost
   DB_PORT=5432
   DB_NAME=credit_risk
   DB_USER=postgres
   DB_PASSWORD=your_password
   ```
3. **Run Pipeline:**
   * Execute `notebooks/01_eda_cleaning.ipynb` and `notebooks/02_feature_engineering.ipynb`.
   * Execute `notebooks/03_load_database.ipynb` to create tables, load PostgreSQL, and export `data/exports/model_features.csv`.
   * Execute `notebooks/04_modeling.ipynb` to train, tune, audit, and write 30,000 scored predictions to `model_scores`.
   * Open `dashboard/credit_risk_dashboard.pbix` in Power BI Desktop and refresh against your local PostgreSQL instance.

---

## Additional Documentation
* [Model Card](docs/model_card.md)
* [Dataset Summary & Data Dictionary](docs/DATASET_SUMMARY.md)
* [Assumptions & Methodology](docs/ASSUMPTIONS.md)