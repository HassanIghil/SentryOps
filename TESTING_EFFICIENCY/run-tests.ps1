# SentryOps Testing — Quick Runner (Windows / PowerShell)
# Usage: .\run-tests.ps1 [pest|k6|stress|all]

param(
    [string]$Mode = "all"
)

$BASE_URL = if ($env:BASE_URL) { $env:BASE_URL } else { "http://192.168.31.157:8000" }
$AI_URL = if ($env:AI_URL) { $env:AI_URL } else { "http://127.0.0.1:8001" }
$INGEST_TOKEN = if ($env:INGEST_TOKEN) { $env:INGEST_TOKEN } else { "changeme-ingest-token" }

function Run-Pest {
    Write-Host "`n[Pest] Running API tests..." -ForegroundColor Yellow
    Push-Location "..\backend"
    if (Test-Path "vendor\bin\pest.bat") {
        & "vendor\bin\pest.bat" "..\TESTING_EFFICIENCY\SyncLogApiTest.php"
    } elseif (Test-Path "vendor\bin\pest") {
        & "vendor\bin\pest" "..\TESTING_EFFICIENCY\SyncLogApiTest.php"
    } else {
        Write-Host "Pest is not installed. Run: composer require pestphp/pest --dev" -ForegroundColor Red
    }
    Pop-Location
}

function Run-K6 {
    Write-Host "`n[k6] Running load tests..." -ForegroundColor Yellow
    $k6 = Get-Command k6 -ErrorAction SilentlyContinue
    if (-not $k6) {
        Write-Host "k6 not found. Install: choco install k6  (or)  winget install k6" -ForegroundColor Red
        return
    }
    & k6 run -e BASE_URL=$BASE_URL -e AI_URL=$AI_URL -e INGEST_TOKEN=$INGEST_TOKEN "load-test-k6.js"
}

function Run-K6Stress {
    Write-Host "`n[k6] Running stress tests..." -ForegroundColor Yellow
    $k6 = Get-Command k6 -ErrorAction SilentlyContinue
    if (-not $k6) {
        Write-Host "k6 not found. Install: choco install k6  (or)  winget install k6" -ForegroundColor Red
        return
    }
    & k6 run -e BASE_URL=$BASE_URL -e INGEST_TOKEN=$INGEST_TOKEN "stress-test-k6.js"
}

switch ($Mode) {
    "pest"   { Run-Pest }
    "k6"     { Run-K6 }
    "stress" { Run-K6Stress }
    "all"    { Run-Pest; Run-K6 }
    default  { Write-Host "Usage: .\run-tests.ps1 [pest|k6|stress|all]" -ForegroundColor Red }
}
