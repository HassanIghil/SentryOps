<?php

namespace App\Http\Controllers;

use App\Models\User;
use Illuminate\Http\Request;
use Illuminate\Support\Facades\Cache;
use Illuminate\Support\Facades\Hash;
use Illuminate\Support\Facades\Password;
use Illuminate\Support\Str;
use Illuminate\Validation\ValidationException;
use Laravel\Fortify\TwoFactorAuthenticationProvider;

class AuthController extends Controller
{
    public function login(Request $request)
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
            $challengeToken = Str::random(60);
            Cache::put(
                '2fa_challenge_'.$challengeToken,
                ['user_id' => $user->id],
                300,
            );

            return response()->json([
                'two_factor_required' => true,
                'challenge_token' => $challengeToken,
            ]);
        }

        $token = $user->createToken('mobile')->plainTextToken;

        return response()->json([
            'token' => $token,
            'user' => $user,
        ]);
    }

    public function twoFactorChallenge(Request $request)
    {
        $data = $request->validate([
            'challenge_token' => ['required', 'string'],
            'code' => ['required', 'string', 'size:6'],
        ]);

        $cache = Cache::pull('2fa_challenge_'.$data['challenge_token']);

        if (! $cache || ! isset($cache['user_id'])) {
            throw ValidationException::withMessages([
                'code' => ['Challenge expired or invalid. Please login again.'],
            ]);
        }

        $user = User::find($cache['user_id']);

        if (! $user || $user->two_factor_confirmed_at === null) {
            throw ValidationException::withMessages([
                'code' => ['2FA not configured for this account.'],
            ]);
        }

        $provider = app(TwoFactorAuthenticationProvider::class);

        if (! $provider->verify(decrypt($user->two_factor_secret), $data['code'])) {
            throw ValidationException::withMessages([
                'code' => ['Invalid verification code.'],
            ]);
        }

        $token = $user->createToken('mobile')->plainTextToken;

        return response()->json([
            'token' => $token,
            'user' => $user,
        ]);
    }

    public function sendPasswordResetLink(Request $request)
    {
        $data = $request->validate([
            'email' => ['required', 'email'],
        ]);

        $status = Password::sendResetLink($data);

        if ($status === Password::RESET_LINK_SENT) {
            return response()->json(['message' => 'Password reset link sent to your email.']);
        }

        if ($status === Password::INVALID_USER) {
            return response()->json(['message' => 'No account found with that email.'], 404);
        }

        return response()->json(['message' => 'Unable to send reset link.'], 500);
    }

    public function user(Request $request)
    {
        return response()->json($request->user());
    }

    public function resendVerificationEmail(Request $request)
    {
        $user = $request->user();

        if ($user->hasVerifiedEmail()) {
            return response()->json(['message' => 'Email already verified.']);
        }

        $user->sendEmailVerificationNotification();

        return response()->json(['message' => 'Verification email sent.']);
    }

    public function logout(Request $request)
    {
        $request->user()->currentAccessToken()->delete();

        return response()->noContent();
    }
}
