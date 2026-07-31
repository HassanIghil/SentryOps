"""Volume forecasting using statsmodels exponential smoothing."""
from __future__ import annotations

import pandas as pd
from statsmodels.tsa.holtwinters import ExponentialSmoothing

from app.config import get_settings


def forecast_volume(daily: pd.DataFrame) -> list[dict]:
    """Forecast future daily backup volume per server.

    Expects a DataFrame with columns: server_id, hostname, day, total_volume.
    Returns a list of forecast points for the next N days.
    """
    s = get_settings()
    if daily.empty:
        return []

    forecasts: list[dict] = []
    for server_id, group in daily.groupby("server_id"):
        group = group.sort_values("day").set_index("day")
        series = group["total_volume"].astype(float)

        if len(series) < s.min_samples_for_insight:
            # Not enough history; skip this server.
            continue

        try:
            model = ExponentialSmoothing(
                series,
                trend="add",
                seasonal=None,
                initialization_method="estimated",
                freq="D"
            )
            model.freq = "D"
            import warnings
            with warnings.catch_warnings():
                warnings.simplefilter("ignore", category=Warning)
                fitted = model.fit()
            future = fitted.forecast(s.forecast_horizon_days)
        except Exception:
            # Fall back to simple linear regression if model fails to converge.
            import numpy as np
            x = np.arange(len(series))
            slope, intercept = np.polyfit(x, series.values, 1)
            last_day = series.index.max()
            future_idx = pd.date_range(
                start=last_day + pd.Timedelta(days=1),
                periods=s.forecast_horizon_days,
                freq="D"
            )
            future_vals = [intercept + slope * (len(series) + i) for i in range(s.forecast_horizon_days)]
            future = pd.Series(future_vals, index=future_idx)

        hostname = group["hostname"].iloc[0]
        for day, value in future.items():
            forecasts.append(
                {
                    "server_id": int(server_id),
                    "hostname": hostname,
                    "day": day.strftime("%Y-%m-%d"),
                    "forecast_volume_bytes": max(0, int(round(float(value)))),
                    "is_forecast": True,
                }
            )
    return forecasts


def forecast_disk_usage(daily: pd.DataFrame) -> list[dict]:
    """Estimate when disk usage will cross common thresholds (simple linear trend).

    Uses cumulative volume as a proxy for growth pressure when disk telemetry
    is unavailable. Returns projected cumulative volume per server.
    """
    s = get_settings()
    if daily.empty:
        return []

    result: list[dict] = []
    for server_id, group in daily.groupby("server_id"):
        group = group.sort_values("day")
        series = group["total_volume"].astype(float).cumsum()
        if len(series) < s.min_samples_for_insight:
            continue
        hostname = group["hostname"].iloc[0]
        slope = (series.iloc[-1] - series.iloc[0]) / len(series)
        projected = float(series.iloc[-1] + slope * s.forecast_horizon_days)
        result.append(
            {
                "server_id": int(server_id),
                "hostname": hostname,
                "current_cumulative_bytes": int(series.iloc[-1]),
                "projected_cumulative_bytes": int(projected),
                "trend_slope_per_day": round(float(slope), 2),
            }
        )
    return result
