<?php

namespace Tests\Feature;

use App\Models\Server;
use App\Models\User;
use Illuminate\Foundation\Testing\RefreshDatabase;
use Illuminate\Support\Facades\Cache;
use Illuminate\Support\Facades\Http;
use Laravel\Sanctum\Sanctum;
use Tests\TestCase;

class ServerRiskTest extends TestCase
{
    use RefreshDatabase;

    private function seedServers(): void
    {
        Server::create(['name' => 'prod-backup-01', 'hostname' => 'prod-backup-01', 'rclone_remote' => 'gdrive:a', 'status' => 'active']);
        Server::create(['name' => 'prod-backup-02', 'hostname' => 'prod-backup-02', 'rclone_remote' => 'gdrive:b', 'status' => 'active']);
        Server::create(['name' => 'prod-backup-03', 'hostname' => 'prod-backup-03', 'rclone_remote' => 'gdrive:c', 'status' => 'active']);
    }

    private function fakeAiRisk(array $scores): void
    {
        Cache::forget('ai.risk.by-server');
        Http::fake([
            '*/insights/summary' => Http::response([
                'server_insights' => collect($scores)
                    ->map(fn (float $score, int $serverId) => [
                        'server_id' => $serverId,
                        'hostname' => "srv-$serverId",
                        'risk_score' => $score,
                        'severity' => 'low',
                    ])
                    ->values()
                    ->all(),
            ]),
        ]);
    }

    public function test_servers_map_ai_risk_score_and_label()
    {
        Sanctum::actingAs(User::factory()->create());
        $this->seedServers();
        $this->fakeAiRisk([1 => 15.0, 2 => 72.0, 3 => 85.0]);

        $response = $this->getJson('/api/servers')->assertOk();
        $servers = collect($response->json());

        $this->assertEquals(15.0, $servers->firstWhere('id', 1)['risk_score']);
        $this->assertEquals('Low failure risk', $servers->firstWhere('id', 1)['risk_label']);
        $this->assertEquals('active', $servers->firstWhere('id', 1)['status']);

        $this->assertEquals('High failure risk', $servers->firstWhere('id', 2)['risk_label']);
        $this->assertEquals('warning', $servers->firstWhere('id', 2)['status']);

        $this->assertEquals('Critical failure risk', $servers->firstWhere('id', 3)['risk_label']);
        $this->assertEquals('critical', $servers->firstWhere('id', 3)['status']);
    }

    public function test_servers_without_ai_risk_have_null_score()
    {
        Sanctum::actingAs(User::factory()->create());
        $this->seedServers();
        Cache::forget('ai.risk.by-server');
        Http::fake(['*/insights/summary' => Http::response(['server_insights' => []])]);

        $servers = collect($this->getJson('/api/servers')->assertOk()->json());
        $this->assertNull($servers->firstWhere('id', 1)['risk_score']);
        $this->assertNull($servers->firstWhere('id', 1)['risk_label']);
    }

    public function test_servers_risk_falls_back_to_active_when_ai_unreachable()
    {
        Sanctum::actingAs(User::factory()->create());
        $this->seedServers();
        Cache::forget('ai.risk.by-server');
        Http::fake(['*/insights/summary' => Http::response([], 503)]);

        $servers = collect($this->getJson('/api/servers')->assertOk()->json());
        $this->assertNull($servers->firstWhere('id', 1)['risk_score']);
        $this->assertEquals('active', $servers->firstWhere('id', 1)['status']);
    }
}
