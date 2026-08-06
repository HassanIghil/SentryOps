// ignore: unused_import
import 'package:intl/intl.dart' as intl;
import 'app_localizations.dart';

// ignore_for_file: type=lint

/// The translations for English (`en`).
class AppLocalizationsEn extends AppLocalizations {
  AppLocalizationsEn([String locale = 'en']) : super(locale);

  @override
  String get tagline => 'AI-powered backup monitoring';

  @override
  String get enterEmailAddress => 'Enter your email address.';

  @override
  String get enterValidEmail => 'Enter a valid email address.';

  @override
  String get authErrorTryAgain => 'Authentication error. Try again.';

  @override
  String get invalidEmailOrPassword => 'Invalid email or password';

  @override
  String get emailAddress => 'Email Address';

  @override
  String get accessPassword => 'Access Password';

  @override
  String get showPassword => 'Show password';

  @override
  String get hidePassword => 'Hide password';

  @override
  String get forgotPasswordQ => 'Forgot Password?';

  @override
  String get signIn => 'Sign In';

  @override
  String get protectedByTwoFactor => 'Protected by two-factor authentication';

  @override
  String get forgotPassword => 'Forgot Password';

  @override
  String get forgotPasswordSubtitle => 'Enter your email address and we\'ll send you a reset code.';

  @override
  String get sendResetCode => 'Send Reset Code';

  @override
  String get checkYourEmail => 'Check Your Email';

  @override
  String otpSentMessage(String email) {
    return 'If an account exists for $email, a 6-digit reset code has been sent.\nEnter it below.';
  }

  @override
  String get failedToSendReset => 'Failed to send reset email.';

  @override
  String get enterResetCode => 'Enter the reset code from your email.';

  @override
  String get continueAction => 'Continue';

  @override
  String get resendCode => 'Resend Code';

  @override
  String resendCodeCountdown(String seconds) {
    return 'Resend Code (0:$seconds)';
  }

  @override
  String get changeEmail => 'Change Email';

  @override
  String get codeExpires30 => 'Code expires in 30 minutes';

  @override
  String get twoFactorAuth => 'Two-Factor Auth';

  @override
  String get enterAuthCode => 'Enter the 6-digit code from your authenticator app.';

  @override
  String get invalidCode => 'Invalid code.';

  @override
  String get enterRecoveryCode => 'Enter a recovery code.';

  @override
  String get invalidRecoveryCode => 'Invalid recovery code.';

  @override
  String get useRecoveryCode => 'Use a Recovery Code';

  @override
  String get recoveryCode => 'Recovery Code';

  @override
  String get recoveryCodeHint => 'XXXXX-XXXXX';

  @override
  String get verifyRecoveryCode => 'Verify Recovery Code';

  @override
  String get useAuthenticatorCode => 'Use Authenticator Code';

  @override
  String get enter6DigitCode => 'Enter the 6-digit code from your email.';

  @override
  String get emailVerifiedSuccess => 'Email verified successfully!';

  @override
  String verificationCodeSent(String email) {
    return 'A verification code was sent to $email.\nEnter it below.';
  }

  @override
  String get codeResent => 'Code resent!';

  @override
  String get verifyEmail => 'Verify Email';

  @override
  String get emailVerified => 'Email Verified';

  @override
  String get passwordMin8 => 'Password must be at least 8 characters.';

  @override
  String get newPasswordMin8 => 'New password must be at least 8 characters.';

  @override
  String get passwordsDoNotMatch => 'Passwords do not match.';

  @override
  String get passwordsMatch => 'Passwords match';

  @override
  String get setNewPassword => 'Set New Password';

  @override
  String createNewPasswordFor(String email) {
    return 'Create a new password for $email';
  }

  @override
  String get newPassword => 'New Password';

  @override
  String get confirmPassword => 'Confirm Password';

  @override
  String get resetPassword => 'Reset Password';

  @override
  String get minimum8Chars => 'Minimum 8 characters';

  @override
  String get strengthWeak => 'Weak';

  @override
  String get strengthFair => 'Fair';

  @override
  String get strengthGood => 'Good';

  @override
  String get strengthStrong => 'Strong';

  @override
  String get passwordResetTitle => 'Password Reset!';

  @override
  String get passwordUpdatedSuccess => 'Your password has been updated successfully.';

  @override
  String get backToSignIn => 'Back to Sign In';

  @override
  String get resetFailed => 'Reset failed.';

  @override
  String get enterCurrentPassword => 'Enter your current password.';

  @override
  String get changePassword => 'Change Password';

  @override
  String get changePasswordTitle => 'Password Updated!';

  @override
  String get changePasswordSubtitle => 'Update your account password';

  @override
  String get changePasswordHint => 'Use at least 8 characters for your new password.';

  @override
  String get currentPassword => 'Current Password';

