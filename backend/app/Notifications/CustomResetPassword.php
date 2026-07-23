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
            ->greeting('Hello!')
            ->line('You are receiving this email because we received a password reset request for your account.')
            ->line('Your password reset code is:')
            ->line('**' . $this->token . '**')
            ->line('This code will expire in ' . $expires . ' minutes.')
            ->action('Open SentryOps', url('/reset-password'))
            ->line('If you did not request a password reset, no further action is required.');
    }
}
