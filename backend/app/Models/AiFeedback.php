<?php

namespace App\Models;

use Illuminate\Database\Eloquent\Model;

class AiFeedback extends Model
{
    protected $fillable = [
        'recommendation_id',
        'user_id',
        'rating',
        'comment',
        'was_helpful',
    ];

    protected function casts(): array
    {
        return [
            'rating' => 'integer',
            'was_helpful' => 'boolean',
        ];
    }

    public function recommendation()
    {
        return $this->belongsTo(AiRecommendation::class, 'recommendation_id');
    }

    public function user()
    {
        return $this->belongsTo(User::class);
    }
}
