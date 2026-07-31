"""Anomaly detection on sync logs using Isolation Forest."""
from __future__ import annotations

import pandas as pd
from sklearn.ensemble import IsolationForest

from app.config import get_settings
from app.utils import make_recommendation_id

_FEATURES = [
    "volume_copied_bytes",
    "duration_seconds",
    "bandwidth_bps",
    "files_transferred",
]


def _dominant_feature(row: pd.Series, feature_cols: list[str], baseline: pd.DataFrame) -> tuple[str, float]:
    best_col = feature_cols[0]
    best_z = 0.0
    for col in feature_cols:
        series = baseline[col].astype(float)
        std = series.std()
        if std == 0 or pd.isna(std):
            continue
        z = abs((float(row.get(col, 0)) - series.mean()) / std)
        if z > best_z:
            best_z = z
            best_col = col
    return best_col, float(row.get(best_col, 0))


def detect_anomalies(logs: pd.DataFrame, whitelist: list[dict] | None = None) -> list[dict]:
    """Flag anomalous sync runs. Returns a list of anomaly records."""
    settings = get_settings()
    if logs.empty or len(logs) < settings.min_samples_for_insight:
        return []

    df = logs.copy()
    for col in _FEATURES:
        if col in df.columns:
            df[col] = pd.to_numeric(df[col], errors="coerce").fillna(0)
    feature_cols = [c for c in _FEATURES if c in df.columns]
    if not feature_cols:
        return []

    X = df[feature_cols].astype(float)
    if len(X) < settings.min_samples_for_insight * 2:
        return _zscore_anomalies(df, feature_cols, whitelist)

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
        if pd.isna(row["started_at"]):
            continue
        server_id = int(row["server_id"])
        if _is_whitelisted(server_id, feature_cols, whitelist):
            continue
        anomaly_score = round(float(row["anomaly_score"]), 4)
        confidence = max(0.0, min(1.0, 1.0 - abs(anomaly_score)))
        root_cause = _analyze_root_cause(row, df)
        metric, fvalue = _dominant_feature(row, feature_cols, df)
        result.append(
            {
                "sync_log_id": int(row["id"]),
                "server_id": server_id,
                "hostname": row["hostname"],
                "started_at": row["started_at"].isoformat(),
                "status": row["status"],
                "volume_copied_bytes": int(row["volume_copied_bytes"]),
                "duration_seconds": int(row["duration_seconds"]),
                "bandwidth_bps": int(row.get("bandwidth_bps", 0)),
                "files_transferred": int(row.get("files_transferred", 0)),
                "anomaly_score": anomaly_score,
                "confidence": round(confidence, 4),
                "reason": "Statistical outlier across volume/duration/bandwidth.",
                "root_cause": root_cause,
                "metric": metric,
                "feature_value": fvalue,
                "recommendation_id": make_recommendation_id(
                    "anomaly", server_id, int(row["id"]), row["started_at"].isoformat()
                ),
            }
        )
    return result


def _zscore_anomalies(
    df: pd.DataFrame, feature_cols: list[str], whitelist: list[dict] | None = None
) -> list[dict]:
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
            server_id = int(row["server_id"])
            if _is_whitelisted(server_id, [col], whitelist):
                continue
            started_at = row["started_at"]
            started_at_str = started_at.isoformat() if hasattr(started_at, "isoformat") else str(started_at)
            anomaly_score = round(float(z.loc[idx]), 4)
            confidence = max(0.0, min(1.0, 1.0 - abs(anomaly_score)))
            root_cause = _zscore_root_cause(row, col, df)
            result.append(
                {
                    "sync_log_id": int(row["id"]),
                    "server_id": server_id,
                    "hostname": row["hostname"],
                    "started_at": started_at_str,
                    "status": row["status"],
                    "volume_copied_bytes": int(row["volume_copied_bytes"]),
                    "duration_seconds": int(row["duration_seconds"]),
                    "bandwidth_bps": int(row.get("bandwidth_bps", 0)),
                    "files_transferred": int(row.get("files_transferred", 0)),
                    "anomaly_score": anomaly_score,
                    "confidence": round(confidence, 4),
                    "reason": f"{col} deviates >3 sigma from baseline.",
                    "root_cause": root_cause,
                    "metric": col,
                    "feature_value": float(row.get(col, 0)),
                    "recommendation_id": make_recommendation_id(
                        "anomaly", server_id, int(row["id"]), started_at_str, col
                    ),
                }
            )
    seen: set[int] = set()
    deduped: list[dict] = []
    for item in result:
        if item["sync_log_id"] in seen:
            continue
        seen.add(item["sync_log_id"])
        deduped.append(item)
    return deduped


