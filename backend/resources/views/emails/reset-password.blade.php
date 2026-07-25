<!DOCTYPE html>
<html>
<head>
    <meta charset="utf-8">
    <meta name="viewport" content="width=device-width, initial-scale=1">
    <style>
        body {
            font-family: -apple-system, BlinkMacSystemFont, 'Segoe UI', Roboto, Helvetica, Arial, sans-serif;
            margin: 0;
            padding: 0;
            background-color: #f4f6f8;
            color: #1a1a2e;
        }
        .container {
            max-width: 480px;
            margin: 40px auto;
            padding: 20px;
        }
        .card {
            background: #ffffff;
            border-radius: 16px;
            padding: 40px 32px;
            box-shadow: 0 1px 3px rgba(0,0,0,0.08);
        }
        .logo {
            text-align: center;
            margin-bottom: 24px;
        }
        .logo h1 {
            font-size: 24px;
            font-weight: 800;
            color: #6366f1;
            margin: 0;
        }
        h2 {
            font-size: 18px;
            font-weight: 700;
            margin: 0 0 8px 0;
            text-align: center;
        }
        p {
            font-size: 14px;
            line-height: 1.6;
            color: #475569;
            text-align: center;
            margin: 0 0 24px 0;
        }
        .code {
            background: #f8fafc;
            border: 2px dashed #6366f1;
            border-radius: 12px;
            padding: 20px;
            text-align: center;
            font-size: 28px;
            font-weight: 800;
            letter-spacing: 6px;
            color: #6366f1;
            margin-bottom: 24px;
            font-family: 'SF Mono', 'Fira Code', monospace;
        }
        .steps {
            text-align: left;
            margin-bottom: 24px;
        }
        .steps ol {
            margin: 0;
            padding-left: 20px;
        }
        .steps li {
            font-size: 13px;
            line-height: 1.8;
            color: #475569;
        }
        .footer {
            text-align: center;
            font-size: 12px;
            color: #94a3b8;
            margin-top: 24px;
        }
        .note {
            background: #fef9c3;
            border-radius: 8px;
            padding: 12px;
            font-size: 12px;
            color: #854d0e;
            text-align: center;
        }
    </style>
</head>
<body>
    <div class="container">
        <div class="card">
            <div class="logo">
                <h1>SentryOps</h1>
            </div>

            <h2>Reset Your Password</h2>
            <p>Use the code below to reset your password in the SentryOps app.</p>

            <div class="code">{{ $token }}</div>

            <div class="steps">
                <ol>
                    <li>Open the <strong>SentryOps</strong> app on your device</li>
                    <li>Go to <strong>Forgot Password</strong> and enter your email</li>
                    <li>Paste the code above when prompted</li>
                    <li>Set your new password</li>
                </ol>
            </div>

            <div class="note">
                This code will expire in {{ $expires }} minutes. If you didn't request this, ignore this email.
            </div>

            <div class="footer">
                &copy; {{ date('Y') }} SentryOps. All rights reserved.
            </div>
        </div>
    </div>
</body>
</html>
