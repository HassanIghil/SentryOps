<?php

namespace App\Console\Commands;

use App\Models\SyncLog;
use Illuminate\Console\Command;
use Carbon\Carbon;

class GenerateBackupLogs extends Command
{
    protected $signature = 'backup:simulate {--days=30}';
    protected $description = 'Generate realistic backup sync logs for testing AI insights';

    public function handle()
    {
        $days = (int)$this->option('days');
        $servers = [
            ['id' => 1, 'hostname' => 'srv-backup-01.gmsoft.local', 'name' => 'Backup Server 01', 'avg_volume' => 10_737_418_240, 'std_volume' => 2_147_483_648, 'avg_duration' => 180, 'std_duration' => 60],
            ['id' => 2, 'hostname' => 'srv-backup-02.gmsoft.local', 'name' => 'Backup Server 02', 'avg_volume' => 10_737_418_240, 'std_volume' => 4_294_967_296, 'avg_duration' => 360, 'std_duration' => 120],
            ['id' => 3, 'hostname' => 'srv-db-replica.gmsoft.local', 'name' => 'DB Replica', 'avg_volume' => 5_368_709_120, 'std_volume' => 1_073_741_824, 'avg_duration' => 180, 'std_duration' => 60],
        ];

        $this->info("Generating $days days of sync logs for " . count($servers) . " servers...");

        $logs = [];
        $count = 0;
        $startDate = Carbon::now()->subDays($days);

        for ($day = 0; $day < $days; $day++) {
            foreach ($servers as $server) {
                for ($run = 0; $run < 4; $run++) {
                    $volume = max(1, (int)($server['avg_volume'] + rand(-$server['std_volume'], $server['std_volume'])));
                    $duration = max(30, (int)($server['avg_duration'] + rand(-$server['std_duration'], $server['std_duration'])));
                    $filesTransferred = max(1, (int)(($volume / 10_737_418_240) * 3000 + rand(-500, 500)));
                    $status = rand(1, 100) > 95 ? 'failed' : 'success';
                    $bandwidth = $duration > 0 ? (int)($volume / $duration) : 0;
                    $errorMessage = $status === 'failed' ? 'Backup failed with error: disk space pressure' : null;

                    $started = $startDate->copy()->addDays($day)->addHours($run * 6)->addMinutes(rand(0, 30));
                    $ended = $started->copy()->addSeconds($duration);

                    $logs[] = [
                        'server_id' => $server['id'],
                        'status' => $status,
                        'volume_copied_bytes' => $volume,
                        'duration_seconds' => $duration,
                        'bandwidth_bps' => $bandwidth,
                        'files_transferred' => $filesTransferred,
                        'error_message' => $errorMessage,
                        'started_at' => $started,
                        'ended_at' => $ended,
                        'created_at' => now(),
                        'updated_at' => now(),
                    ];
                    $count++;

                    if ($count % 200 == 0) {
                        SyncLog::insert($logs);
                        $logs = [];
                        $this->line("  Inserted $count logs...");
                    }
                }
            }
        }

        if (!empty($logs)) {
            SyncLog::insert($logs);
        }

        $this->info("Done! Generated $count sync log records.");
        $this->info("Total: $days days x " . count($servers) . " servers x 4 runs/day = $count records.");
    }
}
