WITH rolling AS (
    SELECT
        r.customer_id,
        r.month_index,
        CASE WHEN b.bill_amt > 0 THEN b.bill_amt ELSE 0 END AS exposure_ntd,
        SUM(r.delay_months) OVER (
            PARTITION BY r.customer_id
            ORDER BY r.month_index DESC
            ROWS BETWEEN UNBOUNDED PRECEDING AND CURRENT ROW
        ) AS cum_delay
    FROM repayment_status r
    JOIN billing_history b
        ON b.customer_id = r.customer_id AND b.month_index = r.month_index
),
latest AS (
    SELECT
        customer_id,
        cum_delay    AS severity_6m,
        exposure_ntd
    FROM rolling
    WHERE month_index = 1
),
scored AS (
    SELECT
        l.customer_id,
        l.exposure_ntd,
        l.severity_6m,
        c.limit_bal,
        c.default_next_month,
        NTILE(10) OVER (ORDER BY l.exposure_ntd DESC) AS exposure_decile
    FROM latest l
    JOIN customers c ON c.customer_id = l.customer_id
)
SELECT
    customer_id,
    limit_bal,
    exposure_ntd,
    severity_6m,
    exposure_decile,
    default_next_month,
    RANK() OVER (ORDER BY severity_6m DESC, exposure_ntd DESC) AS risk_rank
FROM scored
WHERE exposure_decile <= 2    -- Top 20% exposure accounts
ORDER BY risk_rank
LIMIT 100;
