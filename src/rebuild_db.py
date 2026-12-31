"""
One-command script to rebuild the complete SQLite credit_risk.db database
from the raw UCI .xls file (or credit_clean.csv) and load model_scores if present.

Usage:
    python src/rebuild_db.py
"""
import sqlite3
from pathlib import Path
import pandas as pd

from src.checksum import generate_checksum_file, verify_checksum
from src.features import run_pipeline

PROJECT_ROOT = Path(__file__).resolve().parent.parent
RAW_XLS = PROJECT_ROOT / "data" / "raw" / "default of credit card clients.xls"
CHECKSUM_FILE = PROJECT_ROOT / "data" / "raw" / "checksum.txt"
CLEAN_CSV = PROJECT_ROOT / "data" / "processed" / "credit_clean.csv"
SQL_DIR = PROJECT_ROOT / "sql"
EXPORT_DIR = PROJECT_ROOT / "data" / "exports"
SCORES_CSV = EXPORT_DIR / "risk_scores.csv"
DB_PATH = PROJECT_ROOT / "credit_risk.db"


def rebuild_database() -> None:
    EXPORT_DIR.mkdir(parents=True, exist_ok=True)

    # Step 1: Build credit_clean.csv from raw UCI file if raw file is present
    if RAW_XLS.is_file():
        generate_checksum_file(RAW_XLS, CHECKSUM_FILE)
        assert verify_checksum(RAW_XLS, CHECKSUM_FILE), "Raw file checksum mismatch!"
        df = run_pipeline(str(RAW_XLS), str(CLEAN_CSV))
        print(f"[1/4] Cleaned raw UCI file -> {CLEAN_CSV} ({df.shape})")
    elif CLEAN_CSV.is_file():
        df = pd.read_csv(CLEAN_CSV)
        print(f"[1/4] Loaded existing {CLEAN_CSV} ({df.shape})")
    else:
        raise FileNotFoundError(
            f"Missing raw file ({RAW_XLS}) and clean CSV ({CLEAN_CSV}). "
            "Download UCI Dataset ID 350 into data/raw/ first."
        )

    # Step 2: Execute schema.sql
    if DB_PATH.exists():
        DB_PATH.unlink()
    conn = sqlite3.connect(DB_PATH)
    conn.execute("PRAGMA foreign_keys = ON;")
    conn.executescript((SQL_DIR / "schema.sql").read_text(encoding="utf-8"))

    # Step 3: Normalize wide -> long and populate core tables
    customers_df = df[
        ["id", "limit_bal", "sex", "education", "marriage", "age", "age_group", "default_next_month"]
    ].rename(columns={"id": "customer_id"})

    month_map = {1: "2005-09", 2: "2005-08", 3: "2005-07", 4: "2005-06", 5: "2005-05", 6: "2005-04"}
    bill_long = df.melt(id_vars=["id"], value_vars=[f"bill_amt{m}" for m in range(1, 7)], var_name="c", value_name="bill_amt")
    bill_long["month_index"] = bill_long["c"].str.extract(r"(\d+)").astype(int)
    pay_long = df.melt(id_vars=["id"], value_vars=[f"pay_amt{m}" for m in range(1, 7)], var_name="c", value_name="pay_amt")
    pay_long["month_index"] = pay_long["c"].str.extract(r"(\d+)").astype(int)
    billing_df = (
        bill_long[["id", "month_index", "bill_amt"]]
        .merge(pay_long[["id", "month_index", "pay_amt"]], on=["id", "month_index"])
        .rename(columns={"id": "customer_id"})
    )
    billing_df["statement_month"] = billing_df["month_index"].map(month_map)
    billing_df = billing_df[["customer_id", "month_index", "statement_month", "bill_amt", "pay_amt"]]

    rep_long = df.melt(id_vars=["id"], value_vars=[f"pay_{m}" for m in range(1, 7)], var_name="c", value_name="pay_status")
    rep_long["month_index"] = rep_long["c"].str.extract(r"(\d+)").astype(int)
    rep_long["delay_months"] = rep_long["pay_status"].clip(lower=0)
    repayment_df = rep_long.rename(columns={"id": "customer_id"})[["customer_id", "month_index", "pay_status", "delay_months"]]

    feat_cols = [
        "pay_1_delay", "pay_2_delay", "pay_3_delay", "pay_4_delay", "pay_5_delay", "pay_6_delay",
        "flag_no_consumption_1", "flag_paid_full_1",
        "util_1", "util_2", "util_3", "util_4", "util_5", "util_6",
        "util_avg_6m", "util_max_6m", "util_trend",
        "no_bill_1", "no_bill_2", "no_bill_3", "no_bill_4", "no_bill_5",
        "pay_ratio_1", "pay_ratio_2", "pay_ratio_3", "pay_ratio_4", "pay_ratio_5",
        "pay_ratio_avg_5m", "months_delayed_6m", "max_delay_6m", "recent_delay", "delay_streak",
    ]
    features_df = df[["id"] + feat_cols].rename(columns={"id": "customer_id"})

    customers_df.to_sql("customers", conn, if_exists="append", index=False)
    billing_df.to_sql("billing_history", conn, if_exists="append", index=False)
    repayment_df.to_sql("repayment_status", conn, if_exists="append", index=False)
    features_df.to_sql("customer_features", conn, if_exists="append", index=False)

    # Load model_scores if risk_scores.csv exists
    if SCORES_CSV.is_file():
        scores_df = pd.read_csv(SCORES_CSV)[
            ["customer_id", "pd_score", "risk_band", "flagged", "model_version", "scored_at"]
        ]
        scores_df.to_sql("model_scores", conn, if_exists="append", index=False)
        print(f"[2/4] Loaded all 5 tables including model_scores ({len(scores_df):,} rows)")
    else:
        print("[2/4] Loaded 4 core tables (model_scores empty until 04_modeling.ipynb runs)")

    # Step 4: Execute all 8 analytical queries and export CSVs
    for qpath in sorted(SQL_DIR.glob("q*.sql")):
        res = pd.read_sql_query(qpath.read_text(encoding="utf-8"), conn)
        out_name = "model_features.csv" if qpath.stem.startswith("q08") else f"{qpath.stem}.csv"
        res.to_csv(EXPORT_DIR / out_name, index=False)
    print(f"[3/4] Executed q01-q08 and exported CSVs to {EXPORT_DIR}")

    for tbl in ["customers", "billing_history", "repayment_status", "customer_features", "model_scores"]:
        cnt = conn.execute(f"SELECT COUNT(*) FROM {tbl}").fetchone()[0]
        print(f"      - {tbl:20s}: {cnt:,} rows")
    conn.close()
    print(f"[4/4] Rebuilt database successfully at {DB_PATH}")


if __name__ == "__main__":
    rebuild_database()
