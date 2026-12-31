WITH monthly_util AS (
    SELECT
        b.customer_id,
        b.month_index,
        b.statement_month,
        c.default_next_month,
        CASE
            WHEN (b.bill_amt / c.limit_bal) > 3.0  THEN 3.0
            WHEN (b.bill_amt / c.limit_bal) < -1.0 THEN -1.0
            ELSE (b.bill_amt / c.limit_bal)
        END AS util_m
    FROM billing_history b
    JOIN customers c ON c.customer_id = b.customer_id
),
with_lag AS (
    SELECT
        customer_id,
        month_index,
        default_next_month,
        util_m,
        LAG(util_m, 1) OVER (
            PARTITION BY customer_id
            ORDER BY month_index DESC
        ) AS prev_month_util
    FROM monthly_util
),
sep_mom AS (
    SELECT
        customer_id,
        default_next_month,
        util_m AS util_sep,
        prev_month_util AS util_aug,
        (util_m - prev_month_util) AS mom_util_change,
        CASE
            WHEN (util_m - prev_month_util) > 0.10  THEN '1-Sharp Increase (>+10pp)'
            WHEN (util_m - prev_month_util) > 0.01  THEN '2-Moderate Increase (+1 to +10pp)'
            WHEN (util_m - prev_month_util) >= -0.01 THEN '3-Stable (-1 to +1pp)'
            ELSE '4-Decreasing (<-1pp)'
        END AS util_momentum_band
    FROM with_lag
    WHERE month_index = 1
)
SELECT
    util_momentum_band,
    COUNT(*)                                  AS customers,
    SUM(default_next_month)                   AS defaults,
    ROUND(100.0 * AVG(default_next_month), 2) AS default_rate_pct,
    ROUND(AVG(util_sep)::numeric, 4)          AS avg_sep_util,
    ROUND(AVG(mom_util_change)::numeric, 4)   AS avg_mom_change
FROM sep_mom
GROUP BY util_momentum_band
ORDER BY util_momentum_band;