  @override
  String get updatePassword => 'Update Password';

  @override
  String get done => 'Done';

  @override
  String get tapBackAgainToExit => 'Tap back again to exit';

  @override
  String get notifications => 'Notifications';

  @override
  String get settings => 'Settings';

  @override
  String get offlineServerUnreachable => 'Offline — server unreachable';

  @override
  String offlineShowingDataTime(String time) {
    return 'Offline — showing data from $time';
  }

  @override
  String get emailNotVerified => 'Email not verified';

  @override
  String get verify => 'Verify';

  @override
  String get overview => 'Overview';

  @override
  String get thresholds => 'Thresholds';

  @override
  String get aiInsights => 'AI Insights';

  @override
  String get addRule => 'Add Rule';

  @override
  String get refresh => 'Refresh';

  @override
  String get clearAll => 'Clear all';

  @override
  String get markAllRead => 'Mark all read';

  @override
  String get notificationsCleared => 'Notifications cleared';

  @override
  String get alertsLabel => 'Alerts';

  @override
  String get unread => 'Unread';

  @override
  String get read => 'Read';

  @override
  String get serverUnreachableLocal => 'Server unreachable — showing on-device history';

  @override
  String requestFailed(String code) {
    return 'Request failed ($code)';
  }

  @override
  String get noAlerts => 'No alerts';

  @override
  String get allSystemsOperational => 'All systems operational';

  @override
  String get noAlertsDevice => 'No alerts recorded on this device';

  @override
  String get failedToSync => 'Failed to sync dashboard';

  @override
  String get unknownError => 'Unknown error';

  @override
  String get retry => 'Retry';

  @override
  String get supervisedServers => 'Supervised Servers';

  @override
  String onlineCount(String count) {
    return '$count online';
  }

  @override
  String get backupVolumeHistory => 'Backup Volume History';

  @override
  String get syncRuns => 'Sync Runs';

  @override
  String get failed => 'Failed';

  @override
  String get copied => 'Copied';

  @override
  String hostColon(String hostname) {
    return 'Host: $hostname';
  }

  @override
  String lastSyncLine(String date, String runs, String failed) {
    return 'Last Sync: $date - $runs runs, $failed failed';
  }

  @override
  String riskScore(String score) {
    return 'Risk $score%';
  }

  @override
  String get never => 'never';

  @override
  String get noVolumeData => 'No volume data yet.';

  @override
  String get syncRunsRecord => 'Sync runs begin recording here.';

  @override
  String get backupThroughput => 'Backup throughput';

  @override
  String get tapAnyPoint => 'Tap any point for full details';

  @override
  String get vsStart => 'vs start';

  @override
  String failedRuns(int count) {
    return '$count failed run(s)';
  }

  @override
  String avgLabel(String value, String unit) {
    return 'Avg $value $unit';
  }

  @override
  String peakLabel(String value, String unit) {
    return 'Peak $value $unit';
  }

  @override
  String get failedDays => 'Failed days';

  @override
  String dayX(String day) {
    return 'Day $day';
  }

  @override
  String get deleteRuleQ => 'Delete Rule?';

  @override
  String get deleteRuleConfirm => 'Are you sure you want to permanently delete this alert threshold rule?';

  @override
  String get cancel => 'Cancel';

  @override
  String get confirm => 'Confirm';

  @override
  String get or => 'or';

  @override
  String get delete => 'Delete';

  @override
  String get deleteFailed => 'Failed to delete threshold rule';

  @override
  String get alertThresholds => 'Alert Thresholds';

  @override
  String get noRules => 'No Rules Configured';

  @override
  String get noRulesSubtitle => 'Tap the Add button below to define backup threshold parameters.';

  @override
  String get backupVolume => 'Backup Volume';

  @override
  String get syncDuration => 'Sync Duration';

  @override
  String get diskFree => 'Disk Free Space';

  @override
  String get opLessThan => 'less than';

  @override
  String get opGreaterThan => 'greater than';

  @override
  String get opLessOrEqual => 'less or equal';

  @override
  String get opGreaterOrEqual => 'greater or equal';

  @override
  String get opEqual => 'equal';

  @override
  String serverIdLabel(String id) {
    return 'Server ID: $id';
  }

  @override
  String get globalRule => 'Global Rule';

  @override
  String alertIfLine(String metric, String operator, String value, String unit) {
    return 'Alert if $metric is $operator $value $unit';
  }

  @override
  String get active => 'Active';

  @override
  String get paused => 'Paused';

  @override
  String get deleteRule => 'Delete rule';

  @override
  String get rulesLabel => 'Rules';

  @override
  String get aiRules => 'AI Rules';

  @override
  String get backupVolumeMetric => 'Backup Volume';

  @override
  String get syncDurationSeconds => 'Sync Duration (Seconds)';

