"""Load and score the trained failure model without contaminating current-run features."""
from __future__ import annotations
import os
from functools import lru_cache
from pathlib import Path
import joblib
import numpy as np
import pandas as pd

@lru_cache(maxsize=1)
def load_artifact():
    path = Path(os.getenv("MODEL_PATH", "/models/failure_logistic.joblib"))
    if not path.exists(): return None
    artifact = joblib.load(path)
    return artifact if isinstance(artifact, dict) and "model" in artifact else None

def _value_col(artifact: dict) -> str:
    features = artifact.get("features", [])
    if not features: return "volume_copied_bytes"
    return "volume_copied_bytes"

def _build_lag_features(logs: pd.DataFrame, artifact: dict) -> pd.DataFrame:
    features = artifact.get("features", [])
    if logs.empty or "started_at" not in logs.columns:
        return pd.DataFrame()
    df = logs.copy()
    df["started_at"] = pd.to_datetime(df["started_at"], utc=True, errors="coerce")
    df = df.dropna(subset=["started_at"]).sort_values(["server_id", "started_at", "id"]).copy()
    df["volume_copied_bytes"] = pd.to_numeric(df["volume_copied_bytes"], errors="coerce").fillna(0).clip(lower=0)
    df["Value"] = df["volume_copied_bytes"] / 1e8
    grouped = df.groupby("server_id", group_keys=False)
    if "lag_1" in features: df["lag_1"] = grouped["Value"].shift(1)
    if "lag_2" in features: df["lag_2"] = grouped["Value"].shift(2)
    if "lag_3" in features: df["lag_3"] = grouped["Value"].shift(3)
    if "lag_12" in features: df["lag_12"] = grouped["Value"].shift(12)
    for f in features:
        if f not in df.columns: df[f] = 0
    df[features] = df[features].replace([np.inf, -np.inf], np.nan).fillna(0)
    df["hostname"] = df.get("hostname", "")
    return df

def predict_failure_risk(logs: pd.DataFrame) -> dict:
    artifact = load_artifact()
    if artifact is None: return {"model_available": False, "model_path": os.getenv("MODEL_PATH", "/models/failure_logistic.joblib"), "predictions": []}
    model = artifact["model"]
    scaler = artifact.get("scaler")
    features = artifact.get("features", [])
    if not features: return {"model_available": True, "predictions": [], "reason": "No features in artifact"}
    if logs.empty or "started_at" not in logs.columns:
        return {"model_available": True, "predictions": [], "reason": "No usable sync logs"}
    df = _build_lag_features(logs, artifact)
    if df.empty: return {"model_available": True, "predictions": [], "reason": "No usable sync logs"}
    latest = df.groupby("server_id", as_index=False).tail(1)
    X = latest[features].values
    if scaler is not None: X = scaler.transform(X)
    probabilities = model.predict_proba(X)[:, 1]
    predictions = []
    for row, probability in zip(latest.to_dict("records"), probabilities):
        predictions.append({"server_id": int(row["server_id"]), "hostname": str(row.get("hostname", "")), "latest_sync_log_id": int(row["id"]), "started_at": row["started_at"].isoformat(), "failure_probability": round(float(probability), 4), "predicted_failure": bool(probability >= .5), "model": "logistic_regression"})
    return {"model_available": True, "predictions": predictions}