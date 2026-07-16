"""Train and evaluate a failure classifier without temporal leakage."""
from __future__ import annotations
import argparse, json
from pathlib import Path
import joblib
import pandas as pd
from sklearn.linear_model import LogisticRegression
from sklearn.metrics import accuracy_score, average_precision_score, classification_report, confusion_matrix, roc_auc_score
from sklearn.pipeline import Pipeline
from sklearn.preprocessing import StandardScaler

FEATURES = ["volume_gb", "duration_seconds", "bandwidth_mbps", "files_log1p", "hour", "day_of_week", "is_weekend", "hour_sin", "hour_cos", "failure_rate_prev_3", "failure_rate_prev_10", "volume_gb_mean_prev_3", "volume_gb_mean_prev_10", "bandwidth_mbps_mean_prev_3", "bandwidth_mbps_mean_prev_10", "runs_seen"]

def main():
    p = argparse.ArgumentParser(); p.add_argument("features_csv", type=Path); p.add_argument("--model-out", type=Path, default=Path("artifacts/failure_logistic.joblib")); p.add_argument("--metrics-out", type=Path, default=Path("artifacts/failure_metrics.json")); p.add_argument("--test-fraction", type=float, default=.2); args = p.parse_args()
    df = pd.read_csv(args.features_csv, parse_dates=["started_at"]).sort_values("started_at").reset_index(drop=True)
    if len(df) < 30: raise ValueError("At least 30 feature rows are required for a meaningful time split")
    split = int(len(df) * (1 - args.test_fraction)); train, test = df.iloc[:split], df.iloc[split:]
    if train.target_failed.nunique() < 2 or test.target_failed.nunique() < 2: raise ValueError("Train and test windows must each contain success and failed runs")
    model = Pipeline([("scale", StandardScaler()), ("classifier", LogisticRegression(max_iter=2000, class_weight="balanced"))])
    model.fit(train[FEATURES], train.target_failed); probabilities = model.predict_proba(test[FEATURES])[:, 1]; predictions = (probabilities >= .5).astype(int)
    metrics = {"rows": len(df), "train_rows": len(train), "test_rows": len(test), "train_end": train.started_at.max().isoformat(), "test_start": test.started_at.min().isoformat(), "roc_auc": roc_auc_score(test.target_failed, probabilities), "average_precision": average_precision_score(test.target_failed, probabilities), "accuracy": accuracy_score(test.target_failed, predictions), "confusion_matrix": confusion_matrix(test.target_failed, predictions).tolist(), "classification_report": classification_report(test.target_failed, predictions, output_dict=True, zero_division=0)}
    args.model_out.parent.mkdir(parents=True, exist_ok=True); args.metrics_out.parent.mkdir(parents=True, exist_ok=True); joblib.dump({"model": model, "features": FEATURES}, args.model_out); args.metrics_out.write_text(json.dumps(metrics, indent=2, default=str)); print(json.dumps(metrics, indent=2))
if __name__ == "__main__": main()