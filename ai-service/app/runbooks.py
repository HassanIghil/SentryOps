"""Automated runbook generation from symptoms and server state (Phase 4B)."""
from __future__ import annotations


def get_runbook(record: dict) -> list[dict]:
    """Decision-tree based runbook actions for a server insight record."""
    actions: list[dict] = []
    step = 0

    failure_rate_val = _parse_failure_rate(record.get("failure_rate"))

    if failure_rate_val > 0.3:
        step += 1
        actions.append({
            "step_order": step,
            "action": "Investigate immediately",
            "expected_impact": "Prevent data loss",
            "confidence": round(min(0.95, 0.5 + failure_rate_val * 0.8), 4),
        })
        step += 1
        actions.append({
            "step_order": step,
            "action": "Increase disk size",
            "expected_impact": "Prevent out-of-space failures",
            "confidence": 0.7,
        })
        step += 1
        actions.append({
            "step_order": step,
            "action": "Lower backup concurrency",
            "expected_impact": "Reduce resource contention",
            "confidence": 0.6,
        })

    volume_issue = _has_volume_issue(record)
    if volume_issue and failure_rate_val > 0.2:
        step += 1
        actions.append({
            "step_order": step,
            "action": "Reduce backup frequency",
            "expected_impact": "Lower resource utilization",
            "confidence": 0.75,
        })
        step += 1
        actions.append({
            "step_order": step,
            "action": "Increase retention",
            "expected_impact": "Ensure backup completeness",
            "confidence": 0.65,
        })
        step += 1
        actions.append({
            "step_order": step,
            "action": "Alert admin",
            "expected_impact": "Timely human intervention",
            "confidence": 0.85,
        })

    duration_issue = _has_duration_issue(record)
    if duration_issue:
        step += 1
        actions.append({
            "step_order": step,
            "action": "Check network bandwidth",
            "expected_impact": "Identify throughput issues",
            "confidence": 0.8,
        })
        step += 1
        actions.append({
            "step_order": step,
            "action": "Stagger backups",
            "expected_impact": "Reduce network congestion",
            "confidence": 0.7,
        })
        step += 1
        actions.append({
            "step_order": step,
            "action": "Alert admin",
            "expected_impact": "Timely human intervention",
            "confidence": 0.85,
        })

    return actions


def _has_volume_issue(record: dict) -> bool:
    for signal in record.get("signals", []):
        detail = signal.get("detail", "")
        if "volume" in detail.lower() and ("zero" in detail.lower() or "no data" in detail.lower()):
            return True
    for threshold in record.get("thresholds", []):
        if threshold.get("metric") == "volume_bytes" and threshold.get("operator") == "lt":
            return True
    return False


def _has_duration_issue(record: dict) -> bool:
    for signal in record.get("signals", []):
        detail = signal.get("detail", "")
        if "duration" in detail.lower() and ("abnormally long" in detail.lower() or "long" in detail.lower()):
            return True
    for threshold in record.get("thresholds", []):
        if threshold.get("metric") == "duration_seconds" and threshold.get("operator") == "gt":
            return True
    return False


def _parse_failure_rate(failure_rate):
    if failure_rate is None:
        return 0.0
    try:
        val = float(failure_rate)
        if val > 1:
            return val / 100.0
        return val
    except (ValueError, TypeError):
        return 0.0
