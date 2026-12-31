"""
Reusable credit-risk model evaluation utilities (ROC-AUC, Gini, KS, Decile Lift, Cost Sweep).
Save as: src/evaluate.py
"""
import numpy as np
import pandas as pd
from sklearn.metrics import (
    roc_auc_score, roc_curve, precision_score, recall_score, f1_score,
    confusion_matrix, brier_score_loss
)


def compute_ks(y_true: np.ndarray, y_prob: np.ndarray) -> float:
    """Compute Kolmogorov-Smirnov (KS) separation statistic."""
    fpr, tpr, _ = roc_curve(y_true, y_prob)
    return float(np.max(tpr - fpr))


def evaluate_predictions(y_true: np.ndarray, y_prob: np.ndarray, threshold: float = 0.21) -> dict:
    """Return standard credit-risk validation metrics at a specified PD threshold."""
    auc = float(roc_auc_score(y_true, y_prob))
    y_pred = (y_prob >= threshold).astype(int)
    tn, fp, fn, tp = confusion_matrix(y_true, y_pred).ravel()
    return {
        "roc_auc": round(auc, 4),
        "gini": round(2 * auc - 1, 4),
        "ks": round(compute_ks(y_true, y_prob), 4),
        "brier": round(float(brier_score_loss(y_true, y_prob)), 4),
        "threshold": threshold,
        "recall": round(float(recall_score(y_true, y_pred)), 4),
        "precision": round(float(precision_score(y_true, y_pred)), 4),
        "f1": round(float(f1_score(y_true, y_pred)), 4),
        "tn": int(tn), "fp": int(fp), "fn": int(fn), "tp": int(tp),
        "expected_cost_5to1": int(5 * fn + fp),
    }


def decile_lift_table(y_true: np.ndarray, y_prob: np.ndarray) -> pd.DataFrame:
    """Build 10-decile lift and cumulative capture table (Decile 1 = highest risk)."""
    tmp = pd.DataFrame({"y": y_true, "pd": y_prob})
    tmp["decile"] = pd.qcut(tmp["pd"], 10, labels=list(range(10, 0, -1))).astype(int)
    tbl = tmp.groupby("decile").agg(
        accounts=("y", "count"),
        defaults=("y", "sum"),
        avg_pd=("pd", "mean"),
        actual_default_rate=("y", "mean"),
    ).reset_index().sort_values("decile")
    tbl["lift"] = tbl["actual_default_rate"] / np.mean(y_true)
    tbl["cum_defaults_captured_pct"] = 100.0 * tbl["defaults"].cumsum() / tbl["defaults"].sum()
    return tbl


def cost_threshold_sweep(
    y_true: np.ndarray,
    y_prob: np.ndarray,
    fn_cost: float = 5.0,
    fp_cost: float = 1.0,
    min_recall: float = 0.60,
    min_precision: float = 0.40,
) -> tuple[pd.DataFrame, dict]:
    """Sweep PD thresholds and locate minimum expected cost meeting recall/precision floors."""
    rows = []
    for th in np.linspace(0.05, 0.85, 161):
        pred = (y_prob >= th).astype(int)
        tn, fp, fn, tp = confusion_matrix(y_true, pred).ravel()
        rec = tp / (tp + fn)
        prec = tp / (tp + fp) if (tp + fp) > 0 else 0.0
        f1 = 2 * prec * rec / (prec + rec) if (prec + rec) > 0 else 0.0
        rows.append({
            "threshold": round(float(th), 4),
            "recall": rec, "precision": prec, "f1": f1,
            "cost": fn_cost * fn + fp_cost * fp,
            "tn": int(tn), "fp": int(fp), "fn": int(fn), "tp": int(tp),
        })
    sweep_df = pd.DataFrame(rows)
    valid = sweep_df[(sweep_df["recall"] >= min_recall) & (sweep_df["precision"] >= min_precision)]
    best = valid.loc[valid["cost"].idxmin()].to_dict() if len(valid) else sweep_df.loc[sweep_df["cost"].idxmin()].to_dict()
    return sweep_df, best
