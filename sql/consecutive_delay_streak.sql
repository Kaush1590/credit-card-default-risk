WITH streak_flags AS (
    SELECT
        customer_id,
        month_index,
        delay_months,
        MIN(CASE WHEN delay_months = 0 THEN month_index ELSE 7 END) OVER (
            PARTITION BY customer_id
        ) AS first_clean_month
    FROM repayment_status
),
customer_streaks AS (
    SELECT
        customer_id,
        (first_clean_month - 1) AS sql_delay_streak
    FROM streak_flags
    WHERE month_index = 1
)
SELECT
    s.sql_delay_streak,
    COUNT(*)                                  AS customers,
    SUM(c.default_next_month)                 AS defaults,
    ROUND(100.0 * AVG(c.default_next_month), 2) AS default_rate_pct
FROM customer_streaks s
JOIN customers c ON c.customer_id = s.customer_id
GROUP BY s.sql_delay_streak
ORDER BY s.sql_delay_streak;
