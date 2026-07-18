<?php

namespace App\Models;

use Illuminate\Database\Eloquent\Model;

class AnomalyWhitelist extends Model
{
    protected $fillable = [
        'server_id',
        'metric',
        'operator',
        'value',
        'reason',
        'created_by',
    ];

    protected function casts(): array
    {
        return [
            'value' => 'float',
        ];
    }

    public function server()
    {
        return $this->belongsTo(Server::class);
    }

    public function creator()
    {
        return $this->belongsTo(User::class, 'created_by');
    }
}
