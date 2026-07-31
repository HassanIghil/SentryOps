#!/bin/bash
# SentryOps Testing — Quick Runner (Linux / CI)
# Usage: ./run-tests.sh [pest|k6|stress|all]

set -e

SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
BACKEND_DIR="${SCRIPT_DIR}/../backend"
BASE_URL="${BASE_URL:-http://192.168.31.157:8000}"
AI_URL="${AI_URL:-http://127.0.0.1:8001}"
INGEST_TOKEN="${INGEST_TOKEN:-changeme-ingest-token}"

run_pest() {
    echo -e "\n[Pest] Running API tests..."
    cd "$BACKEND_DIR"
    ./vendor/bin/pest "$SCRIPT_DIR/SyncLogApiTest.php"
    cd - > /dev/null
}

run_k6() {
    echo -e "\n[k6] Running load tests..."
    k6 run -e BASE_URL="$BASE_URL" -e AI_URL="$AI_URL" -e INGEST_TOKEN="$INGEST_TOKEN" "$SCRIPT_DIR/load-test-k6.js"
}

run_k6_stress() {
    echo -e "\n[k6] Running stress tests..."
    k6 run -e BASE_URL="$BASE_URL" -e INGEST_TOKEN="$INGEST_TOKEN" "$SCRIPT_DIR/stress-test-k6.js"
}

case "${1:-all}" in
    pest)   run_pest ;;
    k6)     run_k6 ;;
    stress) run_k6_stress ;;
    all)    run_pest; run_k6 ;;
    *)      echo "Usage: $0 [pest|k6|stress|all]"; exit 1 ;;
esac
