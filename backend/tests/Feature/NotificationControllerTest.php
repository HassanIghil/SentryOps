<?php

namespace Tests\Feature;

use App\Models\AppNotification;
use App\Models\Server;
use App\Models\User;
use Illuminate\Foundation\Testing\RefreshDatabase;
use Laravel\Sanctum\Sanctum;
use Tests\TestCase;

class NotificationControllerTest extends TestCase
{
    use RefreshDatabase;

    private function actingUser(): User
    {
        $user = User::factory()->create();
        Sanctum::actingAs($user);
        return $user;
    }

    private function seedNotification(array $overrides = []): AppNotification
    {
        return AppNotification::create(array_merge([
            'server_id' => null,
            'run_id' => 42,
            'type' => 'threshold_breach',
            'title' => 'Backup Volume Alert on prod-backup-01',
            'body' => 'Run #42 reported 488.3 KB — breaches the "lt 38 MB" rule',
            'data' => ['metric' => 'volume_bytes', 'operator' => 'lt'],
            'is_read' => false,
        ], $overrides));
    }

    public function test_web_page_renders_notifications(): void
    {
        $user = $this->actingUser();
        $this->seedNotification();
        $this->seedNotification(['is_read' => true]);

        $this->actingAs($user)
            ->get('/notifications')
            ->assertOk()
            ->assertInertia(fn ($page) => $page
                ->component('notifications')
                ->has('notifications.data', 2)
                ->where('unread_count', 1));
    }

    public function test_web_page_requires_authentication(): void
    {
        $this->get('/notifications')->assertRedirect('/login');
    }

    public function test_index_requires_authentication(): void
    {
        $this->getJson('/api/notifications')->assertUnauthorized();
    }

    public function test_index_returns_newest_first_paginated(): void
    {
        $this->actingUser();
        $first = $this->seedNotification();
        $this->seedNotification([
            'type' => 'sync_fail',
            'title' => 'Backup Failed on prod-backup-01',
        ]);

        $response = $this->getJson('/api/notifications')->assertOk();

        $this->assertCount(2, $response->json('data'));
        $this->assertSame('Backup Failed on prod-backup-01', $response->json('data.0.title'));
        $this->assertSame('Backup Volume Alert on prod-backup-01', $response->json('data.1.title'));
        $this->assertSame('volume_bytes', $response->json('data.1.data.metric'));
        $this->assertNull($response->json('data.0.hostname'));
        $this->assertSame($first->id, $response->json('data.1.id'));
    }

    public function test_hostname_is_included_when_server_exists(): void
    {
        $this->actingUser();
        $server = Server::create([
            'name' => 'prod-backup-01',
            'hostname' => 'prod-backup-01',
            'rclone_remote' => 'gdrive:a',
            'status' => 'active',
        ]);
        $this->seedNotification(['server_id' => $server->id]);

        $this->getJson('/api/notifications')->assertOk()
            ->assertJsonPath('data.0.hostname', 'prod-backup-01');
    }

    public function test_unread_count(): void
    {
        $this->actingUser();
        $this->seedNotification();
        $this->seedNotification(['is_read' => true]);

        $this->getJson('/api/notifications/unread-count')->assertOk()
            ->assertJsonPath('unread_count', 1);
    }

    public function test_mark_all_read(): void
    {
        $this->actingUser();
        $this->seedNotification();
        $this->seedNotification();

        $this->postJson('/api/notifications/read-all')->assertOk();

        $this->assertDatabaseMissing('app_notifications', ['is_read' => false]);
        $this->assertDatabaseCount('app_notifications', 2);
    }

    public function test_clear_deletes_all(): void
    {
        $this->actingUser();
        $this->seedNotification();
        $this->seedNotification(['type' => 'sync_fail']);

        $this->deleteJson('/api/notifications/clear')->assertOk();

        $this->assertDatabaseCount('app_notifications', 0);
    }
}
