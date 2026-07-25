<?php

namespace App\Models;

use Illuminate\Database\Eloquent\Model;

class AiRecommendationAction extends Model
{
    protected $fillable = [
        'recommendation_id',
        'action',
        'server_id',
        'metric',
        'operator',
        'value',
        'rating',
        'reason',
        'payload',
    ];

    protected function casts(): array
    {
        return [
            'value' => 'decimal:4',
            'rating' => 'integer',
            'payload' => 'array',
        ];
    }
}
