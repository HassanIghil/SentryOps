"""Dynamic alert threshold suggestions derived from historical baselines."""
from __future__ import annotations

import pandas as pd

from app.config import get_settings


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
        volumes = group["volume_copied_bytes"].astype(float)
        failure_rate = float((group["status"] == "failed").mean())

        vol_p5 = float(volumes.quantile(0.05))
        dur_p95 = float(durations.quantile(0.95))

        # Volume alert: flag runs significantly below the 5th percentile.
        suggestions.append(
            {
                "server_id": int(server_id),
                "hostname": hostname,
                "metric": "volume_bytes",
                "operator": "lt",
                "value": round(vol_p5, 2),
                "ai_recommended": True,
                "rationale": (
                    f"5th percentile of backup volume over {len(group)} runs. "
                    "Runs below this likely indicate a partial/failed backup."
                ),
            }
        )

        # Duration alert: flag runs above the 95th percentile.
        suggestions.append(
            {
                "server_id": int(server_id),
                "hostname": hostname,
                "metric": "duration_seconds",
                "operator": "gt",
                "value": round(dur_p95, 2),
                "ai_recommended": True,
                "rationale": (
                    f"95th percentile duration over {len(group)} runs. "
                    "Slower runs may indicate bandwidth or disk pressure."
                ),
            }
        )

        if failure_rate > 0.1:
            suggestions.append(
                {
                    "server_id": int(server_id),
                    "hostname": hostname,
                    "metric": "failure_rate",
                    "operator": "gt",
                    "value": round(failure_rate, 3),
                    "ai_recommended": True,
                    "rationale": (
                        f"Observed failure rate {failure_rate:.1%} exceeds 10%. "
                        "Investigate this server urgently."
                    ),
                }
            )

    return suggestions
