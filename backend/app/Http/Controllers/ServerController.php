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

        $riskByServer = $this->failureRiskByServer();
        $heuristicRiskByServer = $this->heuristicRiskByServer();

        return $servers->map(function (Server $server) use ($copiedByServer, $lastSyncByServer, $riskByServer, $heuristicRiskByServer) {
            $risk = $riskByServer[$server->id] ?? null;
            $failureProbability = $risk ? (float) $risk['failure_probability'] : null;
            $mlRiskScore = $failureProbability !== null ? round($failureProbability * 100, 1) : null;
            $heuristicRiskScore = isset($heuristicRiskByServer[$server->id])
                ? (float) $heuristicRiskByServer[$server->id]
                : null;
            $riskScore = $mlRiskScore === null
                ? $heuristicRiskScore
                : ($heuristicRiskScore === null ? $mlRiskScore : max($mlRiskScore, $heuristicRiskScore));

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

    private function failureRiskByServer(): array
    {
        return Cache::remember('ai.failure-risk.by-server', now()->addSeconds(60), function () {
            $baseUrl = rtrim((string) config('services.ai.url', env('AI_SERVICE_URL', 'http://127.0.0.1:8001')), '/');

            try {
                $response = Http::timeout(3)->get("{$baseUrl}/insights/failure-risk");
                if (! $response->ok()) {
                    return [];
                }

                return collect($response->json('predictions', []))
                    ->keyBy('server_id')
                    ->all();
            } catch (\Throwable) {
                return [];
            }
        });
    }

    private function heuristicRiskByServer(): array
    {
        return Cache::remember('ai.insights-risk.by-server', now()->addSeconds(60), function () {
            $baseUrl = rtrim((string) config('services.ai.url', env('AI_SERVICE_URL', 'http://127.0.0.1:8001')), '/');

            try {
                $response = Http::timeout(5)->get("{$baseUrl}/insights/summary", ['days' => 30]);
                if (! $response->ok()) {
                    return [];
                }

                return collect($response->json('priority_servers', []))
                    ->mapWithKeys(fn ($row) => [
                        (int) $row['server_id'] => (float) $row['risk_score'],
                    ])
                    ->all();
            } catch (\Throwable) {
                return [];
            }
        });
    }

    private function dashboardStatus(Server $server, ?float $riskScore): string
    {
        if ($riskScore !== null && $riskScore >= 70) {
            return 'critical';
        }

        if ($riskScore !== null && $riskScore >= 40) {
            return 'warning';
        }

        return $server->status ?: 'active';
    }

    private function riskLabel(?float $riskScore): ?string
    {
        if ($riskScore === null) {
            return null;
        }

        if ($riskScore >= 70) {
            return 'High failure risk';
        }

        if ($riskScore >= 40) {
            return 'Elevated failure risk';
        }

        return 'Low failure risk';
    }
}
