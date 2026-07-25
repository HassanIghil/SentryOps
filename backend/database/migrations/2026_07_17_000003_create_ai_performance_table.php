<?php

use Illuminate\Database\Migrations\Migration;
use Illuminate\Database\Schema\Blueprint;
use Illuminate\Support\Facades\Schema;

return new class extends Migration
{
    public function up(): void
    {
        Schema::create('ai_performance', function (Blueprint $table) {
            $table->id();
            $table->date('date');
            $table->integer('total_recommendations')->default(0);
            $table->integer('applied_count')->default(0);
            $table->integer('ignored_count')->default(0);
            $table->float('apply_rate')->default(0.0);
            $table->float('avg_confidence')->default(0.0);
            $table->float('avg_feedback_rating')->nullable();
            $table->json('top_metrics')->nullable();
            $table->timestamps();

            $table->unique('date');
        });
    }

    public function down(): void
    {
        Schema::dropIfExists('ai_performance');
    }
};
