<?php

namespace Tests\Feature;

use App\Models\AlertThreshold;
use App\Models\Server;
use App\Services\FcmService;
use Illuminate\Foundation\Testing\RefreshDatabase;
use Mockery;
use Tests\TestCase;

class ThresholdBreachTest extends TestCase
{
    use RefreshDatabase;

    private const INGEST_TOKEN = 'test-ingest-token';

    protected function setUp(): void
    {
        parent::setUp();
        config()->set('services.ingest.token', self::INGEST_TOKEN);
    }

    private function seedServer(): Server
    {
        return Server::create([
            'name' => 'prod-backup-01',
            'hostname' => 'prod-backup-01',
            'rclone_remote' => 'gdrive:a',
            'status' => 'active',
        ]);
    }

    private function mockFcm(): Mockery\MockInterface
    {
        $mock = Mockery::mock(FcmService::class);
        $this->app->instance(FcmService::class, $mock);
        return $mock;
    }

    private function postSyncLog(array $overrides = [])
    {
        return $this->withHeader('X-Ingest-Token', self::INGEST_TOKEN)
            ->postJson('/api/sync-logs', array_merge([
                'server_id' => 1,
                'status' => 'success',
                'volume_copied_bytes' => 500_000,
                'duration_seconds' => 120,
                'bandwidth_bps' => 10_000_000,
                'files_transferred' => 3,
                'started_at' => '2026-08-03T10:00:00Z',
                'ended_at' => '2026-08-03T10:02:00Z',
            ], $overrides));
    }

    public function test_volume_rule_breach_pushes_notification(): void
    {
        $this->seedServer();
        AlertThreshold::create([
            'server_id' => 1,
            'metric' => 'volume_bytes',
            'operator' => 'lt',
            'value' => 1_000_000,
            'ai_recommended' => true,
            'is_active' => true,
        ]);

        $fcm = $this->mockFcm();
        $fcm->shouldReceive('notifyAll')
            ->once()
            ->withArgs(function (string $title, string $body, array $data) {
                return str_contains($title, 'Backup Volume Alert')
                    && str_contains($body, '488.3 KB')
                    && $data['type'] === 'threshold_breach'
                    && $data['metric'] === 'volume_bytes'
                    && $data['operator'] === 'lt';
            });

        $this->postSyncLog()->assertCreated();

        $this->assertDatabaseHas('app_notifications', [
            'server_id' => 1,
            'type' => 'threshold_breach',
            'is_read' => false,
        ]);
        $this->assertDatabaseCount('app_notifications', 1);
    }

    public function test_no_breach_no_notification(): void
    {
        $this->seedServer();
        AlertThreshold::create([
            'server_id' => 1,
            'metric' => 'volume_bytes',
            'operator' => 'lt',
            'value' => 1_000_000,
            'is_active' => true,
        ]);

        $fcm = $this->mockFcm();
        $fcm->shouldReceive('notifyAll')->never();

        $this->postSyncLog(['volume_copied_bytes' => 5_000_000])->assertCreated();
    }

    public function test_inactive_rule_never_fires(): void
    {
        $this->seedServer();
        AlertThreshold::create([
            'server_id' => 1,
            'metric' => 'volume_bytes',
            'operator' => 'lt',
            'value' => 1_000_000,
            'is_active' => false,
        ]);

        $fcm = $this->mockFcm();
        $fcm->shouldReceive('notifyAll')->never();

        $this->postSyncLog()->assertCreated();
    }

    public function test_failed_run_fires_failure_push_but_not_threshold_rule(): void
    {
        $this->seedServer();
        AlertThreshold::create([
            'server_id' => 1,
            'metric' => 'volume_bytes',
            'operator' => 'lt',
            'value' => 1_000_000,
            'is_active' => true,
        ]);

        $fcm = $this->mockFcm();
        $fcm->shouldReceive('notifyAll')
            ->once()
            ->withArgs(fn (string $title) => str_contains($title, 'Backup Failed'));

        $this->postSyncLog([
            'status' => 'failed',
            'volume_copied_bytes' => 500_000,
            'error_message' => 'boom',
        ])->assertCreated();

        $this->assertDatabaseHas('app_notifications', [
            'server_id' => 1,
            'type' => 'sync_fail',
        ]);
    }

    public function test_duration_rule_breach_fires_notification(): void
    {
        $this->seedServer();
        AlertThreshold::create([
            'server_id' => 1,
            'metric' => 'duration_seconds',
            'operator' => 'gt',
            'value' => 600,
            'is_active' => true,
        ]);

        $fcm = $this->mockFcm();
        $fcm->shouldReceive('notifyAll')
            ->once()
            ->withArgs(fn (string $title, string $body) =>
                str_contains($title, 'Sync Duration Alert') && str_contains($body, '10.0 min'));

        $this->postSyncLog(['duration_seconds' => 1800])->assertCreated();
    }

    public function test_other_servers_rules_do_not_fire(): void
    {
        $this->seedServer();
        Server::create([
            'name' => 'prod-backup-02',
            'hostname' => 'prod-backup-02',
            'rclone_remote' => 'gdrive:b',
            'status' => 'active',
        ]);
        AlertThreshold::create([
            'server_id' => 2,
            'metric' => 'volume_bytes',
            'operator' => 'lt',
            'value' => 1_000_000,
            'is_active' => true,
        ]);

        $fcm = $this->mockFcm();
        $fcm->shouldReceive('notifyAll')->never();

        $this->postSyncLog()->assertCreated();
    }
}
