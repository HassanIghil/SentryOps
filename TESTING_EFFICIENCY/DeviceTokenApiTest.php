<?php

use App\Models\DeviceToken;
use App\Models\Server;
use App\Models\User;
use Illuminate\Foundation\Testing\RefreshDatabase;
use Laravel\Sanctum\Sanctum;

uses(Tests\TestCase::class, RefreshDatabase::class);

test('POST /api/devices/register requires auth', function () {
    $this->postJson('/api/devices/register', [
        'token' => 'fcm-token-1',
        'platform' => 'android',
    ])->assertStatus(401);
});

describe('Device token registration API', function () {
    beforeEach(function () {
        $this->user = User::factory()->create();
        Sanctum::actingAs($this->user);
    });

    test('POST /api/devices/register creates a device token', function () {
        $this->postJson('/api/devices/register', [
            'token' => 'fcm-token-1',
            'platform' => 'android',
        ])->assertStatus(201)
            ->assertJson(['registered' => true]);

        $this->assertDatabaseHas('device_tokens', [
            'user_id' => $this->user->id,
            'token' => 'fcm-token-1',
            'platform' => 'android',
        ]);
    });

    test('POST /api/devices/register validates platform', function () {
        $this->postJson('/api/devices/register', [
            'token' => 'fcm-token-2',
            'platform' => 'windows',
        ])->assertStatus(422);
    });

    test('registering the same token twice updates ownership, no duplicate', function () {
        $other = User::factory()->create();

        $this->postJson('/api/devices/register', [
            'token' => 'shared-token',
            'platform' => 'android',
        ])->assertStatus(201);

        Sanctum::actingAs($other);
        $this->postJson('/api/devices/register', [
            'token' => 'shared-token',
            'platform' => 'ios',
        ])->assertStatus(201);

        expect(DeviceToken::where('token', 'shared-token')->count())->toBe(1);
        expect(DeviceToken::where('token', 'shared-token')->first()->user_id)->toBe($other->id);
    });

    test('POST /api/devices/unregister removes the token', function () {
        DeviceToken::create([
            'user_id' => $this->user->id,
            'token' => 'fcm-token-1',
            'platform' => 'android',
        ]);

        $this->postJson('/api/devices/unregister', [
            'token' => 'fcm-token-1',
        ])->assertStatus(200)
            ->assertJson(['unregistered' => true]);

        $this->assertDatabaseMissing('device_tokens', ['token' => 'fcm-token-1']);
    });

    test('unregister only deletes the caller-owned token', function () {
        $other = User::factory()->create();
        DeviceToken::create([
            'user_id' => $other->id,
            'token' => 'other-token',
            'platform' => 'android',
        ]);

        $this->postJson('/api/devices/unregister', [
            'token' => 'other-token',
        ])->assertStatus(200);

        $this->assertDatabaseHas('device_tokens', ['token' => 'other-token']);
    });
});

function setFcmEnv(string $key, string $value): void
{
    putenv("$key=$value");
    $_ENV[$key] = $value;
    $_SERVER[$key] = $value;
}

describe('Failed sync push trigger', function () {
    beforeEach(function () {
        Server::create([
            'name' => 'prod-backup-01',
            'hostname' => 'prod-backup-01',
            'rclone_remote' => 'gdrive:prod-backup-01',
            'status' => 'active',
        ]);
        setFcmEnv('FCM_ENABLED', 'false');
        setFcmEnv('FCM_PROJECT_ID', 'sentryops');
        setFcmEnv('FCM_SERVICE_ACCOUNT_PATH', __DIR__ . '/dummy-service-account.json');
    });

    afterEach(function () {
        setFcmEnv('FCM_ENABLED', 'false');
    });

    test('failed ingest with FCM disabled does not error', function () {
        $this->postJson('/api/sync-logs', [
            'server_id' => 1,
            'status' => 'failed',
            'volume_copied_bytes' => 500_000_000,
            'started_at' => now(),
            'ended_at' => now()->addMinutes(5),
        ], [
            'X-Ingest-Token' => env('INGEST_API_TOKEN', 'changeme-ingest-token'),
        ])->assertStatus(201);
    });

    test('failed ingest with 0 bytes copied does not trigger a push', function () {
        setFcmEnv('FCM_ENABLED', 'true');
        \Illuminate\Support\Facades\Http::fake();

        $this->postJson('/api/sync-logs', [
            'server_id' => 1,
            'status' => 'failed',
            'volume_copied_bytes' => 0,
            'started_at' => now(),
            'ended_at' => now()->addMinutes(5),
        ], [
            'X-Ingest-Token' => env('INGEST_API_TOKEN', 'changeme-ingest-token'),
        ])->assertStatus(201);

        \Illuminate\Support\Facades\Http::assertNothingSent();
    });

    test('failed ingest with data copied triggers an FCM push', function () {
        setFcmEnv('FCM_ENABLED', 'true');
        \Illuminate\Support\Facades\Http::fake([
            'oauth2.googleapis.com/*' => \Illuminate\Support\Facades\Http::response([
                'access_token' => 'fake-access-token',
                'expires_in' => 3600,
            ], 200),
            'fcm.googleapis.com/*' => \Illuminate\Support\Facades\Http::response([], 200),
        ]);

        App\Models\DeviceToken::create([
            'user_id' => User::factory()->create()->id,
            'token' => 'fcm-real-token-1',
            'platform' => 'android',
        ]);

        $this->postJson('/api/sync-logs', [
            'server_id' => 1,
            'status' => 'failed',
            'volume_copied_bytes' => 1_500_000_000,
            'duration_seconds' => 120,
            'error_message' => 'Rate Limit Exceeded',
            'started_at' => now(),
            'ended_at' => now()->addMinutes(5),
        ], [
            'X-Ingest-Token' => env('INGEST_API_TOKEN', 'changeme-ingest-token'),
        ])->assertStatus(201);

        \Illuminate\Support\Facades\Http::assertSent(function ($request) {
            return str_contains($request->url(), 'fcm.googleapis.com')
                && str_contains($request->body(), 'sentryops_alerts')
                && str_contains($request->body(), 'Backup Failed on prod-backup-01')
                && str_contains($request->body(), 'Rate Limit Exceeded');
        });
    });
});
