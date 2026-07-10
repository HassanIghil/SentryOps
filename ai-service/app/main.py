"""FastAPI entrypoint for the SentryOps AI insights service."""
from __future__ import annotations

import logging

from fastapi import FastAPI, HTTPException, Query
from fastapi.middleware.cors import CORSMiddleware

from app.anomaly import detect_anomalies
from app.config import get_settings
from app.db import fetch_daily_volumes, fetch_sync_logs
from app.forecast import forecast_disk_usage, forecast_volume
from app.thresholds import suggest_thresholds

logging.basicConfig(level=logging.INFO, format="%(asctime)s %(levelname)s %(name)s: %(message)s")
logger = logging.getLogger("sentryops.ai")

app = FastAPI(
    title="SentryOps AI Service",
    description="Anomaly detection, volume forecasting, and threshold suggestions for GM-Soft backup monitoring.",
    version="0.1.0",
)

app.add_middleware(
    CORSMiddleware,
    allow_origins=["*"],
    allow_credentials=True,
    allow_methods=["*"],
    allow_headers=["*"],
)


@app.get("/health")
def health():
    return {"status": "ok", "service": "sentryops-ai"}


@app.get("/insights/anomalies")
def anomalies(
    server_id: int | None = Query(default=None, description="Filter by server"),
    days: int = Query(default=30, ge=1, le=365),
):
    """Flag anomalous sync runs based on volume/duration/bandwidth outliers."""
    try:
        logs = fetch_sync_logs(server_id=server_id, days=days)
    except Exception as exc:
        logger.exception("DB error fetching sync logs")
        raise HTTPException(status_code=503, detail=f"Database unavailable: {exc}") from exc
    return {
        "count": 0 if logs.empty else int(len(logs)),
        "anomalies": detect_anomalies(logs),
    }


@app.get("/insights/forecast")
def forecast(
    server_id: int | None = Query(default=None, description="Filter by server"),
    days: int = Query(default=90, ge=1, le=365),
):
    """Forecast future daily backup volume and disk-usage pressure."""
    try:
        daily = fetch_daily_volumes(server_id=server_id, days=days)
    except Exception as exc:
        logger.exception("DB error fetching daily volumes")
        raise HTTPException(status_code=503, detail=f"Database unavailable: {exc}") from exc
    return {
        "horizon_days": get_settings().forecast_horizon_days,
        "volume_forecast": forecast_volume(daily),
        "disk_usage_projection": forecast_disk_usage(daily),
    }


@app.get("/insights/thresholds")
def thresholds(
    server_id: int | None = Query(default=None, description="Filter by server"),
    days: int = Query(default=90, ge=1, le=365),
):
    """Suggest dynamic alert thresholds derived from historical baselines."""
    try:
        logs = fetch_sync_logs(server_id=server_id, days=days)
    except Exception as exc:
        logger.exception("DB error fetching sync logs")
        raise HTTPException(status_code=503, detail=f"Database unavailable: {exc}") from exc
    return {"suggestions": suggest_thresholds(logs)}


@app.get("/insights/summary")
def summary(
    server_id: int | None = Query(default=None, description="Filter by server"),
    days: int = Query(default=30, ge=1, le=365),
):
    """Combined AI snapshot: anomalies + forecast + thresholds in one call."""
    try:
        logs = fetch_sync_logs(server_id=server_id, days=days)
        daily = fetch_daily_volumes(server_id=server_id, days=days)
    except Exception as exc:
        logger.exception("DB error during summary")
        raise HTTPException(status_code=503, detail=f"Database unavailable: {exc}") from exc
    return {
        "anomalies": detect_anomalies(logs),
        "volume_forecast": forecast_volume(daily),
        "disk_usage_projection": forecast_disk_usage(daily),
        "threshold_suggestions": suggest_thresholds(logs),
    }
