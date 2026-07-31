<?php

use App\Models\AiRecommendation;
use App\Models\AlertThreshold;
use App\Models\Server;
use App\Models\SyncLog;
use App\Models\User;
use Illuminate\Foundation\Testing\RefreshDatabase;
use Laravel\Sanctum\Sanctum;

uses(Tests\TestCase::class, RefreshDatabase::class);

function ingestToken(): string
{
    return (string) env('INGEST_API_TOKEN', 'changeme-ingest-token');
}

function makeServer(string $name, string $hostname): Server
{
    return Server::create([
        'name' => $name,
        'hostname' => $hostname,
        'rclone_remote' => 'gdrive:' . strtolower($name),
        'status' => 'active',
    ]);
}

describe('Sync Log Ingest API', function () {
    beforeEach(function () {
        makeServer('prod-backup-01', 'prod-backup-01');
        makeServer('prod-backup-02', 'prod-backup-02');
    });

    test('POST /api/sync-logs requires X-Ingest-Token', function () {
        $this->postJson('/api/sync-logs', [
            'server_id' => 1,
            'status' => 'success',
            'volume_copied_bytes' => 1_000_000_000,
            'duration_seconds' => 300,
        ])->assertStatus(401);
    });

    test('POST /api/sync-logs rejects invalid token', function () {
        $this->postJson('/api/sync-logs', [
            'server_id' => 1,
            'status' => 'success',
        ], [
            'X-Ingest-Token' => 'wrong-token',
        ])->assertStatus(401);
    });

    test('POST /api/sync-logs creates sync log with valid token', function () {
        $payload = [
            'server_id' => 1,
            'status' => 'success',
            'volume_copied_bytes' => 5_000_000_000,
            'duration_seconds' => 600,
            'bandwidth_bps' => 50_000_000,
            'files_transferred' => 1234,
            'started_at' => now()->subHours(1)->toDateTimeString(),
            'ended_at' => now()->toDateTimeString(),
        ];

        $this->postJson('/api/sync-logs', $payload, [
            'X-Ingest-Token' => ingestToken(),
        ])->assertStatus(201)
            ->assertJsonStructure([
                'id',
                'server_id',
                'status',
                'volume_copied_bytes',
                'duration_seconds',
            ]);

        $this->assertDatabaseHas('sync_logs', [
            'server_id' => 1,
            'status' => 'success',
            'volume_copied_bytes' => 5_000_000_000,
        ]);
    });

    test('POST /api/sync-logs validates required fields', function () {
        $this->postJson('/api/sync-logs', [
            'volume_copied_bytes' => 1_000_000_000,
        ], [
            'X-Ingest-Token' => ingestToken(),
        ])->assertStatus(422)
            ->assertJsonValidationErrors(['server_id', 'status']);
    });

    test('POST /api/sync-logs rejects invalid server_id', function () {
        $this->postJson('/api/sync-logs', [
            'server_id' => 999,
            'status' => 'success',
        ], [
            'X-Ingest-Token' => ingestToken(),
        ])->assertStatus(422)
            ->assertJsonValidationErrors(['server_id']);
    });

    test('POST /api/sync-logs rejects invalid status', function () {
        $this->postJson('/api/sync-logs', [
            'server_id' => 1,
            'status' => 'invalid-status',
        ], [
            'X-Ingest-Token' => ingestToken(),
        ])->assertStatus(422)
            ->assertJsonValidationErrors(['status']);
    });

    test('POST /api/sync-logs rejects negative bytes', function () {
        $this->postJson('/api/sync-logs', [
            'server_id' => 1,
            'status' => 'success',
            'volume_copied_bytes' => -1000,
        ], [
            'X-Ingest-Token' => ingestToken(),
        ])->assertStatus(422)
            ->assertJsonValidationErrors(['volume_copied_bytes']);
    });
});