  @override
  String get diskFreePercent => 'Disk Free Space (%)';

  @override
  String get failureRate => 'Failure Rate (%)';

  @override
  String get opLt => '<  Less Than';

  @override
  String get opGt => '>  Greater Than';

  @override
  String get opLte => '≤  Less Than or Equal';

  @override
  String get opGte => '≥  Greater Than or Equal';

  @override
  String get opEq => '=  Equal To';

  @override
  String get storedAsBytes => 'Stored as bytes on the server.';

  @override
  String equalsBytes(String value) {
    return '= $value bytes (raw)';
  }

  @override
  String get selectServerFirst => 'Please select a server first.';

  @override
  String errorColon(String error) {
    return 'Error: $error';
  }

  @override
  String get editAlertRule => 'Edit Alert Rule';

  @override
  String get createAlertRule => 'Create Alert Rule';

  @override
  String get alertConditions => 'Alert Conditions';

  @override
  String get conditionsSubtitle => 'Set the guardrails that keep backups and servers within healthy bounds.';

  @override
  String get targetServer => 'Target Server';

  @override
  String get serverRequired => 'Server is required';

  @override
  String get conditionMetric => 'Condition Metric';

  @override
  String get conditionOperator => 'Condition Operator';

  @override
  String get thresholdValue => 'Threshold Value';

  @override
  String get enterThresholdHint => 'Enter numerical threshold value';

  @override
  String get required => 'Required';

  @override
  String get mustBeNumber => 'Must be a valid number';

  @override
  String get zeroOrGreater => 'Must be zero or greater';

  @override
  String get activeRule => 'Active Rule';

  @override
  String get deactivatePauses => 'Deactivating will pause alert evaluations';

  @override
  String get updateAlertRule => 'Update Alert Rule';

  @override
  String get saveAlertRule => 'Save Alert Rule';

  @override
  String get noRecentObservation => 'No recent observation';

  @override
  String get justNow => 'Just now';

  @override
  String mAgo(int minutes) {
    return '${minutes}m ago';
  }

  @override
  String hAgo(int hours) {
    return '${hours}h ago';
  }

  @override
  String dAgo(int days) {
    return '${days}d ago';
  }

  @override
  String get aiServiceOffline => 'AI Service Offline';

  @override
  String get aiMonitoring => 'AI is monitoring your servers';

  @override
  String get aiAnalyzing => 'Recent telemetry is being analyzed for risk and drift.';

  @override
  String confidenceLabel(String value) {
    return 'Confidence $value%';
  }

  @override
  String get healthy => 'Healthy';

  @override
  String get atRisk => 'At Risk';

  @override
  String get critical => 'Critical';

  @override
  String get priorityServers => 'Priority Servers';

  @override
  String get allServersHealthy => 'All servers healthy, no action needed';

  @override
  String get recommendedThresholds => 'Recommended Thresholds';

  @override
  String get need14Days => 'Collect 14+ days of data for recommendations';

  @override
  String get detectedAnomalies => 'Detected Anomalies';

  @override
  String get noAnomalies => 'No anomalies detected';

  @override
  String get forecastPressure => 'Forecast & Pressure';

  @override
  String serverLabel(String id) {
    return 'Server $id';
  }

  @override
  String get high => 'HIGH';

  @override
  String get medium => 'MEDIUM';

  @override
  String get low => 'LOW';

  @override
  String anomaliesCount(int count) {
    return '$count anomalies';
  }

  @override
  String failedCount(int count) {
    return '$count failed';
  }

  @override
  String get signalLabel => 'Signal';

  @override
  String get reviewTelemetry => 'Review recent telemetry';

  @override
  String get applied => 'Applied';

  @override
  String get suppressed => 'Suppressed';

  @override
  String get applyAlert => 'Apply Alert';

  @override
  String get suppress => 'Suppress';

  @override
  String get details => 'Details';

  @override
  String get createRule => 'Create Rule';

  @override
  String get anomaly => 'Anomaly';

  @override
  String get statisticalAnomaly => 'Statistical anomaly detected';

  @override
  String rootCause(String cause) {
    return 'Root cause: $cause';
  }

  @override
  String get rootCauseTitle => 'Root cause';

  @override
  String get noRootCause => 'No root cause estimate available.';

  @override
  String get less => 'Less';

  @override
  String get forecastNeedsData => 'Forecast needs more telemetry';

  @override
  String get diskPressure => 'Disk pressure';

  @override
  String projectedUsage(String value) {
    return '$value% projected usage';
  }

  @override
  String get disk80Warning => 'Disk will reach 80% soon. Plan expansion.';

  @override
  String get planExpansion => 'Plan Expansion';

  @override
  String get suppressSignal => 'Suppress signal';

  @override
  String get reason => 'Reason';

