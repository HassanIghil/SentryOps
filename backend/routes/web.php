<?php

use Illuminate\Support\Facades\Route;

Route::inertia('/', 'welcome')->name('home');

Route::get('/reset-password', function () {
    return view('emails.reset-confirmation');
})->name('password.reset');

Route::get('/email/verify', function () {
    return view('emails.reset-confirmation');
})->name('verification.notice');

Route::middleware(['auth', 'verified'])->group(function () {
    Route::inertia('dashboard', 'dashboard')->name('dashboard');
});

require __DIR__.'/settings.php';
