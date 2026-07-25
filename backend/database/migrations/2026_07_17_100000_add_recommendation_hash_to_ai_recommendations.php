<?php

use Illuminate\Database\Migrations\Migration;
use Illuminate\Database\Schema\Blueprint;
use Illuminate\Support\Facades\Schema;

return new class extends Migration
{
    public function up(): void
    {
        Schema::table('ai_recommendations', function (Blueprint $table) {
            $table->string('recommendation_hash', 64)->after('id')->nullable()->index();
            $table->unique('recommendation_hash');
        });
    }

    public function down(): void
    {
        Schema::table('ai_recommendations', function (Blueprint $table) {
            $table->dropIndex(['recommendation_hash']);
            $table->dropColumn('recommendation_hash');
        });
    }
};
