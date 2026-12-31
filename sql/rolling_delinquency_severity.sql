WITH rolling AS (
    SELECT
        r.customer_id,
        r.month_index,
        b.statement_month,
        r.delay_months,
        b.bill_amt,
        SUM(r.delay_months) OVER (
            PARTITION BY r.customer_id
            ORDER BY r.month_index DESC
            ROWS BETWEEN 2 PRECEDING AND CURRENT ROW
        ) AS rolling_3m_severity,
        SUM(r.delay_months) OVER (
            PARTITION BY r.customer_id
            ORDER BY r.month_index DESC
            ROWS BETWEEN UNBOUNDED PRECEDING AND CURRENT ROW
        ) AS rolling_6m_severity
    FROM repayment_status r
    JOIN billing_history b
        ON b.customer_id = r.customer_id AND b.month_index = r.month_index
)
SELECT
    r.customer_id,
    r.statement_month,
    r.delay_months          AS sep_delay_months,
    r.rolling_3m_severity,
    r.rolling_6m_severity,
    CASE WHEN r.bill_amt > 0 THEN r.bill_amt ELSE 0 END AS exposure_sep_ntd,
    c.default_next_month
FROM rolling r
JOIN customers c ON c.customer_id = r.customer_id
WHERE r.month_index = 1
ORDER BY r.rolling_6m_severity DESC, exposure_sep_ntd DESC
LIMIT 100;
