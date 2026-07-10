<?php

namespace App\Models;

use Illuminate\Database\Eloquent\Model;

class Server extends Model
{
    protected $fillable = [
        'name',
        'hostname',
        'rclone_remote',
        'status',
        'disk_total_bytes',
        'disk_used_bytes',
    ];

    protected function casts(): array
    {
        return [
            'disk_total_bytes' => 'integer',
            'disk_used_bytes' => 'integer',
        ];
    }

    public function syncLogs()
    {
        return $this->hasMany(SyncLog::class);
    }

    public function alertThresholds()
    {
        return $this->hasMany(AlertThreshold::class);
    }
}
