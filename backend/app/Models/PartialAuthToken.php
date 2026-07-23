<?php

namespace App\Models;

use Illuminate\Database\Eloquent\Model;
use Illuminate\Support\Str;

class PartialAuthToken extends Model
{
    protected $fillable = ['user_id', 'token', 'expires_at'];

    protected $casts = [
        'expires_at' => 'datetime',
    ];

    public static function createForUser(int $userId, int $minutes = 5): self
    {
        return static::create([
            'user_id' => $userId,
            'token' => Str::random(64),
            'expires_at' => now()->addMinutes($minutes),
        ]);
    }

    public function isValid(): bool
    {
        return !$this->expires_at->isPast();
    }

    public function user()
    {
        return $this->belongsTo(User::class);
    }
}
