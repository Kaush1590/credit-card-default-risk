SELECT
    COUNT(*)                                                                     AS total_customers,
    SUM(c.default_next_month)                                                    AS total_defaults,
    ROUND(100.0 * AVG(c.default_next_month), 2)                                  AS default_rate_pct,
    ROUND(SUM(c.limit_bal)::numeric, 2)                                          AS total_limit_ntd,
    ROUND(AVG(c.limit_bal)::numeric, 2)                                          AS avg_limit_ntd,
    ROUND(SUM(CASE WHEN b.bill_amt > 0 THEN b.bill_amt ELSE 0 END)::numeric, 2)  AS total_exposure_sep_ntd,
    ROUND(AVG(CASE WHEN b.bill_amt > 0 THEN b.bill_amt ELSE 0 END)::numeric, 2)  AS avg_exposure_sep_ntd,
    ROUND(AVG(f.util_avg_6m)::numeric, 4)                                        AS avg_util_6m
FROM customers c
JOIN billing_history b
    ON b.customer_id = c.customer_id AND b.month_index = 1
JOIN customer_features f
    ON f.customer_id = c.customer_id;
