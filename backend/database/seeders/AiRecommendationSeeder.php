<?php

namespace Database\Seeders;

use App\Models\AiRecommendation;
use App\Models\Server;
use App\Models\User;
use Illuminate\Database\Seeder;

class AiRecommendationSeeder extends Seeder
{
    public function run(): void
    {
        $server = Server::first();
        $user = User::first();

        if (! $server || ! $user) {
            return;
        }

        $recommendations = [
            [
                'server_id' => $server->id,
                'recommendation_type' => 'create_threshold',
                'title' => 'Create backup volume alert',
                'description' => 'Backup volume has been consistently low. Consider creating an alert threshold for volume_copied_bytes < 1GB.',
                'metadata' => [
                    'metric' => 'volume_copied_bytes',
                    'operator' => 'lt',
                    'value' => 1073741824,
                ],
                'confidence_score' => 82.5,
                'status' => 'pending',
            ],
            [
                'server_id' => $server->id,
                'recommendation_type' => 'increase_capacity',
                'title' => 'Increase disk capacity',
                'description' => 'Disk usage has grown 15% week-over-week. Estimated time until full: 14 days.',
                'metadata' => [
                    'current_used_bytes' => 800000000000,
                    'total_bytes' => 1000000000000,
                    'growth_rate' => 0.15,
                    'days_until_full' => 14,
                ],
                'confidence_score' => 91.0,
                'status' => 'pending',
            ],
            [
                'server_id' => $server->id,
                'recommendation_type' => 'inspect_anomalies',
                'title' => 'Unusual spike in sync duration',
                'description' => 'Sync duration spiked to 45 minutes (3x normal average of 15 minutes). Investigate possible network congestion.',
                'metadata' => [
                    'metric' => 'duration_seconds',
                    'observed_value' => 2700,
                    'expected_value' => 900,
                    'deviation' => 3.0,
                ],
                'confidence_score' => 76.3,
                'status' => 'pending',
            ],
            [
                'server_id' => $server->id,
                'recommendation_type' => 'reduce_frequency',
                'title' => 'Reduce sync frequency',
                'description' => 'Backup window shows 90% of syncs complete in under 5 minutes. Consider reducing frequency to save bandwidth.',
                'metadata' => [
                    'avg_duration' => 180,
                    'success_rate' => 0.98,
                    'recommended_interval' => 'every 4 hours',
                ],
                'confidence_score' => 65.0,
                'status' => 'applied',
                'applied_at' => now()->subDays(2),
                'applied_by' => $user->id,
            ],
            [
                'server_id' => $server->id,
                'recommendation_type' => 'create_threshold',
                'title' => 'Alert on high failure rate',
                'description' => 'Failure rate exceeded 10% in the last 24 hours. Set threshold for failed_runs > 2.',
                'metadata' => [
                    'metric' => 'failed_runs',
                    'operator' => 'gt',
                    'value' => 2,
                ],
                'confidence_score' => 88.0,
                'status' => 'ignored',
                'ignored_at' => now()->subDay(),
            ],
        ];

        foreach ($recommendations as $data) {
            AiRecommendation::create($data);
        }
    }
}
