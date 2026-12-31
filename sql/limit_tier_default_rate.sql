WITH tiered AS (
    SELECT
        c.customer_id,
        c.limit_bal,
        c.default_next_month,
        CASE WHEN b.bill_amt > 0 THEN b.bill_amt ELSE 0 END AS exposure_ntd,
        CASE
            WHEN c.limit_bal <= 50000  THEN '1-Low'
            WHEN c.limit_bal <= 140000 THEN '2-Medium'
            WHEN c.limit_bal <= 240000 THEN '3-High'
            ELSE '4-Premium'
        END AS limit_tier
    FROM customers c
    JOIN billing_history b
        ON b.customer_id = c.customer_id AND b.month_index = 1
)
SELECT
    limit_tier,
    COUNT(*)                                  AS customers,
    SUM(default_next_month)                   AS defaults,
    ROUND(100.0 * AVG(default_next_month), 2) AS default_rate_pct,
    ROUND(SUM(limit_bal)::numeric, 2)         AS total_limit_ntd,
    ROUND(SUM(exposure_ntd)::numeric, 2)      AS total_exposure_ntd
FROM tiered
GROUP BY limit_tier
ORDER BY limit_tier;
