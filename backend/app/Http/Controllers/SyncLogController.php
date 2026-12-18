<?php

namespace App\Http\Controllers;

use App\Models\AlertThreshold;
use App\Models\AppNotification;
use App\Models\Server;
use App\Models\SyncLog;
use App\Services\FcmService;
use Illuminate\Http\Request;
use Illuminate\Support\Facades\DB;
use Illuminate\Support\Facades\Log;

class SyncLogController extends Controller
{
    /** Per-run metrics that alert rules can target. */
    private const METRIC_FIELDS = [
        'volume_bytes' => 'volume_copied_bytes',
        'duration_seconds' => 'duration_seconds',
        'bandwidth_bps' => 'bandwidth_bps',
        'files_transferred' => 'files_transferred',
    ];

    public function store(Request $request)
    {
        $providedToken = (string) $request->header('X-Ingest-Token');
        $expectedToken = (string) config('services.ingest.token');

        abort_unless($expectedToken !== '' && hash_equals($expectedToken, $providedToken), 401);

        $data = $request->validate([
            'server_id' => ['required', 'integer', 'exists:servers,id'],
            'status' => ['required', 'string', 'in:success,failed,running'],
            'volume_copied_bytes' => ['nullable', 'integer', 'min:0'],
            'duration_seconds' => ['nullable', 'integer', 'min:0'],
            'bandwidth_bps' => ['nullable', 'numeric', 'min:0'],
            'files_transferred' => ['nullable', 'integer', 'min:0'],
            'error_message' => ['nullable', 'string'],
            'started_at' => ['nullable', 'date'],
            'ended_at' => ['nullable', 'date', 'after_or_equal:started_at'],
        ]);

        $log = SyncLog::create($data);

        // Only alert on failures that actually copied data (a 0-byte failure
        // means nothing was lost, so it would just be notification noise).
        if ($log->status === 'failed' && (int) $log->volume_copied_bytes > 0) {
            $hostname = $log->server?->hostname ?? 'server #' . $log->server_id;
            $title = 'Backup Failed on ' . $hostname;
            $body = 'Run #' . $log->id . ' lost ' . self::formatBytes((int) $log->volume_copied_bytes)
                . ' (' . $log->duration_seconds . 's)'
                . ($log->error_message ? ': ' . self::truncate($log->error_message, 80) : '');
            $data = [
                'type' => 'sync_fail',
                'server_id' => (string) $log->server_id,
                'run_id' => (string) $log->id,
                'volume_copied_bytes' => (string) $log->volume_copied_bytes,
                'duration_seconds' => (string) $log->duration_seconds,
            ];
            $this->recordNotification('sync_fail', $log, $title, $body, $data);
            try {
                app(FcmService::class)->notifyAll(title: $title, body: $body, data: $data);
            } catch (\Throwable $e) {
                Log::warning('FCM notify failed: ' . $e->getMessage());
            }
        } elseif ($log->status === 'success') {
            // Evaluate alert rules only on successful runs: a hard failure
            // already triggers its own dedicated push, so rules would only
            // duplicate the notification.
            $this->evaluateThresholds($log);
        }

        return response()->json($log, 201);
    }

    /**
     * Check active alert rules for the run's server and push a notification
     * for each breached rule (capped to avoid notification spam).
     */
    private function evaluateThresholds(SyncLog $log): void
    {
        $breached = AlertThreshold::where('server_id', $log->server_id)
            ->where('is_active', true)
            ->get()
            ->filter(fn (AlertThreshold $threshold) => $this->isBreached($threshold, $log))
            ->take(3);

        if ($breached->isEmpty()) {
            return;
        }

        $hostname = $log->server?->hostname ?? 'server #' . $log->server_id;
        foreach ($breached as $threshold) {
            $metric = $threshold->metric;
            $actual = $this->metricValue($metric, $log);
            $label = $this->metricLabel($metric);
            $title = $label . ' Alert on ' . $hostname;
            $body = 'Run #' . $log->id . ' reported ' . $this->formatMetric($metric, $actual)
                . ' — breaches the "' . $threshold->operator . ' ' . $this->formatMetric($metric, (float) $threshold->value) . '" rule';
            $data = [
                'type' => 'threshold_breach',
                'threshold_id' => (string) $threshold->id,
                'server_id' => (string) $log->server_id,
                'run_id' => (string) $log->id,
                'metric' => $metric,
                'operator' => $threshold->operator,
                'threshold_value' => (string) $threshold->value,
                'actual_value' => (string) $actual,
            ];
            $this->recordNotification('threshold_breach', $log, $title, $body, $data);
            try {
                app(FcmService::class)->notifyAll(title: $title, body: $body, data: $data);
            } catch (\Throwable $e) {
                Log::warning('FCM threshold notify failed: ' . $e->getMessage());
            }
        }
    }

    /**
     * Persist an alert so it is visible on the web/desktop Notifications
     * pages even when no FCM devices are registered. Never throws: a storage
     * hiccup must not break the ingest response.
     */
    private function recordNotification(string $type, SyncLog $log, string $title, string $body, array $data): void
    {
        try {
            AppNotification::create([
                'server_id' => $log->server_id,
                'run_id' => $log->id,
                'type' => $type,
                'title' => $title,
                'body' => $body,
                'data' => $data,
            ]);
        } catch (\Throwable $e) {
            Log::warning('Could not persist notification: ' . $e->getMessage());
        }
    }

