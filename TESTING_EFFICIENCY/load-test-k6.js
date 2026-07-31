/**
 * SentryOps Load Test — k6
 *
 * Scenarios:
 *  1. Backup agent ingestion   (POST /api/sync-logs, X-Ingest-Token header)
 *  2. Dashboard API           (GET /api/servers, /api/sync-logs/stats, /api/sync-logs)
 *  3. AI insights service     (GET /insights/summary, /insights/failure-risk, /insights/anomalies)
 *
 * NOTE: Dashboard endpoints require a Sanctum bearer token. A login is
 * performed once in setup() and the token is shared by all VUs.
 *
 * Run:
 *   k6 run load-test-k6.js
 *   k6 run -e BASE_URL=http://192.168.31.157:8000 -e AI_URL=http://127.0.0.1:8001 load-test-k6.js
 */

import http from 'k6/http';
import { check, sleep, group } from 'k6';
import { Rate, Trend, Counter, Gauge } from 'k6/metrics';

const ingestSuccessRate = new Rate('ingest_success_rate');
const dashboardResponseTime = new Trend('dashboard_response_time');
const aiInsightsResponseTime = new Trend('ai_insights_response_time');
const failureCount = new Counter('failures');
const concurrentUsers = new Gauge('concurrent_users');

export const options = {
  stages: [
    { duration: '1m', target: 5 },    // Ramp up to 5 users
    { duration: '3m', target: 15 },   // Ramp up to 15 users
    { duration: '2m', target: 5 },    // Ramp down to 5 users
    { duration: '1m', target: 0 },    // Ramp down to 0 users
  ],
  thresholds: {
    'http_req_duration': ['p(95)<500', 'p(99)<1000'],
    'ingest_success_rate': ['rate>0.95'],
    'failures': ['count<50'],
  },
};

const BASE_URL = __ENV.BASE_URL || 'http://192.168.31.157:8000';
const AI_URL = __ENV.AI_URL || 'http://127.0.0.1:8001';
const INGEST_TOKEN = __ENV.INGEST_TOKEN || 'changeme-ingest-token';
const ADMIN_EMAIL = __ENV.ADMIN_EMAIL || 'admin@gmsoft.local';
const ADMIN_PASSWORD = __ENV.ADMIN_PASSWORD || 'password';

export function setup() {
  const loginRes = http.post(
    `${BASE_URL}/api/auth/login`,
    JSON.stringify({ email: ADMIN_EMAIL, password: ADMIN_PASSWORD }),
    { headers: { 'Content-Type': 'application/json' } }
  );

  const token = loginRes.json('token');
  if (!token) {
    throw new Error(`Login failed: ${loginRes.status} ${loginRes.body}`);
  }

  return { token };
}

export default function (authData) {
  concurrentUsers.add(1);

  const authHeaders = {
    Authorization: `Bearer ${authData.token}`,
    'Content-Type': 'application/json',
  };

  // ─────────────────────────────────────────────────────────────
  // GROUP 1: Backup Agent Ingestion
  // ─────────────────────────────────────────────────────────────
  group('Backup Agent — POST /api/sync-logs', () => {
    const serverId = Math.floor(Math.random() * 2) + 1;
    const payload = {
      server_id: serverId,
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

    const success = check(res, {
      'ingest POST 201 Created': (r) => r.status === 201,
      'ingest response has sync_log id': (r) => r.json('id') !== undefined,
    });

    ingestSuccessRate.add(success);
    if (!success) failureCount.add(1);
  });

  sleep(1);

  // ─────────────────────────────────────────────────────────────
  // GROUP 2: Dashboard API (requires bearer token)
  // ─────────────────────────────────────────────────────────────
  group('Dashboard API', () => {
    const serversRes = http.get(`${BASE_URL}/api/servers`, { headers: authHeaders });
    const serversOk = check(serversRes, {
      'servers GET 200': (r) => r.status === 200,
      'servers returns array': (r) => Array.isArray(r.json()),
    });
    dashboardResponseTime.add(serversRes.timings.duration);
    if (!serversOk) failureCount.add(1);

    sleep(0.5);

    const statsRes = http.get(`${BASE_URL}/api/sync-logs/stats`, { headers: authHeaders });
    const statsOk = check(statsRes, {
      'stats GET 200': (r) => r.status === 200,
      'stats has totals': (r) => r.json('totals') !== undefined,
      'stats has daily': (r) => Array.isArray(r.json('daily')),
    });
    dashboardResponseTime.add(statsRes.timings.duration);
    if (!statsOk) failureCount.add(1);

    sleep(0.5);

    const logsRes = http.get(`${BASE_URL}/api/sync-logs?page=1`, { headers: authHeaders });
    const logsOk = check(logsRes, {
      'logs GET 200': (r) => r.status === 200,
      'logs paginated': (r) => r.json('data') !== undefined,
    });
    dashboardResponseTime.add(logsRes.timings.duration);
    if (!logsOk) failureCount.add(1);
  });

  sleep(2);

  // ─────────────────────────────────────────────────────────────
  // GROUP 3: AI Service Insights (no auth)
  // ─────────────────────────────────────────────────────────────
  group('AI Service — /insights', () => {
    const serverId = Math.floor(Math.random() * 2) + 1;

    const summaryRes = http.get(`${AI_URL}/insights/summary?server_id=${serverId}`);
    const summaryOk = check(summaryRes, {
      'summary GET 200': (r) => r.status === 200,
      'summary has anomalies': (r) => Array.isArray(r.json('anomalies')),
      'summary has forecast': (r) => Array.isArray(r.json('volume_forecast')),
    });
    aiInsightsResponseTime.add(summaryRes.timings.duration);
    if (!summaryOk) failureCount.add(1);

    sleep(1);

    const riskRes = http.get(`${AI_URL}/insights/failure-risk?server_id=${serverId}`);
    const riskOk = check(riskRes, {
      'failure-risk GET 200': (r) => r.status === 200,
      'failure-risk has predictions': (r) => Array.isArray(r.json('predictions')),
    });
    aiInsightsResponseTime.add(riskRes.timings.duration);
    if (!riskOk) failureCount.add(1);

    sleep(0.5);

    const anomRes = http.get(`${AI_URL}/insights/anomalies?server_id=${serverId}&days=30`);
    const anomOk = check(anomRes, {
      'anomalies GET 200': (r) => r.status === 200,
      'anomalies has count': (r) => r.json('count') !== undefined,
    });
    aiInsightsResponseTime.add(anomRes.timings.duration);
    if (!anomOk) failureCount.add(1);
  });

  sleep(3);
}
