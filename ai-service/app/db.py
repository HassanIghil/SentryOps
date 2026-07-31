"""MySQL and SQLite access for the AI service. Reads sync_logs and servers."""
from __future__ import annotations

import json
import os
import sqlite3

import pandas as pd
import pymysql

from app.config import get_settings


def get_db_connection():
    """Return a database connection (MySQL or SQLite) and a boolean indicating if it is SQLite."""
    s = get_settings()
    if s.db_connection == "mysql":
        try:
            conn = pymysql.connect(
                host=s.db_host,
                port=s.db_port,
                user=s.db_user,
                password=s.db_password,
                database=s.db_name,
                cursorclass=pymysql.cursors.DictCursor,
                connect_timeout=3,
                read_timeout=10,
            )
            return conn, False
        except Exception:
            # Fallback to sqlite if mysql is unreachable
            pass

    # SQLite fallback
    path = s.db_sqlite_path
    if not os.path.isabs(path):
        base_dir = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
        path = os.path.abspath(os.path.join(base_dir, path))

    import logging
    logger = logging.getLogger("sentryops.ai")
    logger.info("SQLite path resolved to: %s (exists=%s)", path, os.path.exists(path))

    if not os.path.exists(path):
        raise FileNotFoundError(f"SQLite database not found at: {path}")

    conn = sqlite3.connect(path)
    conn.row_factory = sqlite3.Row
    return conn, True


def query_db(sql_mysql: str, sql_sqlite: str, params: list) -> list[dict]:
    """Execute a query against either MySQL or SQLite and return the results as a list of dicts."""
    conn, is_sqlite = get_db_connection()
    try:
        cur = conn.cursor()
        sql = sql_sqlite if is_sqlite else sql_mysql
        cur.execute(sql, params)
        rows = cur.fetchall()
        if is_sqlite:
            return [dict(row) for row in rows]
        else:
            return rows
    finally:
        conn.close()


def fetch_disk_capacity() -> dict[int, dict]:
    """Return a map of server_id -> {total_bytes, used_bytes} from servers."""
    sql_mysql = """
        SELECT id, COALESCE(disk_total_bytes, 0) AS total_bytes,
               COALESCE(disk_used_bytes, 0) AS used_bytes
        FROM servers
    """
    sql_sqlite = """
        SELECT id, COALESCE(disk_total_bytes, 0) AS total_bytes,
               COALESCE(disk_used_bytes, 0) AS used_bytes
        FROM servers
    """
    try:
        rows = query_db(sql_mysql, sql_sqlite, [])
        return {
            int(row["id"]): {
                "total_bytes": int(row["total_bytes"]),
                "used_bytes": int(row["used_bytes"]),
            }
            for row in rows
        }
    except Exception:
        return {}


def fetch_anomaly_whitelist(server_id: int | None = None) -> list[dict]:
    """Read whitelist patterns from the anomaly_whitelist table."""
    sql_mysql = """
        SELECT id, server_id, metric, operator, value, reason, created_at
        FROM anomaly_whitelist
    """
    sql_sqlite = """
        SELECT id, server_id, metric, operator, value, reason, created_at
        FROM anomaly_whitelist
    """
    params: list = []
    if server_id is not None:
        sql_mysql += " WHERE server_id = %s OR server_id IS NULL"
        sql_sqlite += " WHERE server_id = ? OR server_id IS NULL"
        params.append(server_id)
    return query_db(sql_mysql, sql_sqlite, params)


def fetch_sync_logs(server_id: int | None = None, days: int = 90) -> pd.DataFrame:
    """Return a DataFrame of sync logs, optionally filtered by server and window."""
    sql_mysql = """
        SELECT
            sl.id, sl.server_id, s.hostname, s.name AS server_name,
            sl.status, sl.volume_copied_bytes, sl.duration_seconds,
            sl.bandwidth_bps, sl.files_transferred,
            sl.error_message, sl.started_at, sl.ended_at
        FROM sync_logs sl
        JOIN servers s ON s.id = sl.server_id
        WHERE sl.started_at >= DATE_SUB(NOW(), INTERVAL %s DAY)
    """

    sql_sqlite = """
        SELECT
            sl.id, sl.server_id, s.hostname, s.name AS server_name,
            sl.status, sl.volume_copied_bytes, sl.duration_seconds,
            sl.bandwidth_bps, sl.files_transferred,
            sl.error_message, sl.started_at, sl.ended_at
        FROM sync_logs sl
        JOIN servers s ON s.id = sl.server_id
        WHERE sl.started_at >= datetime('now', '-' || ? || ' day')
    """

    params: list = [days]
    if server_id is not None:
        sql_mysql += " AND sl.server_id = %s"
        sql_sqlite += " AND sl.server_id = ?"
        params.append(server_id)

    sql_mysql += " ORDER BY sl.started_at ASC"
    sql_sqlite += " ORDER BY sl.started_at ASC"

    rows = query_db(sql_mysql, sql_sqlite, params)
    df = pd.DataFrame(rows)
    if not df.empty:
        df["started_at"] = pd.to_datetime(df["started_at"])
    return df


