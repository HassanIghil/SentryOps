"""FastAPI entrypoint for the SentryOps AI insights service."""
from __future__ import annotations

import logging
from datetime import datetime, timezone

from fastapi import FastAPI, HTTPException, Query
from fastapi.middleware.cors import CORSMiddleware

from app.anomaly import detect_anomalies
from app.config import get_settings
from app.db import fetch_daily_volumes, fetch_sync_logs
from app.forecast import forecast_disk_usage, forecast_volume
from app.predictor import predict_failure_risk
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


@app.get("/insights/failure-risk")
def failure_risk(
    server_id: int | None = Query(default=None, description="Filter by server"),
    days: int = Query(default=90, ge=1, le=365),
):
    """Score the latest run for each server using the trained failure model."""
    try:
        logs = fetch_sync_logs(server_id=server_id, days=days)
    except Exception as exc:
        logger.exception("DB error fetching logs for failure prediction")
        raise HTTPException(status_code=503, detail=f"Database unavailable: {exc}") from exc
    return predict_failure_risk(logs)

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

    anomalies = detect_anomalies(logs)
    volume_forecast = forecast_volume(daily)
    disk_usage_projection = forecast_disk_usage(daily)
    threshold_suggestions = suggest_thresholds(logs)
    failure_risk = predict_failure_risk(logs)
    server_insights = _build_server_insights(anomalies, threshold_suggestions, volume_forecast, disk_usage_projection)
    summary_card = _build_summary_card(server_insights, logs, threshold_suggestions, daily)

    return {
        "generated_at": datetime.now(timezone.utc).isoformat(),
        "summary": summary_card,
        "priority_servers": server_insights[:5],
        "top_actions": _build_top_actions(server_insights),
        "anomalies": anomalies,
        "volume_forecast": volume_forecast,
        "disk_usage_projection": disk_usage_projection,
        "threshold_suggestions": threshold_suggestions,
        "failure_risk": failure_risk,
    }


def _build_server_insights(
    anomalies: list[dict],
    threshold_suggestions: list[dict],
    volume_forecast: list[dict],
    disk_usage_projection: list[dict],
) -> list[dict]:
    servers: dict[int, dict] = {}

    def ensure(server_id: int, hostname: str | None = None) -> dict:
        record = servers.setdefault(
            server_id,
            {
                "server_id": server_id,
                "hostname": hostname or f"Server {server_id}",
                "anomaly_count": 0,
                "failed_count": 0,
                "latest_status": None,
                "last_seen": None,
                "anomaly_scores": [],
                "signals": [],
                "thresholds": [],
                "forecast_volume_bytes": None,
                "forecast_trend_bytes": None,
                "current_cumulative_bytes": None,
                "projected_cumulative_bytes": None,
                "trend_slope_per_day": None,
                "failure_rate": None,
            },
        )
        if hostname and record["hostname"].startswith("Server "):
            record["hostname"] = hostname
        return record

    for anomaly in anomalies:
        server_id = int(anomaly.get("server_id", 0))
        record = ensure(server_id, anomaly.get("hostname"))
        record["anomaly_count"] += 1
        record["anomaly_scores"].append(abs(float(anomaly.get("anomaly_score", 0))))
        record["latest_status"] = anomaly.get("status") or record["latest_status"]
        record["failed_count"] += 1 if anomaly.get("status") == "failed" else 0
        started_at = anomaly.get("started_at")
        if started_at and (record["last_seen"] is None or started_at > record["last_seen"]):
            record["last_seen"] = started_at
        record["signals"].append(
            {
                "kind": "anomaly",
                "label": "Statistical outlier",
                "detail": anomaly.get("reason", ""),
            }
        )

    for suggestion in threshold_suggestions:
        server_id = int(suggestion.get("server_id", 0))
        record = ensure(server_id, suggestion.get("hostname"))
        metric = str(suggestion.get("metric", ""))
        value = suggestion.get("value")
        record["thresholds"].append(suggestion)
        if metric == "failure_rate":
            record["failure_rate"] = float(value) * 100 if float(value) <= 1 else float(value)
        record["signals"].append(
            {
                "kind": "threshold",
                "label": _metric_label(metric),
                "detail": suggestion.get("rationale", ""),
            }
        )

    for forecast in volume_forecast:
        server_id = int(forecast.get("server_id", 0))
        record = ensure(server_id, forecast.get("hostname"))
        forecast_value = int(forecast.get("forecast_volume_bytes", 0))
        previous = record["forecast_volume_bytes"]
        record["forecast_volume_bytes"] = forecast_value
        if previous is not None:
            record["forecast_trend_bytes"] = forecast_value - previous

    for projection in disk_usage_projection:
        server_id = int(projection.get("server_id", 0))
        record = ensure(server_id, projection.get("hostname"))
        record["current_cumulative_bytes"] = int(projection.get("current_cumulative_bytes", 0))
        record["projected_cumulative_bytes"] = int(projection.get("projected_cumulative_bytes", 0))
        record["trend_slope_per_day"] = float(projection.get("trend_slope_per_day", 0))

    insights: list[dict] = []
    for record in servers.values():
        score = 0
        score += min(45, record["anomaly_count"] * 15)
        if record["failed_count"] > 0:
            score += 20
        if record["failure_rate"] is not None and record["failure_rate"] >= 10:
            score += min(20, int((record["failure_rate"] - 10) * 1.2))
        if record["forecast_trend_bytes"] is not None and record["forecast_trend_bytes"] > 0:
            score += 10
        if (
            record["projected_cumulative_bytes"] is not None
            and record["current_cumulative_bytes"] is not None
            and record["projected_cumulative_bytes"] > record["current_cumulative_bytes"]
        ):
            score += 10
        score = min(score, 100)

        severity = _severity_from_score(score)
        primary_issue = _primary_issue(record)
        recommended_actions = _recommended_actions(record)
        insights.append(
            {
                "server_id": record["server_id"],
                "hostname": record["hostname"],
                "severity": severity,
                "risk_score": score,
                "risk_label": _severity_label(severity),
                "anomaly_count": record["anomaly_count"],
                "failed_count": record["failed_count"],
                "latest_status": record["latest_status"],
                "last_seen": record["last_seen"],
                "summary": primary_issue,
                "signals": record["signals"][:4],
                "recommended_actions": recommended_actions,
                "forecast_volume_bytes": record["forecast_volume_bytes"],
                "forecast_trend_bytes": record["forecast_trend_bytes"],
                "current_cumulative_bytes": record["current_cumulative_bytes"],
                "projected_cumulative_bytes": record["projected_cumulative_bytes"],
                "trend_slope_per_day": record["trend_slope_per_day"],
                "failure_rate": record["failure_rate"],
            }
        )

    insights.sort(key=lambda item: (-int(item["risk_score"]), -int(item["anomaly_count"]), item["hostname"]))
    return insights