describe('Sync Log List and Stats API', function () {
    beforeEach(function () {
        makeServer('prod-backup-01', 'prod-backup-01');
        makeServer('prod-backup-02', 'prod-backup-02');
        Sanctum::actingAs(User::factory()->create());
    });

    test('GET /api/sync-logs returns paginated list', function () {
        for ($i = 0; $i < 15; $i++) {
            SyncLog::create([
                'server_id' => 1,
                'status' => 'success',
                'volume_copied_bytes' => 1_000_000_000,
                'duration_seconds' => 300,
                'started_at' => now()->subMinutes($i)->toDateTimeString(),
            ]);
        }

        $response = $this->getJson('/api/sync-logs?page=1');
        $response->assertStatus(200)
            ->assertJsonStructure([
                'data' => ['*' => ['id', 'server_id', 'status', 'volume_copied_bytes']],
            ]);

        expect(json_decode($response->getContent())->data)->toHaveCount(15);
    });

    test('GET /api/sync-logs/stats returns aggregates', function () {
        for ($i = 0; $i < 20; $i++) {
            SyncLog::create([
                'server_id' => 1,
                'status' => 'success',
                'volume_copied_bytes' => 1_000_000_000,
                'duration_seconds' => 300,
                'bandwidth_bps' => 50_000_000,
                'started_at' => now()->subDays($i)->toDateTimeString(),
            ]);
        }

        for ($i = 0; $i < 5; $i++) {
            SyncLog::create([
                'server_id' => 2,
                'status' => 'failed',
                'volume_copied_bytes' => 100_000_000,
                'duration_seconds' => 60,
                'started_at' => now()->subDays($i)->toDateTimeString(),
            ]);
        }

        $response = $this->getJson('/api/sync-logs/stats');
        $response->assertStatus(200)
            ->assertJsonStructure([
                'totals' => ['volume_bytes', 'avg_duration', 'total_runs', 'failed_runs'],
                'daily' => ['*' => ['date', 'total_volume', 'failed_count']],
                'recent_runs',
            ]);

        $json = json_decode($response->getContent());
        expect($json->totals->total_runs)->toBe(25);
        expect($json->totals->failed_runs)->toBe(5);
    });

    test('GET /api/servers/{server}/sync-logs filters by server', function () {
        for ($i = 0; $i < 10; $i++) {
            SyncLog::create([
                'server_id' => 1,
                'status' => 'success',
                'volume_copied_bytes' => 1_000_000_000,
                'started_at' => now()->subMinutes($i)->toDateTimeString(),
            ]);
        }

        for ($i = 0; $i < 5; $i++) {
            SyncLog::create([
                'server_id' => 2,
                'status' => 'success',
                'volume_copied_bytes' => 500_000_000,
                'started_at' => now()->subMinutes($i)->toDateTimeString(),
            ]);
        }

        $response = $this->getJson('/api/servers/1/sync-logs');
        $response->assertStatus(200);

        $json = json_decode($response->getContent());
        expect($json->data)->toHaveCount(10);

        foreach ($json->data as $log) {
            expect($log->server_id)->toBe(1);
        }
    });
});

describe('Server API', function () {
    beforeEach(function () {
        makeServer('prod-backup-01', 'prod-backup-01');
        makeServer('prod-backup-02', 'prod-backup-02');
        Sanctum::actingAs(User::factory()->create());
    });

    test('GET /api/servers returns all servers with stats', function () {
        for ($i = 0; $i < 50; $i++) {
            SyncLog::create([
                'server_id' => 1,
                'status' => 'success',
                'volume_copied_bytes' => 5_000_000_000,
                'started_at' => now()->subMinutes($i)->toDateTimeString(),
            ]);
        }

        for ($i = 0; $i < 10; $i++) {
            SyncLog::create([
                'server_id' => 1,
                'status' => 'failed',
                'volume_copied_bytes' => 0,
                'started_at' => now()->subMinutes($i)->toDateTimeString(),
            ]);
        }

        $response = $this->getJson('/api/servers');
        $response->assertStatus(200)
            ->assertJsonStructure([
                '*' => [
                    'id',
                    'name',
                    'hostname',
                    'status',
                    'sync_runs_count',
                    'successful_runs_count',
                    'failed_runs_count',
                    'copied_bytes',
                    'last_sync_at',
                ],
            ]);

        $server1 = collect(json_decode($response->getContent()))->firstWhere('id', 1);
        expect($server1->sync_runs_count)->toBe(60);
        expect($server1->failed_runs_count)->toBe(10);
        expect($server1->successful_runs_count)->toBe(50);
    });
});

describe('Alert Threshold API', function () {
    beforeEach(function () {
        $server = makeServer('prod-backup-01', 'prod-backup-01');
        $this->server = $server;
        Sanctum::actingAs($user = User::factory()->create());
        $this->user = $user;
    });

    test('POST /api/alert-thresholds creates alert', function () {
        $this->postJson('/api/alert-thresholds', [
            'server_id' => $this->server->id,
            'metric' => 'volume_bytes',
            'operator' => 'lt',
            'value' => 1_000_000_000,
        ])->assertStatus(201);

        $this->assertDatabaseHas('alert_thresholds', [
            'server_id' => $this->server->id,
            'metric' => 'volume_bytes',
        ]);
    });

    test('GET /api/alert-thresholds lists all thresholds', function () {
        AlertThreshold::create([
            'server_id' => $this->server->id,
            'metric' => 'volume_bytes',
            'operator' => 'lt',
            'value' => 1_000_000_000,
            'ai_recommended' => true,
            'is_active' => true,
        ]);

        $response = $this->getJson('/api/alert-thresholds');
        $response->assertStatus(200)
            ->assertJsonStructure([
                '*' => ['id', 'server_id', 'metric', 'operator', 'value'],
            ]);

        expect(json_decode($response->getContent()))->toHaveCount(1);
    });
});

