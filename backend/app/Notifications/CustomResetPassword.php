<?php

namespace App\Notifications;

use Illuminate\Bus\Queueable;
use Illuminate\Notifications\Messages\MailMessage;
use Illuminate\Notifications\Notification;

class CustomResetPassword extends Notification
{
    use Queueable;

    public string $token;

    public function __construct(string $token)
    {
        $this->token = $token;
    }

    public function via(object $notifiable): array
    {
        return ['mail'];
    }

    public function toMail(object $notifiable): MailMessage
    {
        $expires = config('auth.passwords.users.expire', 60);

        return (new MailMessage)
            ->subject('Reset Your SentryOps Password')
            ->view('emails.reset-password', [
                'token' => $this->token,
                'expires' => $expires,
                'user' => $notifiable,
            ]);
    }
}
