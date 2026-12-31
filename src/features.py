"""
Credit Card Default Risk - Cleaning & Feature Engineering (Rules C-01 to C-10)
Save as: src/features.py
"""
import numpy as np
import pandas as pd


def clean_credit_data(df_raw: pd.DataFrame) -> pd.DataFrame:
    """Apply cleaning rules C-01 through C-04."""
    df = df_raw.copy()

    # C-01: Standardize column names
    df = df.rename(columns={
        "PAY_0": "PAY_1",
        "default payment next month": "default_next_month",
    })
    df.columns = df.columns.str.lower()

    # C-02: Regroup undocumented EDUCATION codes (0, 5, 6 -> 4 'Others')
    df["education"] = df["education"].replace({0: 4, 5: 4, 6: 4})

    # C-03: Regroup undocumented MARRIAGE code (0 -> 3 'Others')
    df["marriage"] = df["marriage"].replace({0: 3})

    # C-04: Delay months (max(pay_x, 0)) + flags for -2 (no consumption) & -1 (paid in full)
    for m in range(1, 7):
        df[f"pay_{m}_delay"] = df[f"pay_{m}"].clip(lower=0)
    df["flag_no_consumption_1"] = (df["pay_1"] == -2).astype(int)
    df["flag_paid_full_1"] = (df["pay_1"] == -1).astype(int)

    return df


def engineer_features(df_clean: pd.DataFrame) -> pd.DataFrame:
    """Apply feature engineering rules C-07 through C-10."""
    df = df_clean.copy()

    # C-07: Credit utilization (bill_amt_m / limit_bal), clipped at [-1.0, 3.0]
    util_cols = []
    for m in range(1, 7):
        col = f"util_{m}"
        df[col] = (df[f"bill_amt{m}"] / df["limit_bal"]).clip(lower=-1.0, upper=3.0)
        util_cols.append(col)

    df["util_avg_6m"] = df[util_cols].mean(axis=1)
    df["util_max_6m"] = df[util_cols].max(axis=1)
    df["util_trend"] = df["util_1"] - df["util_6"]

    # C-08: Shifted payment-to-bill ratio: pay_amt_m / bill_amt_(m+1)
    # If bill_(m+1) <= 0, set ratio = 1.0 and flag no_bill_m = 1; clip at [0, 5.0]
    pay_ratio_cols = []
    for m in range(1, 6):
        prev_bill = df[f"bill_amt{m+1}"]
        df[f"no_bill_{m}"] = (prev_bill <= 0).astype(int)
        ratio = np.where(prev_bill <= 0, 1.0, df[f"pay_amt{m}"] / prev_bill)
        df[f"pay_ratio_{m}"] = np.clip(ratio, 0.0, 5.0)
        pay_ratio_cols.append(f"pay_ratio_{m}")

    df["pay_ratio_avg_5m"] = df[pay_ratio_cols].mean(axis=1)

    # C-09: Delinquency features
    delay_cols = [f"pay_{m}_delay" for m in range(1, 7)]
    df["months_delayed_6m"] = (df[delay_cols] > 0).sum(axis=1)
    df["max_delay_6m"] = df[delay_cols].max(axis=1)
    df["recent_delay"] = (df["pay_1"] > 0).astype(int)

    # Consecutive delayed months ending at month 1 (Sep)
    streak = np.zeros(len(df), dtype=int)
    active = np.ones(len(df), dtype=bool)
    for m in range(1, 7):
        delayed = df[f"pay_{m}_delay"].values > 0
        active = active & delayed
        streak += active.astype(int)
    df["delay_streak"] = streak

    # C-10: Demographic age bands (SEX retained for fairness analysis only)
    df["age_group"] = pd.cut(
        df["age"],
        bins=[20, 25, 35, 45, 55, 120],
        labels=["21-25", "26-35", "36-45", "46-55", "56+"],
    ).astype(str)

    return df


def run_pipeline(raw_path: str, output_path: str = None) -> pd.DataFrame:
    df_raw = pd.read_excel(raw_path, sheet_name="Data", header=1)
    df = clean_credit_data(df_raw)
    df = engineer_features(df)

    # Validation checks
    num_df = df.select_dtypes(include=[np.number])
    assert df.shape[0] == 30000, f"Expected 30000 rows, got {df.shape[0]}"
    assert df["id"].is_unique, "Duplicate IDs found"
    assert df.isnull().sum().sum() == 0, "Null values found"
    assert not np.isinf(num_df.values).any(), "Infinite values found"

    if output_path:
        df.to_csv(output_path, index=False)
    return df
