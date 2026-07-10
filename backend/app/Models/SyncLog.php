<?php

namespace App\Models;

use Illuminate\Database\Eloquent\Model;

class SyncLog extends Model
{
    protected $fillable = [
        'server_id',
        'status',
        'volume_copied_bytes',
        'duration_seconds',
        'bandwidth_bps',
        'files_transferred',
        'error_message',
        'started_at',
        'ended_at',
    ];

    protected function casts(): array
    {
        return [
            'volume_copied_bytes' => 'integer',
            'duration_seconds' => 'integer',
            'bandwidth_bps' => 'float',
            'files_transferred' => 'integer',
            'started_at' => 'datetime',
            'ended_at' => 'datetime',
        ];
    }

    public function server()
    {
        return $this->belongsTo(Server::class);
    }
}
