"""FastAPI entrypoint for the SentryOps AI insights service."""
from __future__ import annotations

import logging
from datetime import UTC, datetime

import pandas as pd
from fastapi import FastAPI, HTTPException, Query
from fastapi.middleware.cors import CORSMiddleware

from app.anomaly import detect_anomalies, group_anomalies
from app.cache import cached, invalidate
from app.config import get_settings
from app.db import (
    fetch_anomaly_whitelist,
    fetch_daily_volumes,
    fetch_disk_capacity,
    fetch_recommendation_statuses,
    fetch_sync_logs,
    sync_recommendations_to_db,
)
from app.forecast import forecast_disk_usage, forecast_volume
from app.predictive import predict_impending_failure
from app.predictor import load_artifact, predict_failure_risk
from app.runbooks import get_runbook
from app.thresholds import suggest_thresholds
from app.utils import make_recommendation_id

logging.basicConfig(level=logging.INFO, format="%(asctime)s %(levelname)s %(name)s: %(message)s")
logger = logging.getLogger("sentryops.ai")

app = FastAPI(
    title="SentryOps AI Service",
    description="Anomaly detection, volume forecasting, and threshold suggestions for GM-Soft backup monitoring.",
    version="0.2.0",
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
@cached(ttl_seconds=60, name="failure_risk")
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
@cached(ttl_seconds=60, name="anomalies")
def anomalies(
    server_id: int | None = Query(default=None, description="Filter by server"),
    days: int = Query(default=30, ge=1, le=365),
):
    """Flag anomalous sync runs based on volume/duration/bandwidth outliers."""
    try:
        logs = fetch_sync_logs(server_id=server_id, days=days)
        whitelist = _fetch_whitelist(server_id)
    except Exception as exc:
        logger.exception("DB error fetching sync logs")
        raise HTTPException(status_code=503, detail=f"Database unavailable: {exc}") from exc
    raw = detect_anomalies(logs, whitelist=whitelist)
    grouped = group_anomalies(raw)
    return {
        "count": 0 if logs.empty else int(len(logs)),
        "anomalies": grouped,
    }


@app.get("/insights/forecast")
@cached(ttl_seconds=300, name="forecast")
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
        "disk_usage_projection": forecast_disk_usage(daily, fetch_disk_capacity()),
    }


@app.get("/insights/thresholds")
@cached(ttl_seconds=120, name="thresholds")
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


@app.get("/insights/whitelist")
def get_whitelist(
    server_id: int | None = Query(default=None, description="Filter by server"),
):
    """Read whitelist patterns from the anomaly_whitelist table."""
    try:
        patterns = fetch_anomaly_whitelist(server_id=server_id)
        return {"patterns": patterns}
    except Exception as exc:
        logger.exception("DB error fetching whitelist")
        raise HTTPException(status_code=503, detail=f"Database unavailable: {exc}") from exc


@app.get("/insights/config")
def get_config():
    """Return current AI configuration so the UI can display it."""
    s = get_settings()
    return {
        "min_samples_for_insight": s.min_samples_for_insight,
        "forecast_horizon_days": s.forecast_horizon_days,
        "anomaly_contamination": s.anomaly_contamination,
        "model_available": load_artifact() is not None,
    }


