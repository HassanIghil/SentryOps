<?php

namespace App\Models;

use Illuminate\Database\Eloquent\Model;

class AlertThreshold extends Model
{
    protected $fillable = [
        'server_id',
        'metric',
        'operator',
        'value',
        'ai_recommended',
        'is_active',
    ];

    protected function casts(): array
    {
        return [
            'value' => 'decimal:2',
            'ai_recommended' => 'boolean',
            'is_active' => 'boolean',
        ];
    }

    public function server()
    {
        return $this->belongsTo(Server::class);
    }
}
