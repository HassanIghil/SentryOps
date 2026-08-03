<?php

use App\Http\Controllers\NotificationController;
use Illuminate\Support\Facades\Route;

Route::inertia('/', 'welcome')->name('home');

Route::get('/reset-password', function () {
    return view('emails.reset-confirmation');
})->name('password.reset.landing');

Route::get('/email/verify', function () {
    return view('emails.reset-confirmation');
})->name('verification.notice');

Route::middleware(['auth', 'verified'])->group(function () {
    Route::inertia('dashboard', 'dashboard')->name('dashboard');

    Route::get('notifications', [NotificationController::class, 'index'])->name('notifications');
    Route::post('notifications/read-all', [NotificationController::class, 'markAllRead']);
    Route::post('notifications/clear', [NotificationController::class, 'clear']);
});

require __DIR__.'/settings.php';
