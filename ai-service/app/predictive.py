"""Predictive alerts — impending failure detection (Phase 4A)."""
from __future__ import annotations

import pandas as pd

from app.utils import make_recommendation_id

_FEATURES = ["volume_copied_bytes", "duration_seconds", "bandwidth_bps", "files_transferred"]


def predict_impending_failure(logs: pd.DataFrame) -> list[dict]:
    """Analyze recent trend and predict servers at risk of failure.

    - 3+ anomalies in last 7 days AND failure_rate > 0.1  → HIGH risk in 24h
    - 2+ anomalies in last 7 days                          → MEDIUM risk in 48h
    - accelerating anomalies week-over-week                → WARNING: frequency rising
    """
    if logs.empty:
        return []

    df = logs.copy()
    df["started_at"] = pd.to_datetime(df["started_at"])

    now = df["started_at"].max()
    seven_days_ago = now - pd.Timedelta(days=7)
    recent = df[df["started_at"] >= seven_days_ago].copy()
    prev_start = seven_days_ago - pd.Timedelta(days=7)
    prev_week = df[(df["started_at"] >= prev_start) & (df["started_at"] < seven_days_ago)].copy()

    results: list[dict] = []
    for server_id, group in recent.groupby("server_id"):
        hostname = str(group["hostname"].iloc[0]) if "hostname" in group.columns else f"Server {server_id}"

        anomaly_count = _count_zscore_anomalies(group)
        failure_rate = float((group["status"] == "failed").mean()) if "status" in group.columns else 0.0

        prev_anomaly_count = _count_zscore_anomalies(prev_week[prev_week["server_id"] == server_id]) if not prev_week.empty else 0
        accelerating = anomaly_count > prev_anomaly_count > 0

        if anomaly_count >= 3 and failure_rate > 0.1:
            results.append({
                "server_id": int(server_id),
                "hostname": hostname,
                "risk_level": "high",
                "predicted_timeframe": "24h",
                "reason": "HIGH risk of failure in 24h",
                "confidence": round(min(0.95, 0.5 + anomaly_count * 0.1), 4),
                "recommendation_id": make_recommendation_id("predictive", int(server_id), "high"),
            })
        elif anomaly_count >= 2:
            results.append({
                "server_id": int(server_id),
                "hostname": hostname,
                "risk_level": "medium",
                "predicted_timeframe": "48h",
                "reason": "MEDIUM risk of failure in 48h",
                "confidence": round(min(0.85, 0.3 + anomaly_count * 0.15), 4),
                "recommendation_id": make_recommendation_id("predictive", int(server_id), "medium"),
            })
        elif accelerating:
            results.append({
                "server_id": int(server_id),
                "hostname": hostname,
                "risk_level": "low",
                "predicted_timeframe": "7d",
                "reason": "WARNING: anomaly frequency rising",
                "confidence": 0.5,
                "recommendation_id": make_recommendation_id("predictive", int(server_id), "low"),
            })

    return results


def _count_zscore_anomalies(group: pd.DataFrame) -> int:
    if group.empty:
        return 0
    count = 0
    for col in _FEATURES:
        if col not in group.columns:
            continue
        series = group[col].astype(float)
        std = series.std()
        if std == 0 or pd.isna(std):
            continue
        z = (series - series.mean()) / std
        count += int((z.abs() > 3).sum())
    return count
