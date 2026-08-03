"""Load and score the trained failure model without contaminating current-run features.

The feature set must match `ml/prepare_dataset.py` exactly (leakage-safe: each run
only sees information available before it started).
"""
from __future__ import annotations
import os
from functools import lru_cache
from pathlib import Path
import joblib
import numpy as np
import pandas as pd

_FEATURES = [
    "volume_gb", "duration_seconds", "bandwidth_mbps", "files_log1p",
    "hour", "day_of_week", "is_weekend", "hour_sin", "hour_cos",
    "failure_rate_prev_3", "failure_rate_prev_10",
    "volume_gb_mean_prev_3", "volume_gb_mean_prev_10",
    "bandwidth_mbps_mean_prev_3", "bandwidth_mbps_mean_prev_10",
    "runs_seen",
]


@lru_cache(maxsize=1)
def load_artifact():
    path = Path(os.getenv("MODEL_PATH", "/models/failure_logistic.joblib"))
    if not path.exists():
        return None
    artifact = joblib.load(path)
    return artifact if isinstance(artifact, dict) and "model" in artifact else None


def _build_features(logs: pd.DataFrame) -> pd.DataFrame:
    """Build the same leakage-safe feature rows as ml/prepare_dataset.py."""
    df = logs.copy()
    df["started_at"] = pd.to_datetime(df["started_at"], utc=True, errors="coerce")
    df = df.dropna(subset=["started_at", "server_id"]).sort_values(["server_id", "started_at", "id"]).copy()
    for col in ["volume_copied_bytes", "duration_seconds", "bandwidth_bps", "files_transferred"]:
        if col in df.columns:
            df[col] = pd.to_numeric(df[col], errors="coerce").fillna(0).clip(lower=0)

    df["target_failed"] = (df["status"].eq("failed")).astype(int)
    df["hour"] = df["started_at"].dt.hour
    df["day_of_week"] = df["started_at"].dt.dayofweek
    df["is_weekend"] = (df["day_of_week"] >= 5).astype(int)
    df["hour_sin"] = np.sin(2 * np.pi * df["hour"] / 24)
    df["hour_cos"] = np.cos(2 * np.pi * df["hour"] / 24)
    df["volume_gb"] = df["volume_copied_bytes"] / 1024**3
    df["bandwidth_mbps"] = df["bandwidth_bps"] / 1024**2
    df["files_log1p"] = np.log1p(df["files_transferred"])

    grouped = df.groupby("server_id", group_keys=False)
    for window in (3, 10):
        df[f"failure_rate_prev_{window}"] = grouped["target_failed"].transform(
            lambda s: s.shift(1).rolling(window, min_periods=1).mean()
        )
        df[f"volume_gb_mean_prev_{window}"] = grouped["volume_gb"].transform(
            lambda s: s.shift(1).rolling(window, min_periods=1).mean()
        )
        df[f"bandwidth_mbps_mean_prev_{window}"] = grouped["bandwidth_mbps"].transform(
            lambda s: s.shift(1).rolling(window, min_periods=1).mean()
        )
    df["runs_seen"] = grouped.cumcount()

    df = df.replace([np.inf, -np.inf], np.nan).fillna(0)
    return df


def predict_failure_risk(logs: pd.DataFrame) -> dict:
    artifact = load_artifact()
    if artifact is None:
        return {"model_available": False, "model_path": os.getenv("MODEL_PATH", "/models/failure_logistic.joblib"), "predictions": []}

    model = artifact["model"]
    scaler = artifact.get("scaler")
    features = artifact.get("features") or _FEATURES
    if not features:
        return {"model_available": True, "predictions": [], "reason": "No features in artifact"}

    df = _build_features(logs)
    if df.empty:
        return {"model_available": True, "predictions": [], "reason": "No usable sync logs"}

    for f in features:
        if f not in df.columns:
            df[f] = 0

    latest = df.groupby("server_id", as_index=False).tail(1)
    X = latest[features].astype(float).values
    if scaler is not None:
        X = scaler.transform(X)
    probabilities = model.predict_proba(X)[:, 1]

    predictions = []
    for row, probability in zip(latest.to_dict("records"), probabilities):
        predictions.append({
            "server_id": int(row["server_id"]),
            "hostname": str(row.get("hostname", "")),
            "latest_sync_log_id": int(row["id"]),
            "started_at": row["started_at"].isoformat(),
            "failure_probability": round(float(probability), 4),
            "predicted_failure": bool(probability >= .5),
            "model": "logistic_regression",
        })
    return {"model_available": True, "predictions": predictions}
