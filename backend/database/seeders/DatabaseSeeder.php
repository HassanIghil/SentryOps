<?php

namespace Database\Seeders;

use App\Models\User;
use Database\Seeders\AiRecommendationSeeder;
use Illuminate\Database\Seeder;

class DatabaseSeeder extends Seeder
{
    public function run(): void
    {
        User::create([
            'name' => 'Admin',
            'email' => 'admin@gmsoft.local',
            'password' => bcrypt('password'),
        ]);

        User::create([
            'name' => 'Hassan Ighil',
            'email' => 'hassanighil4@gmail.com',
            'password' => bcrypt('Hassan123'),
        ]);

        if (app()->environment(['local', 'testing'])) {
            $this->call(AiRecommendationSeeder::class);
        }
    }
}
