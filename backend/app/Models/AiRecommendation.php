<?php

namespace App\Models;

use Illuminate\Database\Eloquent\Model;

class AiRecommendation extends Model
{
    protected $fillable = [
        'server_id',
        'recommendation_type',
        'title',
        'description',
        'metadata',
        'confidence_score',
        'status',
        'applied_at',
        'ignored_at',
        'applied_by',
    ];

    protected function casts(): array
    {
        return [
            'metadata' => 'json',
            'confidence_score' => 'float',
            'applied_at' => 'datetime',
            'ignored_at' => 'datetime',
        ];
    }

    public function server()
    {
        return $this->belongsTo(Server::class);
    }

    public function appliedBy()
    {
        return $this->belongsTo(User::class, 'applied_by');
    }

    public function feedback()
    {
        return $this->hasMany(AiFeedback::class, 'recommendation_id');
    }
}
