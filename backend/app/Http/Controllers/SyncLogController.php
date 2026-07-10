<?php

namespace App\Http\Controllers;

use App\Models\Server;
use App\Models\SyncLog;
use Illuminate\Support\Facades\DB;

class SyncLogController extends Controller
{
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

        return response()->json([
            'totals' => $aggregates,
            'daily' => $dailyVolume,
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