def _build_summary_card(server_insights: list[dict], logs, threshold_suggestions: list[dict], daily) -> dict:
    critical = sum(1 for item in server_insights if item["severity"] == "critical")
    high = sum(1 for item in server_insights if item["severity"] == "high")
    at_risk = sum(1 for item in server_insights if item["risk_score"] >= 30)

    if critical:
        headline = f"{critical} server{'s' if critical != 1 else ''} need immediate attention"
        status = "critical"
    elif high:
        headline = f"{high} server{'s' if high != 1 else ''} are drifting into risk"
        status = "warning"
    elif at_risk:
        headline = f"{at_risk} server{'s' if at_risk != 1 else ''} deserve a closer look"
        status = "watch"
    else:
        headline = "No critical drift detected"
        status = "stable"

    sample_count = len(logs) if hasattr(logs, "__len__") else 0
    confidence = 60
    if sample_count >= 14:
        confidence += 10
    if sample_count >= 30:
        confidence += 10
    if threshold_suggestions:
        confidence += 10
    if daily is not None and not daily.empty:
        confidence += 5

    confidence = min(confidence, 95)
    next_action = "Review the top-risk server and create an alert rule."
    if server_insights:
        top = server_insights[0]
        next_action = f"Create an alert for {top['hostname']} and inspect its latest trend."

    return {
        "status": status,
        "headline": headline,
        "subheadline": (
            f"{at_risk} servers flagged, {len(threshold_suggestions)} recommended thresholds, "
            f"and {len(server_insights)} prioritized signals."
        ),
        "confidence": confidence,
        "at_risk_servers": at_risk,
        "critical_servers": critical,
        "next_action": next_action,
    }


def _build_top_actions(server_insights: list[dict]) -> list[dict]:
    actions: list[dict] = []
    for item in server_insights[:3]:
        action = item["recommended_actions"][0] if item["recommended_actions"] else None
        actions.append(
            {
                "server_id": item["server_id"],
                "hostname": item["hostname"],
                "title": f"Focus on {item['hostname']}",
                "summary": item["summary"],
                "severity": item["severity"],
                "action": action,
            }
        )
    return actions


def _recommended_actions(record: dict) -> list[dict]:
    actions: list[dict] = []
    for threshold in record["thresholds"]:
        metric = threshold.get("metric")
        operator = threshold.get("operator")
        value = threshold.get("value")
        actions.append(
            {
                "label": f"Create { _metric_label(metric).lower() } alert",
                "action_type": "create_threshold",
                "metric": metric,
                "operator": operator,
                "value": value,
                "server_id": record["server_id"],
                "hostname": record["hostname"],
                "rationale": threshold.get("rationale", ""),
            }
        )
    if not actions:
        actions.append(
            {
                "label": "Open recent anomalies",
                "action_type": "inspect_anomalies",
                "server_id": record["server_id"],
                "hostname": record["hostname"],
                "rationale": "No ready-made threshold suggestion was available, so review the raw anomaly trail.",
            }
        )
    return actions[:3]


def _primary_issue(record: dict) -> str:
    if record["failed_count"] > 0:
        return "Recent failures suggest the backup chain is unstable."
    if record["anomaly_count"] > 0:
        return "Recent runs are behaving outside the normal pattern."
    if record["failure_rate"] is not None and record["failure_rate"] >= 10:
        return "Observed failure rate is above the safe threshold."
    if record["trend_slope_per_day"] is not None and record["trend_slope_per_day"] > 0:
        return "Storage pressure is increasing and should be reviewed."
    return "No immediate failure pattern, but keep this server under observation."


def _metric_label(metric: str) -> str:
    return {
        "volume_bytes": "Backup volume",
        "duration_seconds": "Duration",
        "failure_rate": "Failure rate",
    }.get(metric, metric.replace("_", " ").title())


def _severity_from_score(score: int) -> str:
    if score >= 80:
        return "critical"
    if score >= 55:
        return "high"
    if score >= 30:
        return "medium"
    return "low"


def _severity_label(severity: str) -> str:
    return {
        "critical": "Immediate attention",
        "high": "High risk",
        "medium": "Watch",
        "low": "Healthy",
    }.get(severity, "Watch")
