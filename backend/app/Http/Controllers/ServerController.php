<?php

namespace App\Http\Controllers;

use App\Models\Server;
use App\Models\SyncLog;
use Illuminate\Support\Facades\Cache;
use Illuminate\Support\Facades\DB;
use Illuminate\Support\Facades\Http;

class ServerController extends Controller
{
    public function index()
    {
        $servers = Server::query()
            ->withCount([
                'syncLogs as sync_runs_count',
                'syncLogs as failed_runs_count' => fn ($query) => $query->where('status', 'failed'),
                'syncLogs as successful_runs_count' => fn ($query) => $query->where('status', 'success'),
            ])
            ->orderBy('id')
            ->get();

        $copiedByServer = SyncLog::query()
            ->select('server_id', DB::raw('COALESCE(SUM(volume_copied_bytes), 0) as copied_bytes'))
            ->groupBy('server_id')
            ->pluck('copied_bytes', 'server_id');

        $lastSyncByServer = SyncLog::query()
            ->select('server_id', DB::raw('MAX(started_at) as last_sync_at'))
            ->whereNotNull('started_at')
            ->groupBy('server_id')
            ->pluck('last_sync_at', 'server_id');

        $riskByServer = $this->riskByServer();

        return $servers->map(function (Server $server) use ($copiedByServer, $lastSyncByServer, $riskByServer) {
            $risk = $riskByServer[$server->id] ?? null;
            $riskScore = $risk ? (float) $risk['risk_score'] : null;

            return [
                'id' => $server->id,
                'name' => $server->name,
                'hostname' => $server->hostname,
                'rclone_remote' => $server->rclone_remote,
                'status' => $this->dashboardStatus($server, $riskScore),
                'disk_total_bytes' => (int) ($server->disk_total_bytes ?? 0),
                'disk_used_bytes' => (int) ($server->disk_used_bytes ?? 0),
                'last_sync_at' => $lastSyncByServer[$server->id] ?? null,
                'sync_runs_count' => (int) $server->sync_runs_count,
                'successful_runs_count' => (int) $server->successful_runs_count,
                'failed_runs_count' => (int) $server->failed_runs_count,
                'copied_bytes' => (float) ($copiedByServer[$server->id] ?? 0),
                'risk_score' => $riskScore,
                'risk_label' => $this->riskLabel($riskScore),
            ];
        });
    }

    public function show($id)
    {
        $server = Server::with('syncLogs')->findOrFail($id);

        return $server;
    }

    /**
     * Composite AI risk score per server (0-100), matching the Insights screen.
     * Uses /insights/summary (anomalies + failures + trend + disk projection),
     * cached 60s on both sides.
     */
    private function riskByServer(): array
    {
        return Cache::remember('ai.risk.by-server', now()->addSeconds(60), function () {
            $baseUrl = rtrim((string) config('services.ai.url', env('AI_SERVICE_URL', 'http://127.0.0.1:8001')), '/');

            try {
                $response = Http::timeout(8)->get("{$baseUrl}/insights/summary");
                if (! $response->ok()) {
                    return [];
                }

                return collect($response->json('server_insights', []))
                    ->keyBy('server_id')
                    ->map(fn (array $insight) => [
                        'risk_score' => (float) $insight['risk_score'],
                        'severity' => $insight['severity'] ?? null,
                    ])
                    ->all();
            } catch (\Throwable) {
                return [];
            }
        });
    }

    private function dashboardStatus(Server $server, ?float $riskScore): string
    {
        if ($riskScore !== null && $riskScore >= 80) {
            return 'critical';
        }

        if ($riskScore !== null && $riskScore >= 55) {
            return 'warning';
        }

        return $server->status ?: 'active';
    }

    private function riskLabel(?float $riskScore): ?string
    {
        if ($riskScore === null) {
            return null;
        }

        if ($riskScore >= 80) {
            return 'Critical failure risk';
        }

        if ($riskScore >= 55) {
            return 'High failure risk';
        }

        if ($riskScore >= 30) {
            return 'Elevated failure risk';
        }

        return 'Low failure risk';
    }
}