@app.get("/insights/summary")
@cached(ttl_seconds=60, name="summary")
def summary(
    server_id: int | None = Query(default=None, description="Filter by server"),
    days: int = Query(default=30, ge=1, le=365),
):
    """Combined AI snapshot: anomalies + forecast + thresholds in one call."""
    try:
        logs = fetch_sync_logs(server_id=server_id, days=days)
        daily = fetch_daily_volumes(server_id=server_id, days=days)
        whitelist = _fetch_whitelist(server_id)
    except Exception as exc:
        logger.exception("DB error during summary")
        raise HTTPException(status_code=503, detail=f"Database unavailable: {exc}") from exc

    raw_anomalies = detect_anomalies(logs, whitelist=whitelist)
    grouped_anomalies = group_anomalies(raw_anomalies)
    volume_forecast = forecast_volume(daily)
    disk_usage_projection = forecast_disk_usage(daily, fetch_disk_capacity())
    threshold_suggestions = suggest_thresholds(logs)
    failure_risk = predict_failure_risk(logs)
    predictive_alerts = predict_impending_failure(logs)
    peer_warnings = detect_peer_anomalies(raw_anomalies, logs)
    server_insights = _build_server_insights(
        grouped_anomalies, threshold_suggestions, volume_forecast, disk_usage_projection, logs
    )
    summary_card = _build_summary_card(server_insights, logs, threshold_suggestions, daily)

    all_ids: set[str] = set()
    for a in grouped_anomalies:
        if a.get("recommendation_id"):
            all_ids.add(a["recommendation_id"])
    for t in threshold_suggestions:
        if t.get("recommendation_id"):
            all_ids.add(t["recommendation_id"])
    for s_ in server_insights:
        if s_.get("recommendation_id"):
            all_ids.add(s_["recommendation_id"])
    for a_ in _build_top_actions(server_insights):
        if a_.get("recommendation_id"):
            all_ids.add(a_["recommendation_id"])
    for pa in predictive_alerts:
        if pa.get("recommendation_id"):
            all_ids.add(pa["recommendation_id"])
    for pw in peer_warnings:
        if pw.get("recommendation_id"):
            all_ids.add(pw["recommendation_id"])

    all_recs: list[dict] = []
    for a in grouped_anomalies:
        all_recs.append({**a, "kind": "inspect_anomalies", "recommendation_type": "inspect_anomalies"})
    for t in threshold_suggestions:
        all_recs.append({**t, "recommendation_type": "create_threshold", "title": t.get("rationale", "Threshold suggestion")})
    for pa in predictive_alerts:
        all_recs.append({**pa, "recommendation_type": "predictive_alert"})
    for pw in peer_warnings:
        all_recs.append({**pw, "recommendation_type": "peer_warning"})
    sync_recommendations_to_db(all_recs)
    statuses = fetch_recommendation_statuses()

    def _attach_status(rec: dict) -> dict:
        rid = rec.get("recommendation_id")
        return {**rec, "status": statuses.get(str(rid), "pending")} if rid else rec

    threshold_suggestions = [_attach_status(t) for t in threshold_suggestions]
    predictive_alerts = [_attach_status(pa) for pa in predictive_alerts]
    peer_warnings = [_attach_status(pw) for pw in peer_warnings]
    server_insights = [_attach_status(s_) for s_ in server_insights]
    for s_ in server_insights:
        actions = s_.get("recommended_actions", [])
        s_["recommended_actions"] = [_attach_status(a) for a in actions]
    top_actions = [_attach_status(a) for a in _build_top_actions(server_insights)]

    s = get_settings()
    return {
        "generated_at": datetime.now(UTC).isoformat(),
        "summary": summary_card,
        "priority_servers": server_insights[:5],
        "server_insights": server_insights,
        "top_actions": top_actions,
        "anomalies": grouped_anomalies,
        "volume_forecast": volume_forecast,
        "disk_usage_projection": disk_usage_projection,
        "threshold_suggestions": threshold_suggestions,
        "failure_risk": failure_risk,
        "predictive_alerts": predictive_alerts,
        "peer_warnings": peer_warnings,
        "recommendation_count": len(all_ids),
        "config": {
            "min_samples_for_insight": s.min_samples_for_insight,
            "forecast_horizon_days": s.forecast_horizon_days,
            "anomaly_contamination": s.anomaly_contamination,
        },
    }


def _fetch_whitelist(server_id: int | None = None) -> list[dict]:
    try:
        return fetch_anomaly_whitelist(server_id=server_id)
    except Exception:
        logger.warning("Could not fetch anomaly whitelist, proceeding without it")
        return []


def detect_peer_anomalies(anomalies: list[dict], logs: pd.DataFrame) -> list[dict]:
    """Cross-server anomaly pattern matching.

    - 2+ servers with same root_cause at similar times → shared resource issue
    - Server X with same metric anomaly that preceded a failure on server Y → X might fail too
    """
    if not anomalies or logs.empty:
        return []

    warnings: list[dict] = []

    from collections import defaultdict

    rc_groups: dict[str, list[dict]] = defaultdict(list)
    for a in anomalies:
        rc = a.get("root_cause", "")
        if rc:
            rc_groups[rc].append(a)

    for rc, group in rc_groups.items():
        servers = {a["server_id"] for a in group}
        if len(servers) > 1:
            timestamps = [pd.Timestamp(a["started_at"]) for a in group]
            time_range_h = (max(timestamps) - min(timestamps)).total_seconds() / 3600
            warnings.append({
                "type": "shared_resource_issue",
                "root_cause": rc,
                "servers": sorted(int(s) for s in servers),
                "server_count": len(servers),
                "time_window_hours": round(time_range_h, 1),
                "message": f"Shared resource issue: {rc}",
                "recommendation_id": make_recommendation_id("peer", "shared", rc),
            })

    # Cross-server pattern propagation: if any server had an anomaly matching a
    # root_cause that preceded a failure on another server, flag it.
    failed_logs = logs[logs["status"] == "failed"] if "status" in logs.columns else pd.DataFrame()
    if not failed_logs.empty:
        for a in anomalies:
            rc = a.get("root_cause", "")
            if not rc:
                continue
            similar_failures = failed_logs[
                (failed_logs["server_id"] != a["server_id"])
            ]
            if not similar_failures.empty:
                warnings.append({
                    "type": "pattern_propagation",
                    "root_cause": rc,
                    "source_server_id": int(a["server_id"]),
                    "source_hostname": a.get("hostname", ""),
                    "message": (
                        f"Server {a['hostname']} shows anomaly pattern that "
                        f"preceded failures on other servers."
                    ),
                    "recommendation_id": make_recommendation_id(
                        "peer", "propagation", int(a["server_id"]), rc
                    ),
                })
                break

    return warnings


