# Dataset Summary & Data Dictionary

## 1. Dataset Overview
* **Name:** Default of Credit Card Clients Dataset
* **Source:** UCI Machine Learning Repository (Yeh & Lien, 2009)
* **Region & Timeframe:** Taiwan | April 2005 (`month_index = 6`) to September 2005 (`month_index = 1`)
* **Target Month:** October 2005 (`default_next_month`)
* **Records:** 30,000 unique credit card customers (0 duplicate IDs, 0 missing values after cleaning)
* **Currency:** New Taiwan Dollars (`NT$`)
* **Class Balance:** `23,364` Non-Defaults (`77.88%`) | `6,636` Defaults (`22.12%`)

---

## 2. Data Cleaning & Normalization
During ingestion (`01_eda_cleaning.ipynb`), the raw dataset was standardized and validated:
* **Column Standardization:** Renamed `PAY_0` to `pay_1` for consistency with `bill_amt1` and `pay_amt1` (September 2005).
* **Categorical Consolidation:**
  * `education`: Undocumented codes `0`, `5`, and `6` were consolidated into `4` (`Others`).
  * `marriage`: Undocumented code `0` was consolidated into `3` (`Others`).
* **Age Bucketing:** Created `age_group` (`21-25`, `26-35`, `36-45`, `46-55`, `56+`).
* **Credit Limit Tiers:** Created `limit_tier` (`1-Low` $\le 50\text{k}$, `2-Medium` $\le 140\text{k}$, `3-High` $\le 240\text{k}$, `4-Premium` $> 240\text{k}$).

---

## 3. PostgreSQL Relational Schema (`sql/schema.sql`)

The flat CSV was normalized into **5 relational tables** in PostgreSQL (`credit_risk`) with primary keys, foreign keys, `CHECK` constraints, and B-tree indexes:

| Table Name | Row Count | Grain | Description |
| :--- | ---: | :--- | :--- |
| `customers` | 30,000 | 1 row / customer | Demographics, credit limit (`limit_bal`), `age_group`, and target (`default_next_month`). |
| `billing_history` | 180,000 | 6 rows / customer | Monthly statement bill (`bill_amt`) and payment (`pay_amt`) from Apr–Sep 2005. |
| `repayment_status` | 180,000 | 6 rows / customer | Monthly repayment code (`pay_status` $\in [-2, 9]$) and non-negative `delay_months`. |
| `customer_features` | 30,000 | 1 row / customer | Python-engineered utilization, payment ratios, and delinquency streak features. |
| `model_scores` | 30,000 | 1 row / customer | Champion XGBoost `pd_score`, `risk_band`, `flagged` indicator, `model_version`, and timestamp. |

---

## 4. Key Feature Dictionary (`model_features.csv`: 30,000 × 63)

### Raw & Demographic Fields
| Column | Type | Description |
| :--- | :--- | :--- |
| `customer_id` | Integer | Unique customer identifier (`1` to `30,000`). |
| `limit_bal` | Numeric | Assigned credit limit in `NT$`. |
| `sex` | Integer | `1` = Male, `2` = Female *(excluded from ML training; retained for fairness audit)*. |
| `education` | Integer | `1` = Graduate School, `2` = University, `3` = High School, `4` = Others. |
| `marriage` | Integer | `1` = Married, `2` = Single, `3` = Others. |
| `age` | Integer | Customer age in years ($\ge 21$). |
| `pay_1` – `pay_6` | Integer | Repayment status (`-2` = no consumption, `-1` = paid in full, `0` = revolving credit, `1–8` = payment delay in months). |
| `bill_amt1` – `bill_amt6` | Numeric | Monthly statement balance in `NT$` (`1` = Sep 2005, `6` = Apr 2005). |
| `pay_amt1` – `pay_amt6` | Numeric | Previous payment amount in `NT$`. |
| `default_next_month` | Integer | Target variable: `1` = Default in Oct 2005, `0` = No Default. |

### Engineered Behavioral & SQL Risk Features
| Feature Group | Columns | Definition |
| :--- | :--- | :--- |
| **Delinquency Delays** | `pay_1_delay` – `pay_6_delay` | $\max(\text{pay}_m, 0)$ isolating actual months overdue. |
| **Delinquency Aggregates** | `months_delayed_6m`, `max_delay_6m`, `recent_delay`, `delay_streak` | Count of delayed months, worst delay, Sep delay flag, and consecutive delayed months ending in Sep. |
| **SQL Rolling Severity** | `severity_3m`, `severity_6m` | Window `SUM(delay_months)` over the most recent 3 and 6 months. |
| **Credit Utilization** | `util_1` – `util_6`, `util_avg_6m`, `util_max_6m`, `util_trend` | Monthly `bill_amt / limit_bal` (clipped to $[-1.0, 3.0]$), 6-month average, peak, and Sep-minus-Apr trend. |
| **Payment Ratios** | `pay_ratio_1` – `pay_ratio_5`, `pay_ratio_avg_5m` | Payment made in month $m$ divided by prior month's statement bill (`bill_amt_{m+1}`), paired with `no_bill_m` flags. |
| **Exposure Metrics** | `exposure_sep_ntd`, `exposure_decile` | Latest positive balance $\max(\text{bill\_amt1}, 0)$ and portfolio exposure decile via `NTILE(10)`. |