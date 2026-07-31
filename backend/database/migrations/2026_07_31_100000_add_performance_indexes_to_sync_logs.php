<?php

use Illuminate\Database\Migrations\Migration;
use Illuminate\Database\Schema\Blueprint;
use Illuminate\Support\Facades\Schema;

return new class extends Migration
{
    public function up(): void
    {
        Schema::table('sync_logs', function (Blueprint $table) {
            $table->index(['server_id', 'started_at'], 'sync_logs_server_started_idx');
            $table->index(['started_at'], 'sync_logs_started_at_idx');
            $table->index(['status'], 'sync_logs_status_idx');
        });
    }

    public function down(): void
    {
        Schema::table('sync_logs', function (Blueprint $table) {
            $table->dropIndex('sync_logs_server_started_idx');
            $table->dropIndex('sync_logs_started_at_idx');
            $table->dropIndex('sync_logs_status_idx');
        });
    }
};