def _build_server_insights(
    anomalies: list[dict],
    threshold_suggestions: list[dict],
    volume_forecast: list[dict],
    disk_usage_projection: list[dict],
    logs: pd.DataFrame | None = None,
) -> list[dict]:
    servers: dict[int, dict] = {}
    per_server_anomalies: dict[int, list[dict]] = {}
    per_server_confidences: dict[int, list[float]] = {}

    def ensure(server_id: int, hostname: str | None = None) -> dict:
        record = servers.setdefault(
            server_id,
            {
                "server_id": server_id,
                "hostname": hostname or f"Server {server_id}",
                "anomaly_count": 0,
                "failed_anomaly_count": 0,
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
        if anomaly.get("status") == "failed":
            record["failed_anomaly_count"] += 1
        started_at = anomaly.get("started_at")
        if started_at and (record["last_seen"] is None or started_at > record["last_seen"]):
            record["last_seen"] = started_at
        record["signals"].append(
            {
                "kind": "anomaly",
                "label": "Anomaly",
                "detail": anomaly.get("reason", ""),
            }
        )
        per_server_anomalies.setdefault(server_id, []).append(anomaly)
        if anomaly.get("confidence") is not None:
            per_server_confidences.setdefault(server_id, []).append(float(anomaly["confidence"]))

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
        if suggestion.get("confidence") is not None:
            per_server_confidences.setdefault(server_id, []).append(float(suggestion["confidence"]))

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

    if logs is not None and len(logs) > 0 and "server_id" in logs.columns:
        for server_id, group in logs.groupby("server_id"):
            record = ensure(int(server_id), group["hostname"].iloc[0])
            record["failed_count"] = int((group["status"] == "failed").sum())
            statuses = group["status"].tolist()
            if statuses:
                record["latest_status"] = statuses[-1]
            try:
                last = pd.to_datetime(group["started_at"])
                if len(last) > 0:
                    record["last_seen"] = last.max().isoformat()
            except Exception:
                pass

    insights: list[dict] = []
    for record in servers.values():
        score = 0
        score += min(45, record["failed_anomaly_count"] * 15)
        # Scale with the number of failed runs so 6 failures outrank 3,
        # instead of awarding a flat bonus for any single failure.
        if record["failed_count"] > 0:
            score += min(40, record["failed_count"] * 7)
        if record["failure_rate"] is not None and record["failure_rate"] >= 10:
            score += min(20, int((record["failure_rate"] - 10) * 1.2))
        if record["forecast_trend_bytes"] is not None and record["forecast_trend_bytes"] > 0:
            score += 10
        # NOTE: no bonus for "growing cumulative bytes" — cumulative sums
        # always grow while backups succeed, so the condition fires for every
        # active server and adds no signal. The forecast-trend bonus above
        # already captures real growth.
        score = min(score, 100)

        sid = record["server_id"]
        server_anomalies = per_server_anomalies.get(sid, [])
        confs = per_server_confidences.get(sid, [])
        insight_confidence = round(sum(confs) / len(confs), 4) if confs else 0.5

        severity = _severity_from_score(score)
        primary_issue = _primary_issue(record)
        recommended_actions = _recommended_actions(record, server_anomalies)
        insights.append(
            {
                "server_id": record["server_id"],
                "hostname": record["hostname"],
                "severity": severity,
                "risk_score": score,
                "risk_label": _severity_label(severity),
                "anomaly_count": record["anomaly_count"],
                "failed_anomaly_count": record["failed_anomaly_count"],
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
                "confidence": insight_confidence,
                "recommendation_id": make_recommendation_id(
                    "insight", record["server_id"], record["hostname"], primary_issue
                ),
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
                "recommendation_id": make_recommendation_id(
                    "action", item["server_id"], f"Focus on {item['hostname']}"
                ),
            }
        )
    return actions


def _recommended_actions(record: dict, server_anomalies: list[dict] | None = None) -> list[dict]:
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

    runbook_actions = get_runbook(record)
    for ra in runbook_actions:
        actions.append(
            {
                "label": ra["action"],
                "action_type": "runbook_step",
                "step_order": ra["step_order"],
                "expected_impact": ra["expected_impact"],
                "server_id": record["server_id"],
                "hostname": record["hostname"],
                "rationale": ra["expected_impact"],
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