  @override
  String get whyIgnored => 'Why should this be ignored?';

  @override
  String get noRecommendation => 'No recommendation is available to suppress.';

  @override
  String get recommendationSuppressed => 'Recommendation suppressed.';

  @override
  String get couldNotSuppress => 'Could not suppress.';

  @override
  String get noThresholdRecommendation => 'No threshold recommendation is available for this server.';

  @override
  String get alertRuleCreated => 'Alert rule created successfully.';

  @override
  String get couldNotCreateAlert => 'Could not create alert. It may already be applied.';

  @override
  String couldNotCreateAlertError(String error) {
    return 'Could not create alert: $error';
  }

  @override
  String get signalSuppressed => 'Signal suppressed successfully.';

  @override
  String suppressError(String error) {
    return 'Could not suppress signal: $error';
  }

  @override
  String get unknown => 'Unknown';

  @override
  String get serverDetails => 'Server Details';

  @override
  String get couldNotLoadLogs => 'Could not load sync logs';

  @override
  String get storage => 'STORAGE';

  @override
  String get aiRisk => 'AI RISK';

  @override
  String get syncStats => 'SYNC STATS';

  @override
  String get success => 'Success';

  @override
  String get failureRisk => 'Failure Risk';

  @override
  String get day14History => '14-Day Volume History';

  @override
  String get volumeCopied => 'Volume copied';

  @override
  String get today => 'Today';

  @override
  String daysAgo(int days) {
    return '-${days}d';
  }

  @override
  String get recentSyncOps => 'Recent Sync Operations';

  @override
  String get last20 => 'last 20';

  @override
  String get noSyncLogs => 'No sync logs available.';

  @override
  String get errorDetails => 'Error Details';

  @override
  String get close => 'Close';

  @override
  String transferred(String size) {
    return '$size transferred';
  }

  @override
  String durationLine(String seconds, String mbps) {
    return 'Duration: ${seconds}s - $mbps Mbps';
  }

  @override
  String get settingsTitle => 'Settings';

  @override
  String get preferences => 'PREFERENCES';

  @override
  String get pushAlerts => 'Push Alerts';

  @override
  String get pushAlertsSubtitle => 'Receive warnings for threshold breaches';

  @override
  String get language => 'Language';

  @override
  String get languageEnglish => 'English';

  @override
  String get languageFrench => 'French';

  @override
  String get systemLanguage => 'System default';

  @override
  String get account => 'ACCOUNT';

  @override
  String get copilot => 'COPILOT';

  @override
  String get aiCopilotSuite => 'AI Copilot Suite';

  @override
  String get copilotSubtitle => 'Predictive logs analysis & forecasts';

  @override
  String get signOut => 'Sign Out';

  @override
  String get signOutConfirm => 'Are you sure you want to end your SentryOps session?';

  @override
  String get verified => 'Verified';

  @override
  String get notVerified => 'Not verified';

  @override
  String get verifyEmailAddress => 'Verify Email Address';

  @override
  String get versionLabel => 'SentryOps Vigilance System v4.0';

  @override
  String get biometricSignIn => 'Sign in with fingerprint';

  @override
  String get biometricFaceId => 'Sign in with Face ID';

  @override
  String get biometricButtonLabel => 'Continue';

  @override
  String get biometricReason => 'Authenticate to sign in to SentryOps';

  @override
  String get usePasswordInstead => 'Use password instead';

  @override
  String get enableBiometricTitle => 'Sign in faster with biometrics?';

  @override
  String get enableBiometricSubtitle => 'Use your device\'s fingerprint instead of typing your password.';

  @override
  String get enableBiometricFaceSubtitle => 'Use Face ID instead of typing your password.';

  @override
  String get enable => 'Enable';

  @override
  String get notNow => 'Not Now';

  @override
  String get biometricCredentialsInvalid => 'Saved biometric credentials are no longer valid. Please sign in with your password.';

  @override
  String get fingerprintSignIn => 'Fingerprint Sign-In';

  @override
  String get fingerprintSignInSubtitle => 'Sign in with your fingerprint or Face ID';

  @override
  String get biometricUnavailable => 'No fingerprint or Face ID is set up on this device';

  @override
  String get enableBiometricConfirmTitle => 'Enable Fingerprint Sign-In';

  @override
  String get enableBiometricConfirmSubtitle => 'Enter your password to enable biometric sign-in';

  @override
  String get confirmPasswordEmpty => 'Please enter your password';

  @override
  String get wrongPassword => 'Incorrect password. Try again.';

  @override
  String get biometricEnabledSnack => 'Fingerprint sign-in enabled';

  @override
  String get biometricDisabledSnack => 'Fingerprint sign-in disabled';

  @override
  String get biometricAuthReason => 'Authenticate to enable biometric sign-in';
}
