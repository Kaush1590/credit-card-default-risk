# Project Assumptions & Methodology

This document records the financial, data, and modeling assumptions made across the Credit Card Default Risk Prediction System.

---

## 1. Financial & Risk Assumptions

1. **Exposure at Default (EAD):**
   * Defined as the customer's latest positive statement balance (September 2005):
     $$\text{EAD} = \max(\text{bill\_amt1}, 0)$$
   * Negative statement balances (representing overpayments or credit memos) are floored at `NT$ 0` so they do not artificially reduce portfolio exposure.
2. **Loss Given Default (LGD):**
   * Because the UCI dataset does not contain post-default recovery cash flows, a standard unsecured retail credit card **default LGD of `75%`** is assumed.
   * In Power BI, LGD is parameterized as an interactive What-If slider (`45%` to `100%` in `5%` increments) for executive stress-testing.
3. **Expected Loss (EL) / Potential Capital at Risk:**
   * Calculated at the account level for accounts above the selected PD threshold:
     $$\text{Expected Loss} = \text{PD} \times \text{EAD} \times \text{LGD}$$
4. **Currency:**
   * All monetary values (`limit_bal`, `bill_amt`, `pay_amt`, `EAD`, `Expected Loss`) are denominated in **New Taiwan Dollars (`NT$`)** as recorded in the original 2005 dataset. No FX conversion or inflation adjustment is applied.

---

## 2. Modeling & Decision-Threshold Assumptions

1. **Asymmetric Misclassification Cost ($5:1$):**
   * Missing a defaulting customer (False Negative) is assumed to be **5× more costly** than falsely flagging a non-defaulting customer for a proactive call or credit-limit review (False Positive):
     $$\text{Expected Cost} = 5 \times \text{FN} + 1 \times \text{FP}$$
   * The operating threshold (`0.19`) minimizes this cost function subject to business guardrails (**Recall $\ge 60\%$**, **Precision $\ge 40\%$**).
2. **Executive Watchlist Threshold (`0.70`):**
   * While `0.19` optimizes portfolio-wide cost, collections and risk operations teams have finite outreach capacity. The Power BI Watchlist defaults to **`PD >= 0.70`** (adjustable via slicer from `0.10` to `0.95`) to prioritize immediate high-severity interventions.
3. **Probability Calibration:**
   * Expected Loss calculations require well-calibrated probabilities, not just rank-ordering. Naturally calibrated XGBoost (`Brier = 0.1340`) was selected over class-weighted XGBoost (`Brier = 0.1734`) so `pd_score` directly reflects empirical default probability.

---

## 3. Data & Feature Engineering Assumptions

1. **Repayment Status Codes (`pay_1` – `pay_6`):**
   * Values `-2` (no consumption), `-1` (paid in full), and `0` (revolving credit / minimum payment met) are treated as **0 months delayed** (`delay_months = 0`). Values $\ge 1$ represent actual months past due.
2. **Utilization Clipping:**
   * Extreme utilization ratios (caused by over-limit balances or large credit refunds) are clipped to $[-1.0, 3.0]$ to prevent outlier distortion in linear baselines and visualizations.
3. **Zero-Bill Payment Ratios:**
   * When a prior month's statement bill is $\le 0$, `pay_ratio` is set to `1.0` (if no balance was owed) or `0.0` alongside an explicit `no_bill_m` binary indicator so tree models distinguish true non-payment from zero-balance months.
4. **Protected Attributes:**
   * `SEX` is strictly excluded from model training to align with fair-lending principles (e.g., ECOA / equal-treatment standards), and is retained solely for post-hoc fairness auditing.