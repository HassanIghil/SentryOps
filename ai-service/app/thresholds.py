"""Dynamic alert threshold suggestions derived from historical baselines."""
from __future__ import annotations

import pandas as pd

from app.config import get_settings
from app.utils import make_recommendation_id


def _threshold_confidence(n_samples: int) -> float:
    if n_samples >= 30:
        return 0.9
    if n_samples >= 14:
        return round(0.6 + (n_samples - 14) * (0.9 - 0.6) / (30 - 14), 4)
    return 0.5


def suggest_thresholds(logs: pd.DataFrame) -> list[dict]:
    """Recommend per-server alert thresholds from historical stats.

    Suggests:
      - volume_bytes lower bound (P5) -> alert when backups shrink sharply
      - duration_seconds upper bound (P95) -> alert on slow runs
      - failure rate guard
    """
    s = get_settings()
    if logs.empty:
        return []

    suggestions: list[dict] = []
    for server_id, group in logs.groupby("server_id"):
        if len(group) < s.min_samples_for_insight:
            continue

        hostname = group["hostname"].iloc[0]
        durations = group["duration_seconds"].astype(float)
        successful = group[group["status"] == "success"]
        # Lower-bound volume suggestion must ignore runs that copied nothing:
        # failed runs and empty-source runs both report 0 bytes, which would
        # collapse P5 to 0 and produce a never-firing "volume < 0" alert.
        vol_success = successful[successful["volume_copied_bytes"] > 0]["volume_copied_bytes"].astype(float)
        failure_rate = float((group["status"] == "failed").mean())

        dur_p95 = float(durations.quantile(0.95))
        n = len(group)
        conf = _threshold_confidence(n)

        if len(vol_success) >= 5:
            vol_p5 = float(vol_success.quantile(0.05))
            suggestions.append({
                "server_id": int(server_id),
                "hostname": hostname,
                "metric": "volume_bytes",
                "operator": "lt",
                "value": round(vol_p5, 2),
                "ai_recommended": True,
                "confidence": conf,
                "recommendation_id": make_recommendation_id(
                    "threshold", int(server_id), "volume_bytes", "lt"
                ),
                "rationale": (
                    f"5th percentile of successful backup volume over {len(vol_success)} non-empty runs. "
                    "Runs below this likely indicate a partial/failed backup."
                ),
            })

        suggestions.append({
            "server_id": int(server_id),
            "hostname": hostname,
            "metric": "duration_seconds",
            "operator": "gt",
            "value": round(dur_p95, 2),
            "ai_recommended": True,
            "confidence": conf,
            "recommendation_id": make_recommendation_id(
                "threshold", int(server_id), "duration_seconds", "gt"
            ),
            "rationale": (
                f"95th percentile duration over {n} runs. "
                "Slower runs may indicate bandwidth or disk pressure."
            ),
        })

        if failure_rate > 0.1:
            suggestions.append({
                "server_id": int(server_id),
                "hostname": hostname,
                "metric": "failure_rate",
                "operator": "gt",
                "value": round(failure_rate, 3),
                "ai_recommended": True,
                "confidence": conf,
                "recommendation_id": make_recommendation_id(
                    "threshold", int(server_id), "failure_rate", "gt"
                ),
                "rationale": (
                    f"Observed failure rate {failure_rate:.1%} exceeds 10%. "
                    "Investigate this server urgently."
                ),
            })

    return suggestions
