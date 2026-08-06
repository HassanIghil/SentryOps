<?php

use App\Http\Controllers\AiRecommendationController;
use App\Http\Controllers\AlertThresholdController;
use App\Http\Controllers\AuthController;
use App\Http\Controllers\DeviceTokenController;
use App\Http\Controllers\NotificationController;
use App\Http\Controllers\ServerController;
use App\Http\Controllers\SyncLogController;
use Illuminate\Support\Facades\Route;

// Mobile app auth
Route::post('/auth/login', [AuthController::class, 'login']);
Route::post('/auth/forgot-password', [AuthController::class, 'forgotPassword']);
Route::post('/auth/reset-password', [AuthController::class, 'resetPassword']);
Route::post('/auth/two-factor-challenge', [AuthController::class, 'twoFactorChallenge']);
Route::post('/auth/two-factor-recovery', [AuthController::class, 'twoFactorRecovery']);
Route::post('/auth/resend-verification', [AuthController::class, 'resendVerification']);
Route::post('/auth/verify-email', [AuthController::class, 'verifyEmail']);
Route::post('/sync-logs', [SyncLogController::class, 'store']);

// Protected API routes
Route::middleware('auth:sanctum')->group(function () {
    Route::get('/servers', [ServerController::class, 'index']);
    Route::get('/servers/{server}', [ServerController::class, 'show']);

    Route::get('/sync-logs', [SyncLogController::class, 'index']);
    Route::get('/sync-logs/stats', [SyncLogController::class, 'stats']);
    Route::get('/servers/{server}/sync-logs', [SyncLogController::class, 'byServer']);

    Route::apiResource('alert-thresholds', AlertThresholdController::class);

    Route::get('/notifications', [NotificationController::class, 'index']);
    Route::get('/notifications/unread-count', [NotificationController::class, 'unreadCount']);
    Route::post('/notifications/read-all', [NotificationController::class, 'markAllRead']);
    Route::delete('/notifications/clear', [NotificationController::class, 'clear']);

    Route::post('/devices/register', [DeviceTokenController::class, 'register']);
    Route::post('/devices/unregister', [DeviceTokenController::class, 'unregister']);

    Route::get('/auth/user', [AuthController::class, 'user']);
    Route::post('/auth/logout', [AuthController::class, 'logout']);
    Route::post('/auth/change-password', [AuthController::class, 'changePassword']);
    Route::post('/auth/settings/push-alerts', [AuthController::class, 'updatePushAlerts']);

    Route::prefix('ai')->group(function () {
        Route::get('recommendations', [AiRecommendationController::class, 'index']);
        Route::post('recommendations/{id}/apply', [AiRecommendationController::class, 'apply']);
        Route::post('recommendations/{id}/ignore', [AiRecommendationController::class, 'ignore']);
        Route::post('recommendations/{id}/feedback', [AiRecommendationController::class, 'feedback']);
        Route::get('performance', [AiRecommendationController::class, 'performance']);
        Route::post('whitelist', [AiRecommendationController::class, 'whitelist']);
        Route::delete('whitelist/{id}', [AiRecommendationController::class, 'removeWhitelist']);
    });
});