describe('AI Recommendation API', function () {
    beforeEach(function () {
        $this->server = makeServer('prod-backup-01', 'prod-backup-01');
        Sanctum::actingAs(User::factory()->create());
    });

    test('GET /api/ai/recommendations lists recommendations', function () {
        for ($i = 0; $i < 10; $i++) {
            AiRecommendation::create([
                'server_id' => $this->server->id,
                'recommendation_type' => 'create_threshold',
                'title' => "Recommendation {$i}",
                'description' => "Test recommendation {$i}",
                'metadata' => [],
                'confidence_score' => 0.7,
                'status' => 'pending',
            ]);
        }

        $response = $this->getJson('/api/ai/recommendations');
        $response->assertStatus(200)
            ->assertJsonStructure([
                'data' => ['*' => ['id', 'recommendation_hash', 'server_id', 'recommendation_type', 'status']],
            ]);

        expect(json_decode($response->getContent())->data)->toHaveCount(10);
    });

    test('POST /api/ai/recommendations/{id}/apply applies recommendation', function () {
        $rec = AiRecommendation::create([
            'server_id' => $this->server->id,
            'recommendation_type' => 'create_threshold',
            'title' => 'Create threshold',
            'description' => 'Apply suggested threshold',
            'metadata' => [
                'metric' => 'volume_bytes',
                'operator' => 'lt',
                'value' => 1_000_000_000,
            ],
            'confidence_score' => 0.8,
            'status' => 'pending',
        ]);

        $this->postJson("/api/ai/recommendations/{$rec->id}/apply")
            ->assertStatus(200)
            ->assertJson(['status' => 'applied']);

        $this->assertDatabaseHas('alert_thresholds', [
            'metric' => 'volume_bytes',
            'ai_recommended' => true,
        ]);
    });

    test('POST /api/ai/recommendations/{id}/ignore ignores recommendation', function () {
        $rec = AiRecommendation::create([
            'server_id' => $this->server->id,
            'recommendation_type' => 'create_threshold',
            'title' => 'Ignore me',
            'description' => 'Should be ignored',
            'metadata' => [],
            'confidence_score' => 0.5,
            'status' => 'pending',
        ]);

        $this->postJson("/api/ai/recommendations/{$rec->id}/ignore")
            ->assertStatus(200)
            ->assertJson(['status' => 'ignored']);

        $this->assertDatabaseHas('ai_recommendations', [
            'id' => $rec->id,
            'status' => 'ignored',
        ]);
    });
});

describe('Data Integrity', function () {
    test('sync_logs preserve data across 100 writes', function () {
        makeServer('prod-backup-01', 'prod-backup-01');
        makeServer('prod-backup-02', 'prod-backup-02');

        for ($i = 0; $i < 100; $i++) {
            $response = $this->postJson('/api/sync-logs', [
                'server_id' => ($i % 2) + 1,
                'status' => $i % 20 === 0 ? 'failed' : 'success',
                'volume_copied_bytes' => random_int(1_000_000, 10_000_000_000),
                'duration_seconds' => random_int(60, 3600),
            ], [
                'X-Ingest-Token' => ingestToken(),
            ]);

            $response->assertStatus(201);
        }

        expect(SyncLog::count())->toBe(100);
        expect(SyncLog::where('status', 'failed')->count())->toBe(5);
    });

    test('AI recommendations do not mutate on repeated queries', function () {
        $server = makeServer('prod-backup-01', 'prod-backup-01');
        Sanctum::actingAs(User::factory()->create());

        AiRecommendation::create([
            'server_id' => $server->id,
            'recommendation_type' => 'create_threshold',
            'title' => 'Stable',
            'description' => 'Should not change',
            'metadata' => [],
            'confidence_score' => 0.7,
            'status' => 'pending',
        ]);

        $response1 = $this->getJson('/api/ai/recommendations');
        $response2 = $this->getJson('/api/ai/recommendations');

        expect($response1->json('data'))->toEqual($response2->json('data'));
    });
});
