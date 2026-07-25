<?php

namespace App\Models;

use Illuminate\Database\Eloquent\Model;

class AiPerformance extends Model
{
    protected $fillable = [
        'date',
        'total_recommendations',
        'applied_count',
        'ignored_count',
        'apply_rate',
        'avg_confidence',
        'avg_feedback_rating',
        'top_metrics',
    ];

    protected function casts(): array
    {
        return [
            'date' => 'date',
            'total_recommendations' => 'integer',
            'applied_count' => 'integer',
            'ignored_count' => 'integer',
            'apply_rate' => 'float',
            'avg_confidence' => 'float',
            'avg_feedback_rating' => 'float',
            'top_metrics' => 'json',
        ];
    }
}
