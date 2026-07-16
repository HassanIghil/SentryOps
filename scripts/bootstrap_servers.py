from __future__ import annotations

import pymysql

ROWS = [
    (1, "Backup Server 01", "srv-backup-01.gmsoft.local", "gmsoft-backup-01", "active", 1099511627776, 536870912000),
    (2, "Backup Server 02", "srv-backup-02.gmsoft.local", "gmsoft-backup-02", "active", 1099511627776, 644245094400),
    (3, "Database Replica", "srv-db-replica.gmsoft.local", "gmsoft-db-replica", "active", 1099511627776, 429496729600),
]

SQL = """
INSERT INTO servers
    (id, name, hostname, rclone_remote, status, disk_total_bytes, disk_used_bytes, created_at, updated_at)
VALUES
    (%s, %s, %s, %s, %s, %s, %s, NOW(), NOW())
ON DUPLICATE KEY UPDATE
    name = VALUES(name),
    hostname = VALUES(hostname),
    rclone_remote = VALUES(rclone_remote),
    status = VALUES(status),
    disk_total_bytes = VALUES(disk_total_bytes),
    disk_used_bytes = VALUES(disk_used_bytes),
    updated_at = NOW()
"""

conn = pymysql.connect(host="127.0.0.1", user="sentry", password="secret", database="sentryops")
try:
    with conn.cursor() as cur:
        cur.executemany(SQL, ROWS)
        conn.commit()
        cur.execute("SELECT id, hostname FROM servers ORDER BY id")
        for row in cur.fetchall():
            print(row)
finally:
    conn.close()
