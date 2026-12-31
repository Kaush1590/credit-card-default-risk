WITH base AS (
    SELECT
        c.customer_id,
        c.default_next_month,
        CASE c.education
            WHEN 1 THEN '1-Graduate School'
            WHEN 2 THEN '2-University'
            WHEN 3 THEN '3-High School'
            ELSE '4-Others'
        END AS education_label,
        CASE c.marriage
            WHEN 1 THEN '1-Married'
            WHEN 2 THEN '2-Single'
            ELSE '3-Others'
        END AS marriage_label,
        c.age_group,
        CASE WHEN b.bill_amt > 0 THEN b.bill_amt ELSE 0 END AS exposure_ntd
    FROM customers c
    JOIN billing_history b
        ON b.customer_id = c.customer_id AND b.month_index = 1
)
SELECT
    'Education' AS segment_type,
    education_label AS segment_value,
    COUNT(*) AS customers,
    SUM(default_next_month) AS defaults,
    ROUND(100.0 * AVG(default_next_month), 2) AS default_rate_pct,
    ROUND(SUM(exposure_ntd)::numeric, 2) AS total_exposure_ntd
FROM base
GROUP BY education_label

UNION ALL

SELECT
    'Marriage' AS segment_type,
    marriage_label AS segment_value,
    COUNT(*) AS customers,
    SUM(default_next_month) AS defaults,
    ROUND(100.0 * AVG(default_next_month), 2) AS default_rate_pct,
    ROUND(SUM(exposure_ntd)::numeric, 2) AS total_exposure_ntd
FROM base
GROUP BY marriage_label

UNION ALL

SELECT
    'Age Group' AS segment_type,
    age_group AS segment_value,
    COUNT(*) AS customers,
    SUM(default_next_month) AS defaults,
    ROUND(100.0 * AVG(default_next_month), 2) AS default_rate_pct,
    ROUND(SUM(exposure_ntd)::numeric, 2) AS total_exposure_ntd
FROM base
GROUP BY age_group
ORDER BY segment_type, segment_value;
