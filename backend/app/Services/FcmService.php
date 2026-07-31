<?php

namespace App\Services;

use App\Models\DeviceToken;
use Illuminate\Support\Facades\Http;
use Illuminate\Support\Facades\Log;

/**
 * Firebase Cloud Messaging (HTTP v1) wrapper.
 *
 * Auth flow: signs a JWT with the Firebase service-account private key,
 * exchanges it for an OAuth2 access token, then POSTs to the FCM v1 API.
 *
 * Requires these .env values:
 *   FCM_ENABLED=true
 *   FCM_PROJECT_ID=<firebase-project-id>
 *   FCM_SERVICE_ACCOUNT_PATH=<absolute path to service account JSON>
 */
class FcmService
{
    private const TOKEN_URI = 'https://oauth2.googleapis.com/token';
    private const SEND_URI = 'https://fcm.googleapis.com/v1/projects/%s/messages:send';

    private ?array $account = null;

    public function enabled(): bool
    {
        return filter_var(env('FCM_ENABLED', false), FILTER_VALIDATE_BOOL);
    }

    public function isConfigured(): bool
    {
        return $this->enabled()
            && env('FCM_PROJECT_ID')
            && $this->serviceAccount() !== null;
    }

    /**
     * Send a push notification to all registered device tokens.
     *
     * @return int number of devices successfully notified
     */
    public function notifyAll(string $title, string $body, array $data = []): int
    {
        if (! $this->isConfigured()) {
            return 0;
        }

        $accessToken = $this->accessToken();
        if ($accessToken === null) {
            Log::warning('FCM: could not obtain access token, push skipped.');
            return 0;
        }

        $sent = 0;
        foreach (DeviceToken::query()->cursor() as $device) {
            try {
                $this->sendToToken($device->token, $accessToken, $title, $body, $data);
                $device->touch('last_used_at');
                $sent++;
            } catch (\Throwable $e) {
                Log::warning('FCM: push failed for device ' . $device->id . ': ' . $e->getMessage());
            }
        }

        return $sent;
    }

    private function sendToToken(string $token, string $accessToken, string $title, string $body, array $data): void
    {
        $response = Http::withToken($accessToken)
            ->acceptJson()
            ->post(sprintf(self::SEND_URI, env('FCM_PROJECT_ID')), [
                'message' => [
                    'token' => $token,
                    'notification' => [
                        'title' => $title,
                        'body' => $body,
                    ],
                    'android' => [
                        'priority' => 'HIGH',
                        'notification' => [
                            'channel_id' => 'sentryops_alerts',
                            'icon' => '@mipmap/ic_launcher',
                            'color' => '#D32F2F',
                            'sound' => 'sentryops_alert',
                            'visibility' => 'PUBLIC',
                            'vibrate_timings' => ['0s', '0.3s', '0.2s', '0.3s'],
                        ],
                    ],
                    'data' => $data === [] ? new \stdClass() : array_map('strval', $data),
                ],
            ]);

        if ($response->failed()) {
            throw new \RuntimeException(
                'FCM send failed (' . $response->status() . '): ' . $response->body()
            );
        }
    }

    private function accessToken(): ?string
    {
        $account = $this->serviceAccount();
        if ($account === null) {
            return null;
        }

        $jwt = $this->createAssertion($account);
        if ($jwt === null) {
            return null;
        }

        $response = Http::asForm()->post(self::TOKEN_URI, [
            'grant_type' => 'urn:ietf:params:oauth:grant-type:jwt-bearer',
            'assertion' => $jwt,
        ]);

        if ($response->failed()) {
            Log::warning('FCM: token exchange failed: ' . $response->body());
            return null;
        }

        return $response->json('access_token');
    }

    private function createAssertion(array $account): ?string
    {
        $now = time();
        $header = $this->base64Url(json_encode(['alg' => 'RS256', 'typ' => 'JWT']));
        $claims = $this->base64Url(json_encode([
            'iss' => $account['client_email'],
            'scope' => 'https://www.googleapis.com/auth/firebase.messaging',
            'aud' => self::TOKEN_URI,
            'iat' => $now,
            'exp' => $now + 3600,
        ]));

        $signingInput = $header . '.' . $claims;
        $signature = '';

        $key = openssl_pkey_get_private($account['private_key']);
        if ($key === false) {
            Log::warning('FCM: could not parse service account private key.');
            return null;
        }

        if (! openssl_sign($signingInput, $signature, $key, OPENSSL_ALGO_SHA256)) {
            Log::warning('FCM: could not sign assertion.');
            return null;
        }

        return $signingInput . '.' . $this->base64Url($signature);
    }

    private function serviceAccount(): ?array
    {
        if ($this->account !== null) {
            return $this->account;
        }

        $path = env('FCM_SERVICE_ACCOUNT_PATH');
        if (! $path || ! is_file($path)) {
            Log::warning('FCM: service account file not found at ' . ($path ?? 'null'));
            return null;
        }

        $contents = file_get_contents($path);
        $decoded = $contents === false ? null : json_decode($contents, true);

        if (! is_array($decoded) || empty($decoded['client_email']) || empty($decoded['private_key'])) {
            Log::warning('FCM: service account file is invalid.');
            return null;
        }

        $this->account = $decoded;

        return $this->account;
    }

    private function base64Url(string $value): string
    {
        return rtrim(strtr(base64_encode($value), '+/', '-_'), '=');
    }
}
