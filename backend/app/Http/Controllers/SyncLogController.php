<?php

namespace App\Http\Controllers;

use App\Models\Server;
use App\Models\SyncLog;
use Illuminate\Http\Request;
use Illuminate\Support\Facades\DB;

class SyncLogController extends Controller
{
    public function store(Request $request)
    {
        $providedToken = (string) $request->header('X-Ingest-Token');
        $expectedToken = (string) env('INGEST_API_TOKEN', '');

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

        return response()->json(SyncLog::create($data), 201);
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
            ->orderBy('created_at', 'desc')
            ->paginate(50);
    }
}
