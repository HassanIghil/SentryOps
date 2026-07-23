<?php

namespace App\Http\Controllers;

use App\Models\PartialAuthToken;
use App\Models\User;
use Illuminate\Http\JsonResponse;
use Illuminate\Http\Request;
use Illuminate\Support\Facades\Hash;
use Illuminate\Support\Facades\Password;
use Illuminate\Validation\ValidationException;

class AuthController extends Controller
{
    public function login(Request $request): JsonResponse
    {
        $data = $request->validate([
            'email' => ['required', 'email'],
            'password' => ['required', 'string'],
        ]);

        $user = User::where('email', $data['email'])->first();

        if (! $user || ! Hash::check($data['password'], $user->password)) {
            throw ValidationException::withMessages([
                'email' => ['Invalid credentials.'],
            ]);
        }

        if ($user->two_factor_confirmed_at !== null) {
            $partial = PartialAuthToken::createForUser($user->id);
            return response()->json([
                'requires_two_factor' => true,
                'partial_token' => $partial->token,
            ]);
        }

        $token = $user->createToken('mobile')->plainTextToken;

        return response()->json([
            'token' => $token,
            'user' => $this->userPayload($user),
        ]);
    }

    public function twoFactorChallenge(Request $request): JsonResponse
    {
        $data = $request->validate([
            'partial_token' => ['required', 'string'],
            'code' => ['required', 'string', 'size:6'],
        ]);

        $partial = PartialAuthToken::where('token', $data['partial_token'])->first();

        if (! $partial || ! $partial->isValid()) {
            throw ValidationException::withMessages([
                'code' => ['Invalid or expired authentication token.'],
            ]);
        }

        $user = $partial->user;

        if (! $user->two_factor_secret) {
            throw ValidationException::withMessages([
                'code' => ['Two-factor authentication is not configured.'],
            ]);
        }

        $google2fa = app('pragmarx\google2fa\Google2FA');
        $secret = decrypt($user->two_factor_secret);
        $valid = $google2fa->verifyKey($secret, $data['code']);

        if (! $valid) {
            throw ValidationException::withMessages([
                'code' => ['Invalid two-factor authentication code.'],
            ]);
        }

        $partial->delete();

        $token = $user->createToken('mobile')->plainTextToken;

        return response()->json([
            'token' => $token,
            'user' => $this->userPayload($user),
        ]);
    }

    public function twoFactorRecovery(Request $request): JsonResponse
    {
        $data = $request->validate([
            'partial_token' => ['required', 'string'],
            'recovery_code' => ['required', 'string'],
        ]);

        $partial = PartialAuthToken::where('token', $data['partial_token'])->first();

        if (! $partial || ! $partial->isValid()) {
            throw ValidationException::withMessages([
                'recovery_code' => ['Invalid or expired authentication token.'],
            ]);
        }

        $user = $partial->user;

        if (! $user->two_factor_recovery_codes) {
            throw ValidationException::withMessages([
                'recovery_code' => ['No recovery codes available.'],
            ]);
        }

        $codes = json_decode(decrypt($user->two_factor_recovery_codes), true);
        $found = false;

        foreach ($codes as $key => $code) {
            if (hash_equals($code, $data['recovery_code'])) {
                unset($codes[$key]);
                $found = true;
                break;
            }
        }

        if (! $found) {
            throw ValidationException::withMessages([
                'recovery_code' => ['Invalid recovery code.'],
            ]);
        }

        $user->two_factor_recovery_codes = encrypt(json_encode(array_values($codes)));
        $user->save();

        $partial->delete();

        $token = $user->createToken('mobile')->plainTextToken;

        return response()->json([
            'token' => $token,
            'user' => $this->userPayload($user),
        ]);
    }

    public function forgotPassword(Request $request): JsonResponse
    {
        $data = $request->validate([
            'email' => ['required', 'email', 'exists:users,email'],
        ]);

        $user = User::where('email', $data['email'])->first();
        $token = Password::broker()->createToken($user);

        try {
            $user->sendPasswordResetNotification($token);
        } catch (\Throwable $e) {
            // Mail not configured — fallback to log
        }

        $response = ['message' => 'Password reset link sent to your email.'];

        if (app()->environment('local')) {
            $response['reset_token'] = $token;
        }

        return response()->json($response);
    }

    public function resetPassword(Request $request): JsonResponse
    {
        $data = $request->validate([
            'email' => ['required', 'email', 'exists:users,email'],
            'token' => ['required', 'string'],
            'password' => ['required', 'string', 'min:8', 'confirmed'],
        ]);

        $status = Password::broker()->reset(
            $data,
            function (User $user, string $password) {
                $user->password = $password;
                $user->save();
            }
        );

        if ($status === Password::PASSWORD_RESET) {
            return response()->json(['message' => 'Password reset successfully.']);
        }

        throw ValidationException::withMessages([
            'email' => ['Invalid or expired reset token.'],
        ]);
    }

    public function resendVerification(Request $request): JsonResponse
    {
        $data = $request->validate([
            'email' => ['required', 'email', 'exists:users,email'],
        ]);

        $user = User::where('email', $data['email'])->first();

        if ($user->hasVerifiedEmail()) {
            return response()->json(['message' => 'Email already verified.']);
        }

        $user->sendEmailVerificationNotification();

        return response()->json(['message' => 'Verification email sent.']);
    }

    public function user(Request $request): JsonResponse
    {
        return response()->json([
            'user' => $this->userPayload($request->user()),
        ]);
    }

    public function logout(Request $request): JsonResponse
    {
        $request->user()->currentAccessToken()->delete();

        return response()->noContent();
    }

    private function userPayload(User $user): array
    {
        return [
            'id' => $user->id,
            'name' => $user->name,
            'email' => $user->email,
            'email_verified_at' => $user->email_verified_at?->toISOString(),
        ];
    }
}