    private function isBreached(AlertThreshold $threshold, SyncLog $log): bool
    {
        $actual = $this->metricValue($threshold->metric, $log);
        if ($actual === null) {
            return false;
        }
        $limit = (float) $threshold->value;
        return match ($threshold->operator) {
            'lt' => $actual < $limit,
            'lte' => $actual <= $limit,
            'gt' => $actual > $limit,
            'gte' => $actual >= $limit,
            'eq' => $actual == $limit,
            default => false,
        };
    }

    private function metricValue(string $metric, SyncLog $log): ?float
    {
        $field = self::METRIC_FIELDS[$metric] ?? null;
        return $field !== null && isset($log->{$field}) ? (float) $log->{$field} : null;
    }

    private function metricLabel(string $metric): string
    {
        return [
            'volume_bytes' => 'Backup Volume',
            'duration_seconds' => 'Sync Duration',
            'bandwidth_bps' => 'Bandwidth',
            'files_transferred' => 'Files Transferred',
        ][$metric] ?? str_replace('_', ' ', ucfirst($metric));
    }

    private function formatMetric(string $metric, float $value): string
    {
        return match ($metric) {
            'volume_bytes' => self::formatBytes((int) $value),
            'duration_seconds' => $value >= 60 ? number_format($value / 60, 1) . ' min' : number_format($value, 0) . ' s',
            'bandwidth_bps' => $value >= 1_000_000 ? number_format($value / 1_000_000, 1) . ' Mbps' : number_format($value / 1_000, 1) . ' kbps',
            default => number_format($value, 0),
        };
    }

    private static function formatBytes(int $bytes): string
    {
        if ($bytes >= 1_073_741_824) {
            return number_format($bytes / 1_073_741_824, 1) . ' GB';
        }
        if ($bytes >= 1_048_576) {
            return number_format($bytes / 1_048_576, 1) . ' MB';
        }
        return number_format($bytes / 1024, 1) . ' KB';
    }

    private static function truncate(string $value, int $length): string
    {
        return mb_strlen($value) > $length ? mb_substr($value, 0, $length) . '…' : $value;
    }
    public function index()
    {
        return SyncLog::with('server')->paginate(50);
    }

    public function stats()
    {
        $dailyVolume = SyncLog::select(
            DB::raw('DATE(started_at) as date'),
            DB::raw('COALESCE(SUM(volume_copied_bytes), 0) as total_volume'),
            DB::raw("COALESCE(SUM(CASE WHEN status = 'failed' THEN 1 ELSE 0 END), 0) as failed_count"),
        )
            ->whereNotNull('started_at')
            ->groupBy(DB::raw('DATE(started_at)'))
            ->orderBy('date', 'desc')
            ->get();

        $aggregates = SyncLog::select(
            DB::raw('COALESCE(SUM(volume_copied_bytes), 0) as volume_bytes'),
            DB::raw('COALESCE(AVG(duration_seconds), 0) as avg_duration'),
            DB::raw('COALESCE(AVG(bandwidth_bps), 0) as avg_bandwidth'),
            DB::raw('COUNT(*) as total_runs'),
            DB::raw("COALESCE(SUM(CASE WHEN status = 'failed' THEN 1 ELSE 0 END), 0) as failed_runs"),
        )->first();

        $recentRuns = SyncLog::with('server')
            ->whereNotNull('started_at')
            ->orderBy('started_at', 'desc')
            ->orderBy('id', 'desc')
            ->limit(30)
            ->get()
            ->reverse()
            ->values();

        return response()->json([
            'totals' => [
                'volume_bytes' => (float) ($aggregates->volume_bytes ?? 0),
                'avg_duration' => (float) ($aggregates->avg_duration ?? 0),
                'avg_bandwidth' => (float) ($aggregates->avg_bandwidth ?? 0),
                'total_runs' => (int) ($aggregates->total_runs ?? 0),
                'failed_runs' => (int) ($aggregates->failed_runs ?? 0),
            ],
            'daily' => $dailyVolume->map(fn ($row) => [
                'date' => $row->date,
                'total_volume' => (float) ($row->total_volume ?? 0),
                'failed_count' => (int) ($row->failed_count ?? 0),
            ]),
            'recent_runs' => $recentRuns->map(fn ($row) => [
                'id' => (int) $row->id,
                'server_id' => (int) $row->server_id,
                'hostname' => $row->server?->hostname,
                'status' => $row->status,
                'volume_copied_bytes' => (float) ($row->volume_copied_bytes ?? 0),
                'started_at' => optional($row->started_at)->toISOString(),
            ]),
        ]);
    }

    public function byServer($serverId)
    {
        $server = Server::findOrFail($serverId);

        return SyncLog::where('server_id', $serverId)
            ->with('server')
            ->orderBy('started_at', 'desc')
            ->orderBy('id', 'desc')
            ->paginate(50);
    }
}
