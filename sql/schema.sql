DROP TABLE IF EXISTS model_scores;
DROP TABLE IF EXISTS customer_features;
DROP TABLE IF EXISTS repayment_status;
DROP TABLE IF EXISTS billing_history;
DROP TABLE IF EXISTS customers;

-- 1. Core Customer Profile (30,000 rows)
CREATE TABLE customers (
    customer_id        INTEGER PRIMARY KEY,
    limit_bal          REAL    NOT NULL CHECK (limit_bal > 0),
    sex                INTEGER NOT NULL CHECK (sex IN (1, 2)),
    education          INTEGER NOT NULL CHECK (education BETWEEN 1 AND 4),
    marriage           INTEGER NOT NULL CHECK (marriage BETWEEN 1 AND 3),
    age                INTEGER NOT NULL CHECK (age >= 18),
    age_group          TEXT    NOT NULL,
    default_next_month INTEGER NOT NULL CHECK (default_next_month IN (0, 1))
);

-- 2. Monthly Billing & Payment History (180,000 rows: 30,000 x 6 months)
CREATE TABLE billing_history (
    customer_id     INTEGER NOT NULL,
    month_index     INTEGER NOT NULL CHECK (month_index BETWEEN 1 AND 6),
    statement_month TEXT    NOT NULL,
    bill_amt        REAL    NOT NULL,
    pay_amt         REAL    NOT NULL CHECK (pay_amt >= 0),
    PRIMARY KEY (customer_id, month_index),
    FOREIGN KEY (customer_id) REFERENCES customers(customer_id)
);

-- 3. Monthly Repayment Status (180,000 rows: 30,000 x 6 months)
CREATE TABLE repayment_status (
    customer_id  INTEGER NOT NULL,
    month_index  INTEGER NOT NULL CHECK (month_index BETWEEN 1 AND 6),
    pay_status   INTEGER NOT NULL CHECK (pay_status BETWEEN -2 AND 9),
    delay_months INTEGER NOT NULL CHECK (delay_months >= 0),
    PRIMARY KEY (customer_id, month_index),
    FOREIGN KEY (customer_id) REFERENCES customers(customer_id)
);

-- 4. Engineered Customer-Level Features (30,000 rows)
CREATE TABLE customer_features (
    customer_id           INTEGER PRIMARY KEY,
    pay_1_delay           INTEGER NOT NULL,
    pay_2_delay           INTEGER NOT NULL,
    pay_3_delay           INTEGER NOT NULL,
    pay_4_delay           INTEGER NOT NULL,
    pay_5_delay           INTEGER NOT NULL,
    pay_6_delay           INTEGER NOT NULL,
    flag_no_consumption_1 INTEGER NOT NULL CHECK (flag_no_consumption_1 IN (0, 1)),
    flag_paid_full_1      INTEGER NOT NULL CHECK (flag_paid_full_1 IN (0, 1)),
    util_1                REAL    NOT NULL,
    util_2                REAL    NOT NULL,
    util_3                REAL    NOT NULL,
    util_4                REAL    NOT NULL,
    util_5                REAL    NOT NULL,
    util_6                REAL    NOT NULL,
    util_avg_6m           REAL    NOT NULL,
    util_max_6m           REAL    NOT NULL,
    util_trend            REAL    NOT NULL,
    no_bill_1             INTEGER NOT NULL CHECK (no_bill_1 IN (0, 1)),
    no_bill_2             INTEGER NOT NULL CHECK (no_bill_2 IN (0, 1)),
    no_bill_3             INTEGER NOT NULL CHECK (no_bill_3 IN (0, 1)),
    no_bill_4             INTEGER NOT NULL CHECK (no_bill_4 IN (0, 1)),
    no_bill_5             INTEGER NOT NULL CHECK (no_bill_5 IN (0, 1)),
    pay_ratio_1           REAL    NOT NULL,
    pay_ratio_2           REAL    NOT NULL,
    pay_ratio_3           REAL    NOT NULL,
    pay_ratio_4           REAL    NOT NULL,
    pay_ratio_5           REAL    NOT NULL,
    pay_ratio_avg_5m      REAL    NOT NULL,
    months_delayed_6m     INTEGER NOT NULL,
    max_delay_6m          INTEGER NOT NULL,
    recent_delay          INTEGER NOT NULL CHECK (recent_delay IN (0, 1)),
    delay_streak          INTEGER NOT NULL,
    FOREIGN KEY (customer_id) REFERENCES customers(customer_id)
);

-- 5. Model Predictions & Risk Bands (Populated in Phase 3)
CREATE TABLE model_scores (
    customer_id   INTEGER PRIMARY KEY,
    pd_score      REAL    NOT NULL CHECK (pd_score BETWEEN 0.0 AND 1.0),
    risk_band     TEXT    NOT NULL CHECK (risk_band IN ('Low', 'Medium', 'High', 'Very High')),
    flagged       INTEGER NOT NULL CHECK (flagged IN (0, 1)),
    model_version TEXT    NOT NULL,
    scored_at     TEXT    NOT NULL,
    FOREIGN KEY (customer_id) REFERENCES customers(customer_id)
);

-- Indexes on join and window-partition keys
CREATE INDEX idx_billing_customer   ON billing_history(customer_id);
CREATE INDEX idx_billing_month      ON billing_history(month_index);
CREATE INDEX idx_repayment_customer ON repayment_status(customer_id);
CREATE INDEX idx_repayment_month    ON repayment_status(month_index);
