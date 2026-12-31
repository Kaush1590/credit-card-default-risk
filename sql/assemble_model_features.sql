WITH billing_wide AS (
    SELECT
        customer_id,
        MAX(CASE WHEN month_index = 1 THEN bill_amt END) AS bill_amt1,
        MAX(CASE WHEN month_index = 2 THEN bill_amt END) AS bill_amt2,
        MAX(CASE WHEN month_index = 3 THEN bill_amt END) AS bill_amt3,
        MAX(CASE WHEN month_index = 4 THEN bill_amt END) AS bill_amt4,
        MAX(CASE WHEN month_index = 5 THEN bill_amt END) AS bill_amt5,
        MAX(CASE WHEN month_index = 6 THEN bill_amt END) AS bill_amt6,
        MAX(CASE WHEN month_index = 1 THEN pay_amt  END) AS pay_amt1,
        MAX(CASE WHEN month_index = 2 THEN pay_amt  END) AS pay_amt2,
        MAX(CASE WHEN month_index = 3 THEN pay_amt  END) AS pay_amt3,
        MAX(CASE WHEN month_index = 4 THEN pay_amt  END) AS pay_amt4,
        MAX(CASE WHEN month_index = 5 THEN pay_amt  END) AS pay_amt5,
        MAX(CASE WHEN month_index = 6 THEN pay_amt  END) AS pay_amt6
    FROM billing_history
    GROUP BY customer_id
),
repayment_wide AS (
    SELECT
        customer_id,
        MAX(CASE WHEN month_index = 1 THEN pay_status END) AS pay_1,
        MAX(CASE WHEN month_index = 2 THEN pay_status END) AS pay_2,
        MAX(CASE WHEN month_index = 3 THEN pay_status END) AS pay_3,
        MAX(CASE WHEN month_index = 4 THEN pay_status END) AS pay_4,
        MAX(CASE WHEN month_index = 5 THEN pay_status END) AS pay_5,
        MAX(CASE WHEN month_index = 6 THEN pay_status END) AS pay_6
    FROM repayment_status
    GROUP BY customer_id
),
rolling_sql AS (
    SELECT
        r.customer_id,
        r.month_index,
        SUM(r.delay_months) OVER (
            PARTITION BY r.customer_id
            ORDER BY r.month_index DESC
            ROWS BETWEEN 2 PRECEDING AND CURRENT ROW
        ) AS severity_3m,
        SUM(r.delay_months) OVER (
            PARTITION BY r.customer_id
            ORDER BY r.month_index DESC
            ROWS BETWEEN UNBOUNDED PRECEDING AND CURRENT ROW
        ) AS severity_6m,
        CASE WHEN b.bill_amt > 0 THEN b.bill_amt ELSE 0 END AS exposure_sep_ntd
    FROM repayment_status r
    JOIN billing_history b
        ON b.customer_id = r.customer_id AND b.month_index = r.month_index
),
sql_risk_features AS (
    SELECT
        customer_id,
        severity_3m,
        severity_6m,
        exposure_sep_ntd,
        NTILE(10) OVER (ORDER BY exposure_sep_ntd DESC) AS exposure_decile
    FROM rolling_sql
    WHERE month_index = 1
)
SELECT
    c.customer_id,
    c.limit_bal,
    CASE
        WHEN c.limit_bal <= 50000  THEN '1-Low'
        WHEN c.limit_bal <= 140000 THEN '2-Medium'
        WHEN c.limit_bal <= 240000 THEN '3-High'
        ELSE '4-Premium'
    END AS limit_tier,
    c.sex,
    c.education,
    c.marriage,
    c.age,
    c.age_group,
    r.pay_1, r.pay_2, r.pay_3, r.pay_4, r.pay_5, r.pay_6,
    b.bill_amt1, b.bill_amt2, b.bill_amt3, b.bill_amt4, b.bill_amt5, b.bill_amt6,
    b.pay_amt1,  b.pay_amt2,  b.pay_amt3,  b.pay_amt4,  b.pay_amt5,  b.pay_amt6,
    f.pay_1_delay, f.pay_2_delay, f.pay_3_delay, f.pay_4_delay, f.pay_5_delay, f.pay_6_delay,
    f.flag_no_consumption_1, f.flag_paid_full_1,
    f.util_1, f.util_2, f.util_3, f.util_4, f.util_5, f.util_6,
    f.util_avg_6m, f.util_max_6m, f.util_trend,
    f.no_bill_1, f.no_bill_2, f.no_bill_3, f.no_bill_4, f.no_bill_5,
    f.pay_ratio_1, f.pay_ratio_2, f.pay_ratio_3, f.pay_ratio_4, f.pay_ratio_5,
    f.pay_ratio_avg_5m,
    f.months_delayed_6m, f.max_delay_6m, f.recent_delay, f.delay_streak,
    s.severity_3m,
    s.severity_6m,
    s.exposure_sep_ntd,
    s.exposure_decile,
    c.default_next_month
FROM customers c
JOIN billing_wide      b ON b.customer_id = c.customer_id
JOIN repayment_wide    r ON r.customer_id = c.customer_id
JOIN customer_features f ON f.customer_id = c.customer_id
JOIN sql_risk_features s ON s.customer_id = c.customer_id
ORDER BY c.customer_id;
