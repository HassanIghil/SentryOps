"""Volume forecasting using statsmodels exponential smoothing."""
from __future__ import annotations

import pandas as pd
from statsmodels.tsa.holtwinters import ExponentialSmoothing

from app.config import get_settings


def _holt_winters_forecast(series: pd.Series, horizon: int) -> pd.Series:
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
        return fitted.forecast(horizon)
    except Exception:
        # Fall back to simple linear regression if model fails to converge.
        return _linear_forecast(series, horizon)


def _linear_forecast(series: pd.Series, horizon: int) -> pd.Series:
    import numpy as np
    x = np.arange(len(series))
    slope, intercept = np.polyfit(x, series.values, 1)
    last_day = series.index.max()
    future_idx = pd.date_range(
        start=last_day + pd.Timedelta(days=1),
        periods=horizon,
        freq="D"
    )
    future_vals = [intercept + slope * (len(series) + i) for i in range(horizon)]
    return pd.Series(future_vals, index=future_idx)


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
            # Not enough history for Holt-Winters; fall back to a simple
            # linear trend once a few daily points exist, otherwise skip.
            if len(series) < s.min_forecast_points:
                continue
            future = _linear_forecast(series, s.forecast_horizon_days)
        else:
            future = _holt_winters_forecast(series, s.forecast_horizon_days)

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


def forecast_disk_usage(
    daily: pd.DataFrame,
    capacity: dict[int, dict] | None = None,
) -> list[dict]:
    """Estimate when disk usage will cross common thresholds (simple linear trend).

    Uses the servers table disk telemetry (used/total) as the baseline and
    cumulative backup volume growth as the daily growth proxy. Returns the
    projected usage per server, including a usage_percent for the UI.
    """
    s = get_settings()
    capacity = capacity or {}
    if daily.empty:
        return []

    result: list[dict] = []
    for server_id, group in daily.groupby("server_id"):
        group = group.sort_values("day")
        series = group["total_volume"].astype(float).cumsum()
        if len(series) < s.min_forecast_points:
            continue
        hostname = group["hostname"].iloc[0]
        slope = (series.iloc[-1] - series.iloc[0]) / len(series)
        projected_volume = float(series.iloc[-1] + slope * s.forecast_horizon_days)

        cap = capacity.get(int(server_id), {})
        total_bytes = float(cap.get("total_bytes", 0))
        used_bytes = float(cap.get("used_bytes", 0))

        current_usage = used_bytes if used_bytes > 0 else float(series.iloc[-1])
        projected_usage = used_bytes if used_bytes > 0 else projected_volume
        if used_bytes > 0:
            projected_usage += max(0.0, projected_volume - float(series.iloc[-1]))

        current_percent = (current_usage / total_bytes * 100) if total_bytes > 0 else None
        projected_percent = (projected_usage / total_bytes * 100) if total_bytes > 0 else None

        result.append(
            {
                "server_id": int(server_id),
                "hostname": hostname,
                "current_cumulative_bytes": int(series.iloc[-1]),
                "projected_cumulative_bytes": int(projected_volume),
                "trend_slope_per_day": round(float(slope), 2),
                "usage_percent": round(projected_percent, 1) if projected_percent is not None else None,
                "current_usage_percent": round(current_percent, 1) if current_percent is not None else None,
            }
        )
    return result
