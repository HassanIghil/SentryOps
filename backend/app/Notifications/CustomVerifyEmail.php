<?php

namespace App\Notifications;

use Illuminate\Bus\Queueable;
use Illuminate\Notifications\Messages\MailMessage;
use Illuminate\Notifications\Notification;

class CustomVerifyEmail extends Notification
{
    use Queueable;

    public string $code;

    public function __construct(string $code)
    {
        $this->code = $code;
    }

    public function via(object $notifiable): array
    {
        return ['mail'];
    }

    public function toMail(object $notifiable): MailMessage
    {
        return (new MailMessage)
            ->subject('Verify Your SentryOps Email Address')
            ->greeting('Hello!')
            ->line('Please use the code below to verify your email address.')
            ->line('**' . $this->code . '**')
            ->action('Open SentryOps', url('/email/verify'))
            ->line('This code will expire in 30 minutes.')
            ->line('If you did not create an account, no further action is required.');
    }
}
