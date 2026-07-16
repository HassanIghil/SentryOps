-- Export one row per observed backup run for model training.
-- Use a server-side date window so training does not silently mix future data.
SELECT
    sl.id,
    sl.server_id,
    s.hostname,
    s.name AS server_name,
    sl.status,
    sl.volume_copied_bytes,
    sl.duration_seconds,
    sl.bandwidth_bps,
    sl.files_transferred,
    sl.error_message,
    sl.started_at,
    sl.ended_at
FROM sync_logs AS sl
INNER JOIN servers AS s ON s.id = sl.server_id
WHERE sl.started_at IS NOT NULL
  AND sl.status IN ('success', 'failed')
  AND sl.started_at >= UTC_TIMESTAMP() - INTERVAL 90 DAY
ORDER BY sl.started_at ASC, sl.id ASC;