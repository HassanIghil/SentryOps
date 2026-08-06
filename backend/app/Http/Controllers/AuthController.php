<?php

namespace App\Http\Controllers;

use App\Models\PartialAuthToken;
use App\Models\User;
use App\Notifications\CustomResetPassword;
use App\Notifications\CustomVerifyEmail;
use Illuminate\Http\JsonResponse;
use Illuminate\Http\Request;
use Illuminate\Support\Facades\DB;
use Illuminate\Support\Facades\Hash;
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
            'email' => ['required', 'email'],
        ]);

        $email = $data['email'];
        $code = str_pad((string) random_int(0, 999999), 6, '0', STR_PAD_LEFT);

        $user = User::where('email', $email)->first();

        // Always respond the same way whether or not the account exists,
        // so we don't leak which emails are registered (user enumeration).
        if ($user) {
            DB::table('password_reset_tokens')->updateOrInsert(
                ['email' => $email],
                ['token' => $code, 'created_at' => now()]
            );

            $user->notify(new CustomResetPassword($code));
        }

        $response = ['message' => 'Password reset code sent to your email.'];

        if (app()->environment('local') && $user) {
            $response['reset_token'] = $code;
        }

        return response()->json($response);
    }

    public function resetPassword(Request $request): JsonResponse
    {
        $data = $request->validate([
            'email' => ['required', 'email', 'exists:users,email'],
            'token' => ['required', 'string', 'size:6'],
            'password' => ['required', 'string', 'min:8', 'confirmed'],
        ]);

        $record = DB::table('password_reset_tokens')
            ->where('email', $data['email'])
            ->where('token', $data['token'])
            ->first();

        if (! $record) {
            throw ValidationException::withMessages([
                'token' => ['Invalid reset code.'],
            ]);
        }

        $expires = config('auth.passwords.users.expire', 60);
        if (now()->diffInMinutes($record->created_at) > $expires) {
            DB::table('password_reset_tokens')->where('email', $data['email'])->delete();
            throw ValidationException::withMessages([
                'token' => ['Reset code has expired.'],
            ]);
        }

        $user = User::where('email', $data['email'])->first();
        $user->password = $data['password'];
        $user->save();

        DB::table('password_reset_tokens')->where('email', $data['email'])->delete();

        return response()->json(['message' => 'Password reset successfully.']);
    }

    public function changePassword(Request $request): JsonResponse
    {
        $data = $request->validate([
            'current_password' => ['required', 'string'],
            'password' => ['required', 'string', 'min:8', 'confirmed'],
        ]);

        $user = $request->user();

        if (! $user || ! Hash::check($data['current_password'], $user->password)) {
            throw ValidationException::withMessages([
                'current_password' => ['Current password is incorrect.'],
            ]);
        }

        $user->password = $data['password'];
        $user->save();

        return response()->json(['message' => 'Password changed successfully.']);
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

        $code = str_pad((string) random_int(0, 999999), 6, '0', STR_PAD_LEFT);
        $user->verification_code = $code;
        $user->verification_code_expires_at = now()->addMinutes(30);
        $user->save();

        $user->notify(new CustomVerifyEmail($code));

        return response()->json(['message' => 'Verification email sent.']);
    }

    public function verifyEmail(Request $request): JsonResponse
    {
        $data = $request->validate([
            'email' => ['required', 'email', 'exists:users,email'],
            'code' => ['required', 'string', 'size:6'],
        ]);

        $user = User::where('email', $data['email'])->first();

        if ($user->hasVerifiedEmail()) {
            return response()->json(['message' => 'Email already verified.']);
        }

        if (! $user->verification_code || ! $user->verification_code_expires_at) {
            throw ValidationException::withMessages([
                'code' => ['No verification code requested.'],
            ]);
        }

        if (now()->isAfter($user->verification_code_expires_at)) {
            throw ValidationException::withMessages([
                'code' => ['Verification code has expired. Request a new one.'],
            ]);
        }

        if ($user->verification_code !== $data['code']) {
            throw ValidationException::withMessages([
                'code' => ['Invalid verification code.'],
            ]);
        }

        $user->email_verified_at = now();
        $user->verification_code = null;
        $user->verification_code_expires_at = null;
        $user->save();

        return response()->json(['message' => 'Email verified successfully.']);
    }

    public function user(Request $request): JsonResponse
    {
        return response()->json([
            'user' => $this->userPayload($request->user()),
        ]);
    }

    public function updatePushAlerts(Request $request): JsonResponse
    {
        $data = $request->validate([
            'enabled' => ['required', 'boolean'],
        ]);

        $user = $request->user();
        $user->push_alerts_enabled = $data['enabled'];
        $user->save();

        return response()->json([
            'user' => $this->userPayload($user),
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
            'push_alerts_enabled' => (bool) $user->push_alerts_enabled,
        ];
    }
}
