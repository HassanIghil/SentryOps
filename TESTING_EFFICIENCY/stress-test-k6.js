/**
 * SentryOps Stress Test — k6
 * Pure ingest hammering: 50 concurrent agents POSTing sync logs.
 *
 * Run:
 *   k6 run stress-test-k6.js
 */

import http from 'k6/http';
import { check, sleep } from 'k6';
import { Rate } from 'k6/metrics';

const ingestSuccessRate = new Rate('ingest_success_rate');

export const options = {
  stages: [
    { duration: '1m', target: 10 },
    { duration: '3m', target: 50 },
    { duration: '3m', target: 50 },
    { duration: '1m', target: 0 },
  ],
  thresholds: {
    'ingest_success_rate': ['rate>0.95'],
    'http_req_duration': ['p(95)<1000'],
  },
};

const BASE_URL = __ENV.BASE_URL || 'http://192.168.31.157:8000';
const INGEST_TOKEN = __ENV.INGEST_TOKEN || 'changeme-ingest-token';

export default function () {
  const payload = {
    server_id: Math.floor(Math.random() * 2) + 1,
    status: Math.random() > 0.95 ? 'failed' : 'success',
    volume_copied_bytes: Math.floor(Math.random() * 10_000_000_000),
    duration_seconds: Math.floor(Math.random() * 3600) + 60,
    bandwidth_bps: Math.floor(Math.random() * 100_000_000),
    files_transferred: Math.floor(Math.random() * 50000),
    started_at: new Date(Date.now() - Math.random() * 3600000).toISOString(),
    ended_at: new Date().toISOString(),
  };

  const res = http.post(`${BASE_URL}/api/sync-logs`, JSON.stringify(payload), {
    headers: {
      'Content-Type': 'application/json',
      'X-Ingest-Token': INGEST_TOKEN,
    },
  });

  const ok = check(res, {
    'stress ingest POST 201': (r) => r.status === 201,
  });

  ingestSuccessRate.add(ok);
  sleep(0.2);
}
