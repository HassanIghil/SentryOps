<?php

use Illuminate\Database\Migrations\Migration;
use Illuminate\Database\Schema\Blueprint;
use Illuminate\Support\Facades\Schema;

return new class extends Migration
{
    public function up(): void
    {
        Schema::create('ai_recommendation_actions', function (Blueprint $table) {
            $table->id();
            $table->string('recommendation_id', 100)->index();
            $table->string('action', 30);
            $table->foreignId('server_id')->nullable()->constrained()->nullOnDelete();
            $table->string('metric')->nullable();
            $table->string('operator', 10)->nullable();
            $table->decimal('value', 20, 4)->nullable();
            $table->unsignedTinyInteger('rating')->nullable();
            $table->text('reason')->nullable();
            $table->json('payload')->nullable();
            $table->timestamps();
        });
    }

    public function down(): void
    {
        Schema::dropIfExists('ai_recommendation_actions');
    }
};
