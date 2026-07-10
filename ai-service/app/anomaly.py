"""Anomaly detection on sync logs using Isolation Forest."""
from __future__ import annotations

import pandas as pd
from sklearn.ensemble import IsolationForest

from app.config import get_settings

_FEATURES = [
    "volume_copied_bytes",
    "duration_seconds",
    "bandwidth_bps",
    "files_transferred",
]


def detect_anomalies(logs: pd.DataFrame) -> list[dict]:
    """Flag anomalous sync runs. Returns a list of anomaly records."""
    settings = get_settings()
    if logs.empty or len(logs) < settings.min_samples_for_insight:
        return []

    df = logs.copy()
    feature_cols = [c for c in _FEATURES if c in df.columns]
    if not feature_cols:
        return []

    X = df[feature_cols].fillna(0).astype(float)
    if len(X) < settings.min_samples_for_insight * 2:
        # Too few samples for a robust model; fall back to z-score heuristic.
        return _zscore_anomalies(df, feature_cols)

    model = IsolationForest(
        contamination=settings.anomaly_contamination,
        random_state=42,
        n_jobs=-1,
    )
    model.fit(X)
    df["is_anomaly"] = model.predict(X) == -1
    df["anomaly_score"] = model.decision_function(X)

    anomalies = df[df["is_anomaly"]].copy()
    result: list[dict] = []
    for _, row in anomalies.iterrows():
        result.append(
            {
                "sync_log_id": int(row["id"]),
                "server_id": int(row["server_id"]),
                "hostname": row["hostname"],
                "started_at": row["started_at"].isoformat(),
                "status": row["status"],
                "volume_copied_bytes": int(row["volume_copied_bytes"]),
                "duration_seconds": int(row["duration_seconds"]),
                "anomaly_score": round(float(row["anomaly_score"]), 4),
                "reason": "Statistical outlier across volume/duration/bandwidth.",
            }
        )
    return result


def _zscore_anomalies(df: pd.DataFrame, feature_cols: list[str]) -> list[dict]:
    """Fallback: flag rows where any feature exceeds |z| > 3."""
    result: list[dict] = []
    if df.empty or not feature_cols:
        return []

    for col in feature_cols:
        series = df[col].astype(float)
        std = series.std()
        if std == 0 or pd.isna(std):
            continue
        z = (series - series.mean()) / std
        mask = z.abs() > 3
        for idx in df[mask].index:
            row = df.loc[idx]
            started_at = row["started_at"]
            started_at_str = started_at.isoformat() if hasattr(started_at, "isoformat") else str(started_at)
            result.append(
                {
                    "sync_log_id": int(row["id"]),
                    "server_id": int(row["server_id"]),
                    "hostname": row["hostname"],
                    "started_at": started_at_str,
                    "status": row["status"],
                    "volume_copied_bytes": int(row["volume_copied_bytes"]),
                    "duration_seconds": int(row["duration_seconds"]),
                    "anomaly_score": round(float(z.loc[idx]), 4),
                    "reason": f"{col} deviates >3 sigma from baseline.",
                }
            )
    # Deduplicate by sync_log_id, keeping the first.
    seen: set[int] = set()
    deduped: list[dict] = []
    for item in result:
        if item["sync_log_id"] in seen:
            continue
        seen.add(item["sync_log_id"])
        deduped.append(item)
    return deduped
