<?php

use App\Http\Controllers\AlertThresholdController;
use App\Http\Controllers\AuthController;
use App\Http\Controllers\ServerController;
use App\Http\Controllers\SyncLogController;
use Illuminate\Support\Facades\Route;

// Mobile app auth
Route::post('/auth/login', [AuthController::class, 'login']);
Route::post('/sync-logs', [SyncLogController::class, 'store']);

// Protected API routes
Route::middleware('auth:sanctum')->group(function () {
    Route::get('/servers', [ServerController::class, 'index']);
    Route::get('/servers/{server}', [ServerController::class, 'show']);

    Route::get('/sync-logs', [SyncLogController::class, 'index']);
    Route::get('/sync-logs/stats', [SyncLogController::class, 'stats']);
    Route::get('/servers/{server}/sync-logs', [SyncLogController::class, 'byServer']);

    Route::apiResource('alert-thresholds', AlertThresholdController::class);

    Route::post('/auth/logout', [AuthController::class, 'logout']);
});