def _analyze_root_cause(row: pd.Series, df_full: pd.DataFrame) -> str:
    reasons: list[str] = []
    if int(row.get("volume_copied_bytes", 0)) == 0:
        reasons.append(
            "Backup produced no data. Likely cause: source directory empty, "
            "permission denied, or process crashed before writing."
        )

    if "duration_seconds" in df_full.columns:
        dur_p99 = float(df_full["duration_seconds"].quantile(0.99))
        if int(row.get("duration_seconds", 0)) > 2 * dur_p99:
            reasons.append(
                "Backup took abnormally long. Likely cause: disk I/O contention, "
                "network congestion, or large file changes."
            )

    if "bandwidth_bps" in df_full.columns:
        bw = float(row.get("bandwidth_bps", -1))
        dur = float(row.get("duration_seconds", 0))
        bw_threshold = float(df_full["bandwidth_bps"].quantile(0.05))
        if 0 <= bw < bw_threshold and dur > float(df_full["duration_seconds"].median()):
            reasons.append(
                "Network bottleneck detected. Likely cause: saturated uplink "
                "or throttled connection."
            )

    if str(row.get("status", "")) == "failed" and not pd.isna(row.get("error_message")) and row.get("error_message"):
        reasons.append(f"Backup failed with error: {row['error_message']}")

    return "; ".join(reasons) if reasons else "Statistical outlier across volume/duration/bandwidth."


def _zscore_root_cause(row: pd.Series, col: str, df_full: pd.DataFrame) -> str:
    if col == "volume_copied_bytes" and int(row.get("volume_copied_bytes", 0)) == 0:
        return (
            "Backup produced no data. Likely cause: source directory empty, "
            "permission denied, or process crashed before writing."
        )
    if col == "duration_seconds" and "duration_seconds" in df_full.columns:
        dur_p99 = float(df_full["duration_seconds"].quantile(0.99))
        if int(row.get("duration_seconds", 0)) > 2 * dur_p99:
            return (
                "Backup took abnormally long. Likely cause: disk I/O contention, "
                "network congestion, or large file changes."
            )
    if col == "bandwidth_bps" and "bandwidth_bps" in df_full.columns:
        bw = float(row.get("bandwidth_bps", -1))
        dur = float(row.get("duration_seconds", 0))
        bw_threshold = float(df_full["bandwidth_bps"].quantile(0.05))
        if 0 <= bw < bw_threshold and dur > float(df_full["duration_seconds"].median()):
            return (
                "Network bottleneck detected. Likely cause: saturated uplink "
                "or throttled connection."
            )
    if str(row.get("status", "")) == "failed" and not pd.isna(row.get("error_message")) and row.get("error_message"):
        return f"Backup failed with error: {row['error_message']}"
    return f"{col} deviates >3 sigma from baseline."


def _is_whitelisted(server_id: int, metrics: list[str], whitelist: list[dict] | None) -> bool:
    if not whitelist:
        return False
    for entry in whitelist:
        ws = entry.get("server_id")
        wm = entry.get("metric")
        if (ws is None or ws == server_id) and wm in metrics:
            return True
    return False


def group_anomalies(anomalies: list[dict]) -> list[dict]:
    if not anomalies:
        return []

    result = [dict(a) for a in anomalies]

    for a in result:
        a["group_id"] = None
        a["group_type"] = "single"
        a["group_count"] = 1

    sorted_anoms = sorted(result, key=lambda a: (a["server_id"], a["started_at"]))

    cluster_counter = 0
    i = 0
    while i < len(sorted_anoms):
        server_id = sorted_anoms[i]["server_id"]
        cluster = [sorted_anoms[i]]
        j = i + 1
        while j < len(sorted_anoms) and sorted_anoms[j]["server_id"] == server_id:
            prev_ts = pd.Timestamp(cluster[-1]["started_at"])
            curr_ts = pd.Timestamp(sorted_anoms[j]["started_at"])
            if (curr_ts - prev_ts).total_seconds() <= 3600:
                cluster.append(sorted_anoms[j])
                j += 1
            else:
                break
        if len(cluster) > 1:
            cluster_counter += 1
            gid = make_recommendation_id("cluster", cluster_counter)
            for a in cluster:
                a["group_id"] = gid
                a["group_type"] = "consecutive"
                a["group_count"] = len(cluster)
        i = j

    from collections import defaultdict

    rc_groups: dict[str, list[dict]] = defaultdict(list)
    for a in result:
        rc = a.get("root_cause", "")
        if rc:
            rc_groups[rc].append(a)

    widespread_counter = 0
    for rc, group in rc_groups.items():
        servers = {a["server_id"] for a in group}
        if len(servers) > 1:
            widespread_counter += 1
            gid = make_recommendation_id("widespread", widespread_counter, rc)
            for a in group:
                a["group_id"] = gid
                a["group_type"] = "widespread"
                a["group_count"] = len(group)

    return result