def fetch_daily_volumes(server_id: int | None = None, days: int = 90) -> pd.DataFrame:
    """Return daily aggregated backup volumes per server."""
    sql_mysql = """
        SELECT
            s.id AS server_id, s.hostname, s.name AS server_name,
            DATE(sl.started_at) AS day,
            SUM(sl.volume_copied_bytes) AS total_volume,
            COUNT(*) AS run_count,
            SUM(CASE WHEN sl.status = 'failed' THEN 1 ELSE 0 END) AS failed_count
        FROM sync_logs sl
        JOIN servers s ON s.id = sl.server_id
        WHERE sl.started_at >= DATE_SUB(NOW(), INTERVAL %s DAY)
        GROUP BY s.id, s.hostname, s.name, DATE(sl.started_at)
    """

    sql_sqlite = """
        SELECT
            s.id AS server_id, s.hostname, s.name AS server_name,
            DATE(sl.started_at) AS day,
            SUM(sl.volume_copied_bytes) AS total_volume,
            COUNT(*) AS run_count,
            SUM(CASE WHEN sl.status = 'failed' THEN 1 ELSE 0 END) AS failed_count
        FROM sync_logs sl
        JOIN servers s ON s.id = sl.server_id
        WHERE sl.started_at >= datetime('now', '-' || ? || ' day')
        GROUP BY s.id, s.hostname, s.name, DATE(sl.started_at)
    """

    params: list = [days]
    if server_id is not None:
        sql_mysql = sql_mysql.replace(
            "WHERE sl.started_at >= DATE_SUB(NOW(), INTERVAL %s DAY)",
            "WHERE sl.started_at >= DATE_SUB(NOW(), INTERVAL %s DAY) AND sl.server_id = %s",
        )
        sql_sqlite = sql_sqlite.replace(
            "WHERE sl.started_at >= datetime('now', '-' || ? || ' day')",
            "WHERE sl.started_at >= datetime('now', '-' || ? || ' day') AND sl.server_id = ?",
        )
        params.append(server_id)

    sql_mysql += " ORDER BY day ASC"
    sql_sqlite += " ORDER BY day ASC"

    rows = query_db(sql_mysql, sql_sqlite, params)
    df = pd.DataFrame(rows)
    if not df.empty:
        df["day"] = pd.to_datetime(df["day"])
    return df


def fetch_recommendation_statuses() -> dict[str, str]:
    """Return a map of recommendation_hash -> status from ai_recommendations."""
    sql_mysql = """
        SELECT recommendation_hash, status
        FROM ai_recommendations
        WHERE status IN ('applied', 'ignored')
    """
    sql_sqlite = """
        SELECT recommendation_hash, status
        FROM ai_recommendations
        WHERE status IN ('applied', 'ignored')
    """
    try:
        rows = query_db(sql_mysql, sql_sqlite, [])
        return {str(row["recommendation_hash"]): str(row["status"]) for row in rows}
    except Exception:
        return {}


def sync_recommendations_to_db(recommendations: list[dict]) -> None:
    """Upsert recommendations into ai_recommendations table."""
    import logging
    logger = logging.getLogger("sentryops.ai")
    if not recommendations:
        return
    s = get_settings()
    if s.db_connection != "mysql":
        logger.info("Skip ai_recommendations sync: not MySQL")
        return
    try:
        conn = pymysql.connect(
            host=s.db_host, port=s.db_port, user=s.db_user,
            password=s.db_password, database=s.db_name,
            connect_timeout=3, read_timeout=10,
        )
        with conn.cursor() as cur:
            sql = (
                "INSERT INTO ai_recommendations "
                "(recommendation_hash, server_id, recommendation_type, title, description, metadata, confidence_score, status, created_at, updated_at) "
                "VALUES (%s, %s, %s, %s, %s, %s, %s, 'pending', NOW(), NOW()) "
                "ON DUPLICATE KEY UPDATE "
                "server_id = VALUES(server_id), recommendation_type = VALUES(recommendation_type), "
                "title = VALUES(title), description = VALUES(description), "
                "metadata = VALUES(metadata), confidence_score = VALUES(confidence_score), "
                "updated_at = NOW()"
            )
            skip_keys = {"recommendation_id", "server_id", "started_at", "anomaly_score"}
            for rec in recommendations:
                cur.execute(sql, (
                    str(rec.get("recommendation_id", "")),
                    int(rec.get("server_id", 1)),
                    str(rec.get("recommendation_type", rec.get("kind", "unknown"))),
                    str(rec.get("title", rec.get("label", rec.get("reason", "")))[:255]),
                    str(rec.get("description", rec.get("detail", rec.get("reason", "")))[:1000]),
                    json.dumps({k: v for k, v in rec.items() if k not in skip_keys}),
                    float(rec.get("confidence", 0.7)),
                ))
        conn.commit()
        logger.info("Synced %d recommendations to DB", len(recommendations))
    except Exception:
        logger.exception("Failed to sync recommendations")
    finally:
        conn.close()
