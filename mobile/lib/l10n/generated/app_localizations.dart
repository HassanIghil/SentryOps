import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:intl/intl.dart' as intl;

import 'app_localizations_en.dart';
import 'app_localizations_fr.dart';

// ignore_for_file: type=lint

/// Callers can lookup localized strings with an instance of AppLocalizations
/// returned by `AppLocalizations.of(context)`.
///
/// Applications need to include `AppLocalizations.delegate()` in their app's
/// `localizationDelegates` list, and the locales they support in the app's
/// `supportedLocales` list. For example:
///
/// ```dart
/// import 'generated/app_localizations.dart';
///
/// return MaterialApp(
///   localizationsDelegates: AppLocalizations.localizationsDelegates,
///   supportedLocales: AppLocalizations.supportedLocales,
///   home: MyApplicationHome(),
/// );
/// ```
///
/// ## Update pubspec.yaml
///
/// Please make sure to update your pubspec.yaml to include the following
/// packages:
///
/// ```yaml
/// dependencies:
///   # Internationalization support.
///   flutter_localizations:
///     sdk: flutter
///   intl: any # Use the pinned version from flutter_localizations
///
///   # Rest of dependencies
/// ```
///
/// ## iOS Applications
///
/// iOS applications define key application metadata, including supported
/// locales, in an Info.plist file that is built into the application bundle.
/// To configure the locales supported by your app, you’ll need to edit this
/// file.
///
/// First, open your project’s ios/Runner.xcworkspace Xcode workspace file.
/// Then, in the Project Navigator, open the Info.plist file under the Runner
/// project’s Runner folder.
///
/// Next, select the Information Property List item, select Add Item from the
/// Editor menu, then select Localizations from the pop-up menu.
///
/// Select and expand the newly-created Localizations item then, for each
/// locale your application supports, add a new item and select the locale
/// you wish to add from the pop-up menu in the Value field. This list should
/// be consistent with the languages listed in the AppLocalizations.supportedLocales
/// property.
abstract class AppLocalizations {
  AppLocalizations(String locale) : localeName = intl.Intl.canonicalizedLocale(locale.toString());

  final String localeName;

  static AppLocalizations of(BuildContext context) {
    return Localizations.of<AppLocalizations>(context, AppLocalizations)!;
  }

  static const LocalizationsDelegate<AppLocalizations> delegate = _AppLocalizationsDelegate();

  /// A list of this localizations delegate along with the default localizations
  /// delegates.
  ///
  /// Returns a list of localizations delegates containing this delegate along with
  /// GlobalMaterialLocalizations.delegate, GlobalCupertinoLocalizations.delegate,
  /// and GlobalWidgetsLocalizations.delegate.
  ///
  /// Additional delegates can be added by appending to this list in
  /// MaterialApp. This list does not have to be used at all if a custom list
  /// of delegates is preferred or required.
  static const List<LocalizationsDelegate<dynamic>> localizationsDelegates = <LocalizationsDelegate<dynamic>>[
    delegate,
    GlobalMaterialLocalizations.delegate,
    GlobalCupertinoLocalizations.delegate,
    GlobalWidgetsLocalizations.delegate,
  ];

  /// A list of this localizations delegate's supported locales.
  static const List<Locale> supportedLocales = <Locale>[
    Locale('en'),
    Locale('fr')
  ];

  /// No description provided for @tagline.
  ///
  /// In en, this message translates to:
  /// **'AI-powered backup monitoring'**
  String get tagline;

  /// No description provided for @enterEmailAddress.
  ///
  /// In en, this message translates to:
  /// **'Enter your email address.'**
  String get enterEmailAddress;

  /// No description provided for @enterValidEmail.
  ///
  /// In en, this message translates to:
  /// **'Enter a valid email address.'**
  String get enterValidEmail;

  /// No description provided for @authErrorTryAgain.
  ///
  /// In en, this message translates to:
  /// **'Authentication error. Try again.'**
  String get authErrorTryAgain;

  /// No description provided for @invalidEmailOrPassword.
  ///
  /// In en, this message translates to:
  /// **'Invalid email or password'**
  String get invalidEmailOrPassword;

  /// No description provided for @emailAddress.
  ///
  /// In en, this message translates to:
  /// **'Email Address'**
  String get emailAddress;

  /// No description provided for @accessPassword.
  ///
  /// In en, this message translates to:
  /// **'Access Password'**
  String get accessPassword;

  /// No description provided for @showPassword.
  ///
  /// In en, this message translates to:
  /// **'Show password'**
  String get showPassword;

  /// No description provided for @hidePassword.
  ///
  /// In en, this message translates to:
  /// **'Hide password'**
  String get hidePassword;

  /// No description provided for @forgotPasswordQ.
  ///
  /// In en, this message translates to:
  /// **'Forgot Password?'**
  String get forgotPasswordQ;

  /// No description provided for @signIn.
  ///
  /// In en, this message translates to:
  /// **'Sign In'**
  String get signIn;

  /// No description provided for @protectedByTwoFactor.
  ///
  /// In en, this message translates to:
  /// **'Protected by two-factor authentication'**
  String get protectedByTwoFactor;

  /// No description provided for @forgotPassword.
  ///
  /// In en, this message translates to:
  /// **'Forgot Password'**
  String get forgotPassword;

  /// No description provided for @forgotPasswordSubtitle.
  ///
  /// In en, this message translates to:
  /// **'Enter your email address and we\'ll send you a reset code.'**
  String get forgotPasswordSubtitle;

  /// No description provided for @sendResetCode.
  ///
  /// In en, this message translates to:
  /// **'Send Reset Code'**
  String get sendResetCode;

  /// No description provided for @checkYourEmail.
  ///
  /// In en, this message translates to:
  /// **'Check Your Email'**
  String get checkYourEmail;

  /// No description provided for @otpSentMessage.
  ///
  /// In en, this message translates to:
  /// **'If an account exists for {email}, a 6-digit reset code has been sent.\nEnter it below.'**
  String otpSentMessage(String email);

  /// No description provided for @failedToSendReset.
  ///
  /// In en, this message translates to:
  /// **'Failed to send reset email.'**
  String get failedToSendReset;

  /// No description provided for @enterResetCode.
  ///
  /// In en, this message translates to:
  /// **'Enter the reset code from your email.'**
  String get enterResetCode;

  /// No description provided for @continueAction.
  ///
  /// In en, this message translates to:
  /// **'Continue'**
  String get continueAction;

  /// No description provided for @resendCode.
  ///
  /// In en, this message translates to:
  /// **'Resend Code'**
  String get resendCode;

  /// No description provided for @resendCodeCountdown.
  ///
  /// In en, this message translates to:
  /// **'Resend Code (0:{seconds})'**
  String resendCodeCountdown(String seconds);

  /// No description provided for @changeEmail.
  ///
  /// In en, this message translates to:
  /// **'Change Email'**
  String get changeEmail;

  /// No description provided for @codeExpires30.
  ///
  /// In en, this message translates to:
  /// **'Code expires in 30 minutes'**
  String get codeExpires30;

  /// No description provided for @twoFactorAuth.
  ///
  /// In en, this message translates to:
  /// **'Two-Factor Auth'**
  String get twoFactorAuth;

  /// No description provided for @enterAuthCode.
  ///
  /// In en, this message translates to:
  /// **'Enter the 6-digit code from your authenticator app.'**
  String get enterAuthCode;

  /// No description provided for @invalidCode.
  ///
  /// In en, this message translates to:
  /// **'Invalid code.'**
  String get invalidCode;

  /// No description provided for @enterRecoveryCode.
  ///
  /// In en, this message translates to:
  /// **'Enter a recovery code.'**
  String get enterRecoveryCode;

  /// No description provided for @invalidRecoveryCode.
  ///
  /// In en, this message translates to:
  /// **'Invalid recovery code.'**
  String get invalidRecoveryCode;

  /// No description provided for @useRecoveryCode.
  ///
  /// In en, this message translates to:
  /// **'Use a Recovery Code'**
  String get useRecoveryCode;

  /// No description provided for @recoveryCode.
  ///
  /// In en, this message translates to:
  /// **'Recovery Code'**
  String get recoveryCode;

  /// No description provided for @recoveryCodeHint.
  ///
  /// In en, this message translates to:
  /// **'XXXXX-XXXXX'**
  String get recoveryCodeHint;

  /// No description provided for @verifyRecoveryCode.
  ///
  /// In en, this message translates to:
  /// **'Verify Recovery Code'**
  String get verifyRecoveryCode;

  /// No description provided for @useAuthenticatorCode.
  ///
  /// In en, this message translates to:
  /// **'Use Authenticator Code'**
  String get useAuthenticatorCode;

  /// No description provided for @enter6DigitCode.
  ///
  /// In en, this message translates to:
  /// **'Enter the 6-digit code from your email.'**
  String get enter6DigitCode;

  /// No description provided for @emailVerifiedSuccess.
  ///
  /// In en, this message translates to:
  /// **'Email verified successfully!'**
  String get emailVerifiedSuccess;

  /// No description provided for @verificationCodeSent.
  ///
  /// In en, this message translates to:
  /// **'A verification code was sent to {email}.\nEnter it below.'**
  String verificationCodeSent(String email);

  /// No description provided for @codeResent.
  ///
  /// In en, this message translates to:
  /// **'Code resent!'**
  String get codeResent;

  /// No description provided for @verifyEmail.
  ///
  /// In en, this message translates to:
  /// **'Verify Email'**
  String get verifyEmail;

  /// No description provided for @emailVerified.
  ///
  /// In en, this message translates to:
  /// **'Email Verified'**
  String get emailVerified;

  /// No description provided for @passwordMin8.
  ///
  /// In en, this message translates to:
  /// **'Password must be at least 8 characters.'**
  String get passwordMin8;

  /// No description provided for @newPasswordMin8.
  ///
  /// In en, this message translates to:
  /// **'New password must be at least 8 characters.'**
  String get newPasswordMin8;

  /// No description provided for @passwordsDoNotMatch.
  ///
  /// In en, this message translates to:
  /// **'Passwords do not match.'**
  String get passwordsDoNotMatch;

  /// No description provided for @passwordsMatch.
  ///
  /// In en, this message translates to:
  /// **'Passwords match'**
  String get passwordsMatch;

  /// No description provided for @setNewPassword.
  ///
  /// In en, this message translates to:
  /// **'Set New Password'**
  String get setNewPassword;

  /// No description provided for @createNewPasswordFor.
  ///
  /// In en, this message translates to:
  /// **'Create a new password for {email}'**
  String createNewPasswordFor(String email);

  /// No description provided for @newPassword.
  ///
  /// In en, this message translates to:
  /// **'New Password'**
  String get newPassword;

  /// No description provided for @confirmPassword.
  ///
  /// In en, this message translates to:
  /// **'Confirm Password'**
  String get confirmPassword;

  /// No description provided for @resetPassword.
  ///
  /// In en, this message translates to:
  /// **'Reset Password'**
  String get resetPassword;

  /// No description provided for @minimum8Chars.
  ///
  /// In en, this message translates to:
  /// **'Minimum 8 characters'**
  String get minimum8Chars;

  /// No description provided for @strengthWeak.
  ///
  /// In en, this message translates to:
  /// **'Weak'**
  String get strengthWeak;

  /// No description provided for @strengthFair.
  ///
  /// In en, this message translates to:
  /// **'Fair'**
  String get strengthFair;

  /// No description provided for @strengthGood.
  ///
  /// In en, this message translates to:
  /// **'Good'**
  String get strengthGood;

  /// No description provided for @strengthStrong.
  ///
  /// In en, this message translates to:
  /// **'Strong'**
  String get strengthStrong;

  /// No description provided for @passwordResetTitle.
  ///
  /// In en, this message translates to:
  /// **'Password Reset!'**
  String get passwordResetTitle;

  /// No description provided for @passwordUpdatedSuccess.
  ///
  /// In en, this message translates to:
  /// **'Your password has been updated successfully.'**
  String get passwordUpdatedSuccess;

  /// No description provided for @backToSignIn.
  ///
  /// In en, this message translates to:
  /// **'Back to Sign In'**
  String get backToSignIn;

  /// No description provided for @resetFailed.
  ///
  /// In en, this message translates to:
  /// **'Reset failed.'**
  String get resetFailed;

  /// No description provided for @enterCurrentPassword.
  ///
  /// In en, this message translates to:
  /// **'Enter your current password.'**
  String get enterCurrentPassword;

  /// No description provided for @changePassword.
  ///
  /// In en, this message translates to:
  /// **'Change Password'**
  String get changePassword;

  /// No description provided for @changePasswordTitle.
  ///
  /// In en, this message translates to:
  /// **'Password Updated!'**
  String get changePasswordTitle;

  /// No description provided for @changePasswordSubtitle.
  ///
  /// In en, this message translates to:
  /// **'Update your account password'**
  String get changePasswordSubtitle;

  /// No description provided for @changePasswordHint.
  ///
  /// In en, this message translates to:
  /// **'Use at least 8 characters for your new password.'**
  String get changePasswordHint;

  /// No description provided for @currentPassword.
  ///
  /// In en, this message translates to:
  /// **'Current Password'**
  String get currentPassword;

  /// No description provided for @updatePassword.
  ///
  /// In en, this message translates to:
  /// **'Update Password'**
  String get updatePassword;

  /// No description provided for @done.
  ///
  /// In en, this message translates to:
  /// **'Done'**
  String get done;

  /// No description provided for @tapBackAgainToExit.
  ///
  /// In en, this message translates to:
  /// **'Tap back again to exit'**
  String get tapBackAgainToExit;

  /// No description provided for @notifications.
  ///
  /// In en, this message translates to:
  /// **'Notifications'**
  String get notifications;

  /// No description provided for @settings.
  ///
  /// In en, this message translates to:
  /// **'Settings'**
  String get settings;

  /// No description provided for @offlineServerUnreachable.
  ///
  /// In en, this message translates to:
  /// **'Offline — server unreachable'**
  String get offlineServerUnreachable;

  /// No description provided for @offlineShowingDataTime.
  ///
  /// In en, this message translates to:
  /// **'Offline — showing data from {time}'**
  String offlineShowingDataTime(String time);

  /// No description provided for @emailNotVerified.
  ///
  /// In en, this message translates to:
  /// **'Email not verified'**
  String get emailNotVerified;

  /// No description provided for @verify.
  ///
  /// In en, this message translates to:
  /// **'Verify'**
  String get verify;

  /// No description provided for @overview.
  ///
  /// In en, this message translates to:
  /// **'Overview'**
  String get overview;

  /// No description provided for @thresholds.
  ///
  /// In en, this message translates to:
  /// **'Thresholds'**
  String get thresholds;

  /// No description provided for @aiInsights.
  ///
  /// In en, this message translates to:
  /// **'AI Insights'**
  String get aiInsights;

  /// No description provided for @addRule.
  ///
  /// In en, this message translates to:
  /// **'Add Rule'**
  String get addRule;

  /// No description provided for @refresh.
  ///
  /// In en, this message translates to:
  /// **'Refresh'**
  String get refresh;

  /// No description provided for @clearAll.
  ///
  /// In en, this message translates to:
  /// **'Clear all'**
  String get clearAll;

  /// No description provided for @markAllRead.
  ///
  /// In en, this message translates to:
  /// **'Mark all read'**
  String get markAllRead;

  /// No description provided for @notificationsCleared.
  ///
  /// In en, this message translates to:
  /// **'Notifications cleared'**
  String get notificationsCleared;

  /// No description provided for @alertsLabel.
  ///
  /// In en, this message translates to:
  /// **'Alerts'**
  String get alertsLabel;

  /// No description provided for @unread.
  ///
  /// In en, this message translates to:
  /// **'Unread'**
  String get unread;

  /// No description provided for @read.
  ///
  /// In en, this message translates to:
  /// **'Read'**
  String get read;

  /// No description provided for @serverUnreachableLocal.
  ///
  /// In en, this message translates to:
  /// **'Server unreachable — showing on-device history'**
  String get serverUnreachableLocal;

  /// No description provided for @requestFailed.
  ///
  /// In en, this message translates to:
  /// **'Request failed ({code})'**
  String requestFailed(String code);

  /// No description provided for @noAlerts.
  ///
  /// In en, this message translates to:
  /// **'No alerts'**
  String get noAlerts;

  /// No description provided for @allSystemsOperational.
  ///
  /// In en, this message translates to:
  /// **'All systems operational'**
  String get allSystemsOperational;

  /// No description provided for @noAlertsDevice.
  ///
  /// In en, this message translates to:
  /// **'No alerts recorded on this device'**
  String get noAlertsDevice;

  /// No description provided for @failedToSync.
  ///
  /// In en, this message translates to:
  /// **'Failed to sync dashboard'**
  String get failedToSync;

  /// No description provided for @unknownError.
  ///
  /// In en, this message translates to:
  /// **'Unknown error'**
  String get unknownError;

  /// No description provided for @retry.
  ///
  /// In en, this message translates to:
  /// **'Retry'**
  String get retry;

  /// No description provided for @supervisedServers.
  ///
  /// In en, this message translates to:
  /// **'Supervised Servers'**
  String get supervisedServers;

  /// No description provided for @onlineCount.
  ///
  /// In en, this message translates to:
  /// **'{count} online'**
  String onlineCount(String count);

  /// No description provided for @backupVolumeHistory.
  ///
  /// In en, this message translates to:
  /// **'Backup Volume History'**
  String get backupVolumeHistory;

  /// No description provided for @syncRuns.
  ///
  /// In en, this message translates to:
  /// **'Sync Runs'**
  String get syncRuns;

  /// No description provided for @failed.
  ///
  /// In en, this message translates to:
  /// **'Failed'**
  String get failed;

  /// No description provided for @copied.
  ///
  /// In en, this message translates to:
  /// **'Copied'**
  String get copied;

  /// No description provided for @hostColon.
  ///
  /// In en, this message translates to:
  /// **'Host: {hostname}'**
  String hostColon(String hostname);

  /// No description provided for @lastSyncLine.
  ///
  /// In en, this message translates to:
  /// **'Last Sync: {date} - {runs} runs, {failed} failed'**
  String lastSyncLine(String date, String runs, String failed);

  /// No description provided for @riskScore.
  ///
  /// In en, this message translates to:
  /// **'Risk {score}%'**
  String riskScore(String score);

  /// No description provided for @never.
  ///
  /// In en, this message translates to:
  /// **'never'**
  String get never;

  /// No description provided for @noVolumeData.
  ///
  /// In en, this message translates to:
  /// **'No volume data yet.'**
  String get noVolumeData;

  /// No description provided for @syncRunsRecord.
  ///
  /// In en, this message translates to:
  /// **'Sync runs begin recording here.'**
  String get syncRunsRecord;

  /// No description provided for @backupThroughput.
  ///
  /// In en, this message translates to:
  /// **'Backup throughput'**
  String get backupThroughput;

  /// No description provided for @tapAnyPoint.
  ///
  /// In en, this message translates to:
  /// **'Tap any point for full details'**
  String get tapAnyPoint;

  /// No description provided for @vsStart.
  ///
  /// In en, this message translates to:
  /// **'vs start'**
  String get vsStart;

  /// No description provided for @failedRuns.
  ///
  /// In en, this message translates to:
  /// **'{count} failed run(s)'**
  String failedRuns(int count);

  /// No description provided for @avgLabel.
  ///
  /// In en, this message translates to:
  /// **'Avg {value} {unit}'**
  String avgLabel(String value, String unit);

  /// No description provided for @peakLabel.
  ///
  /// In en, this message translates to:
  /// **'Peak {value} {unit}'**
  String peakLabel(String value, String unit);

  /// No description provided for @failedDays.
  ///
  /// In en, this message translates to:
  /// **'Failed days'**
  String get failedDays;

  /// No description provided for @dayX.
  ///
  /// In en, this message translates to:
  /// **'Day {day}'**
  String dayX(String day);

  /// No description provided for @deleteRuleQ.
  ///
  /// In en, this message translates to:
  /// **'Delete Rule?'**
  String get deleteRuleQ;

  /// No description provided for @deleteRuleConfirm.
  ///
  /// In en, this message translates to:
  /// **'Are you sure you want to permanently delete this alert threshold rule?'**
  String get deleteRuleConfirm;

  /// No description provided for @cancel.
  ///
  /// In en, this message translates to:
  /// **'Cancel'**
  String get cancel;

  /// No description provided for @confirm.
  ///
  /// In en, this message translates to:
  /// **'Confirm'**
  String get confirm;

  /// No description provided for @or.
  ///
  /// In en, this message translates to:
  /// **'or'**
  String get or;

  /// No description provided for @delete.
  ///
  /// In en, this message translates to:
  /// **'Delete'**
  String get delete;

  /// No description provided for @deleteFailed.
  ///
  /// In en, this message translates to:
  /// **'Failed to delete threshold rule'**
  String get deleteFailed;

  /// No description provided for @alertThresholds.
  ///
  /// In en, this message translates to:
  /// **'Alert Thresholds'**
  String get alertThresholds;

  /// No description provided for @noRules.
  ///
  /// In en, this message translates to:
  /// **'No Rules Configured'**
  String get noRules;

  /// No description provided for @noRulesSubtitle.
  ///
  /// In en, this message translates to:
  /// **'Tap the Add button below to define backup threshold parameters.'**
  String get noRulesSubtitle;

  /// No description provided for @backupVolume.
  ///
  /// In en, this message translates to:
  /// **'Backup Volume'**
  String get backupVolume;

  /// No description provided for @syncDuration.
  ///
  /// In en, this message translates to:
  /// **'Sync Duration'**
  String get syncDuration;

  /// No description provided for @diskFree.
  ///
  /// In en, this message translates to:
  /// **'Disk Free Space'**
  String get diskFree;

  /// No description provided for @opLessThan.
  ///
  /// In en, this message translates to:
  /// **'less than'**
  String get opLessThan;

  /// No description provided for @opGreaterThan.
  ///
  /// In en, this message translates to:
  /// **'greater than'**
  String get opGreaterThan;

  /// No description provided for @opLessOrEqual.
  ///
  /// In en, this message translates to:
  /// **'less or equal'**
  String get opLessOrEqual;

  /// No description provided for @opGreaterOrEqual.
  ///
  /// In en, this message translates to:
  /// **'greater or equal'**
  String get opGreaterOrEqual;

  /// No description provided for @opEqual.
  ///
  /// In en, this message translates to:
  /// **'equal'**
  String get opEqual;

  /// No description provided for @serverIdLabel.
  ///
  /// In en, this message translates to:
  /// **'Server ID: {id}'**
  String serverIdLabel(String id);

  /// No description provided for @globalRule.
  ///
  /// In en, this message translates to:
  /// **'Global Rule'**
  String get globalRule;

  /// No description provided for @alertIfLine.
  ///
  /// In en, this message translates to:
  /// **'Alert if {metric} is {operator} {value} {unit}'**
  String alertIfLine(String metric, String operator, String value, String unit);

  /// No description provided for @active.
  ///
  /// In en, this message translates to:
  /// **'Active'**
  String get active;

  /// No description provided for @paused.
  ///
  /// In en, this message translates to:
  /// **'Paused'**
  String get paused;

  /// No description provided for @deleteRule.
  ///
  /// In en, this message translates to:
  /// **'Delete rule'**
  String get deleteRule;

  /// No description provided for @rulesLabel.
  ///
  /// In en, this message translates to:
  /// **'Rules'**
  String get rulesLabel;

  /// No description provided for @aiRules.
  ///
  /// In en, this message translates to:
  /// **'AI Rules'**
  String get aiRules;

  /// No description provided for @backupVolumeMetric.
  ///
  /// In en, this message translates to:
  /// **'Backup Volume'**
  String get backupVolumeMetric;

  /// No description provided for @syncDurationSeconds.
  ///
  /// In en, this message translates to:
  /// **'Sync Duration (Seconds)'**
  String get syncDurationSeconds;

  /// No description provided for @diskFreePercent.
  ///
  /// In en, this message translates to:
  /// **'Disk Free Space (%)'**
  String get diskFreePercent;

  /// No description provided for @failureRate.
  ///
  /// In en, this message translates to:
  /// **'Failure Rate (%)'**
  String get failureRate;

  /// No description provided for @opLt.
  ///
  /// In en, this message translates to:
  /// **'<  Less Than'**
  String get opLt;

  /// No description provided for @opGt.
  ///
  /// In en, this message translates to:
  /// **'>  Greater Than'**
  String get opGt;

  /// No description provided for @opLte.
  ///
  /// In en, this message translates to:
  /// **'≤  Less Than or Equal'**
  String get opLte;

  /// No description provided for @opGte.
  ///
  /// In en, this message translates to:
  /// **'≥  Greater Than or Equal'**
  String get opGte;

  /// No description provided for @opEq.
  ///
  /// In en, this message translates to:
  /// **'=  Equal To'**
  String get opEq;

  /// No description provided for @storedAsBytes.
  ///
  /// In en, this message translates to:
  /// **'Stored as bytes on the server.'**
  String get storedAsBytes;

  /// No description provided for @equalsBytes.
  ///
  /// In en, this message translates to:
  /// **'= {value} bytes (raw)'**
  String equalsBytes(String value);

  /// No description provided for @selectServerFirst.
  ///
  /// In en, this message translates to:
  /// **'Please select a server first.'**
  String get selectServerFirst;

  /// No description provided for @errorColon.
  ///
  /// In en, this message translates to:
  /// **'Error: {error}'**
  String errorColon(String error);

  /// No description provided for @editAlertRule.
  ///
  /// In en, this message translates to:
  /// **'Edit Alert Rule'**
  String get editAlertRule;

  /// No description provided for @createAlertRule.
  ///
  /// In en, this message translates to:
  /// **'Create Alert Rule'**
  String get createAlertRule;

  /// No description provided for @alertConditions.
  ///
  /// In en, this message translates to:
  /// **'Alert Conditions'**
  String get alertConditions;

  /// No description provided for @conditionsSubtitle.
  ///
  /// In en, this message translates to:
  /// **'Set the guardrails that keep backups and servers within healthy bounds.'**
  String get conditionsSubtitle;

  /// No description provided for @targetServer.
  ///
  /// In en, this message translates to:
  /// **'Target Server'**
  String get targetServer;

  /// No description provided for @serverRequired.
  ///
  /// In en, this message translates to:
  /// **'Server is required'**
  String get serverRequired;

  /// No description provided for @conditionMetric.
  ///
  /// In en, this message translates to:
  /// **'Condition Metric'**
  String get conditionMetric;

  /// No description provided for @conditionOperator.
  ///
  /// In en, this message translates to:
  /// **'Condition Operator'**
  String get conditionOperator;

  /// No description provided for @thresholdValue.
  ///
  /// In en, this message translates to:
  /// **'Threshold Value'**
  String get thresholdValue;

  /// No description provided for @enterThresholdHint.
  ///
  /// In en, this message translates to:
  /// **'Enter numerical threshold value'**
  String get enterThresholdHint;

  /// No description provided for @required.
  ///
  /// In en, this message translates to:
  /// **'Required'**
  String get required;

  /// No description provided for @mustBeNumber.
  ///
  /// In en, this message translates to:
  /// **'Must be a valid number'**
  String get mustBeNumber;

  /// No description provided for @zeroOrGreater.
  ///
  /// In en, this message translates to:
  /// **'Must be zero or greater'**
  String get zeroOrGreater;

  /// No description provided for @activeRule.
  ///
  /// In en, this message translates to:
  /// **'Active Rule'**
  String get activeRule;

  /// No description provided for @deactivatePauses.
  ///
  /// In en, this message translates to:
  /// **'Deactivating will pause alert evaluations'**
  String get deactivatePauses;

  /// No description provided for @updateAlertRule.
  ///
  /// In en, this message translates to:
  /// **'Update Alert Rule'**
  String get updateAlertRule;

  /// No description provided for @saveAlertRule.
  ///
  /// In en, this message translates to:
  /// **'Save Alert Rule'**
  String get saveAlertRule;

  /// No description provided for @noRecentObservation.
  ///
  /// In en, this message translates to:
  /// **'No recent observation'**
  String get noRecentObservation;

  /// No description provided for @justNow.
  ///
  /// In en, this message translates to:
  /// **'Just now'**
  String get justNow;

  /// No description provided for @mAgo.
  ///
  /// In en, this message translates to:
  /// **'{minutes}m ago'**
  String mAgo(int minutes);

  /// No description provided for @hAgo.
  ///
  /// In en, this message translates to:
  /// **'{hours}h ago'**
  String hAgo(int hours);

  /// No description provided for @dAgo.
  ///
  /// In en, this message translates to:
  /// **'{days}d ago'**
  String dAgo(int days);

  /// No description provided for @aiServiceOffline.
  ///
  /// In en, this message translates to:
  /// **'AI Service Offline'**
  String get aiServiceOffline;

  /// No description provided for @aiMonitoring.
  ///
  /// In en, this message translates to:
  /// **'AI is monitoring your servers'**
  String get aiMonitoring;

  /// No description provided for @aiAnalyzing.
  ///
  /// In en, this message translates to:
  /// **'Recent telemetry is being analyzed for risk and drift.'**
  String get aiAnalyzing;

  /// No description provided for @confidenceLabel.
  ///
  /// In en, this message translates to:
  /// **'Confidence {value}%'**
  String confidenceLabel(String value);

  /// No description provided for @healthy.
  ///
  /// In en, this message translates to:
  /// **'Healthy'**
  String get healthy;

  /// No description provided for @atRisk.
  ///
  /// In en, this message translates to:
  /// **'At Risk'**
  String get atRisk;

  /// No description provided for @critical.
  ///
  /// In en, this message translates to:
  /// **'Critical'**
  String get critical;

  /// No description provided for @priorityServers.
  ///
  /// In en, this message translates to:
  /// **'Priority Servers'**
  String get priorityServers;

  /// No description provided for @allServersHealthy.
  ///
  /// In en, this message translates to:
  /// **'All servers healthy, no action needed'**
  String get allServersHealthy;

  /// No description provided for @recommendedThresholds.
  ///
  /// In en, this message translates to:
  /// **'Recommended Thresholds'**
  String get recommendedThresholds;

  /// No description provided for @need14Days.
  ///
  /// In en, this message translates to:
  /// **'Collect 14+ days of data for recommendations'**
  String get need14Days;

  /// No description provided for @detectedAnomalies.
  ///
  /// In en, this message translates to:
  /// **'Detected Anomalies'**
  String get detectedAnomalies;

  /// No description provided for @noAnomalies.
  ///
  /// In en, this message translates to:
  /// **'No anomalies detected'**
  String get noAnomalies;

  /// No description provided for @forecastPressure.
  ///
  /// In en, this message translates to:
  /// **'Forecast & Pressure'**
  String get forecastPressure;

  /// No description provided for @serverLabel.
  ///
  /// In en, this message translates to:
  /// **'Server {id}'**
  String serverLabel(String id);

  /// No description provided for @high.
  ///
  /// In en, this message translates to:
  /// **'HIGH'**
  String get high;

  /// No description provided for @medium.
  ///
  /// In en, this message translates to:
  /// **'MEDIUM'**
  String get medium;

  /// No description provided for @low.
  ///
  /// In en, this message translates to:
  /// **'LOW'**
  String get low;

  /// No description provided for @anomaliesCount.
  ///
  /// In en, this message translates to:
  /// **'{count} anomalies'**
  String anomaliesCount(int count);

  /// No description provided for @failedCount.
  ///
  /// In en, this message translates to:
  /// **'{count} failed'**
  String failedCount(int count);

  /// No description provided for @signalLabel.
  ///
  /// In en, this message translates to:
  /// **'Signal'**
  String get signalLabel;

  /// No description provided for @reviewTelemetry.
  ///
  /// In en, this message translates to:
  /// **'Review recent telemetry'**
  String get reviewTelemetry;

  /// No description provided for @applied.
  ///
  /// In en, this message translates to:
  /// **'Applied'**
  String get applied;

  /// No description provided for @suppressed.
  ///
  /// In en, this message translates to:
  /// **'Suppressed'**
  String get suppressed;

  /// No description provided for @applyAlert.
  ///
  /// In en, this message translates to:
  /// **'Apply Alert'**
  String get applyAlert;

  /// No description provided for @suppress.
  ///
  /// In en, this message translates to:
  /// **'Suppress'**
  String get suppress;

  /// No description provided for @details.
  ///
  /// In en, this message translates to:
  /// **'Details'**
  String get details;

  /// No description provided for @createRule.
  ///
  /// In en, this message translates to:
  /// **'Create Rule'**
  String get createRule;

  /// No description provided for @anomaly.
  ///
  /// In en, this message translates to:
  /// **'Anomaly'**
  String get anomaly;

  /// No description provided for @statisticalAnomaly.
  ///
  /// In en, this message translates to:
  /// **'Statistical anomaly detected'**
  String get statisticalAnomaly;

  /// No description provided for @rootCause.
  ///
  /// In en, this message translates to:
  /// **'Root cause: {cause}'**
  String rootCause(String cause);

  /// No description provided for @rootCauseTitle.
  ///
  /// In en, this message translates to:
  /// **'Root cause'**
  String get rootCauseTitle;

  /// No description provided for @noRootCause.
  ///
  /// In en, this message translates to:
  /// **'No root cause estimate available.'**
  String get noRootCause;

  /// No description provided for @less.
  ///
  /// In en, this message translates to:
  /// **'Less'**
  String get less;

  /// No description provided for @forecastNeedsData.
  ///
  /// In en, this message translates to:
  /// **'Forecast needs more telemetry'**
  String get forecastNeedsData;

  /// No description provided for @diskPressure.
  ///
  /// In en, this message translates to:
  /// **'Disk pressure'**
  String get diskPressure;

  /// No description provided for @projectedUsage.
  ///
  /// In en, this message translates to:
  /// **'{value}% projected usage'**
  String projectedUsage(String value);

  /// No description provided for @disk80Warning.
  ///
  /// In en, this message translates to:
  /// **'Disk will reach 80% soon. Plan expansion.'**
  String get disk80Warning;

  /// No description provided for @planExpansion.
  ///
  /// In en, this message translates to:
  /// **'Plan Expansion'**
  String get planExpansion;

  /// No description provided for @suppressSignal.
  ///
  /// In en, this message translates to:
  /// **'Suppress signal'**
  String get suppressSignal;

  /// No description provided for @reason.
  ///
  /// In en, this message translates to:
  /// **'Reason'**
  String get reason;

  /// No description provided for @whyIgnored.
  ///
  /// In en, this message translates to:
  /// **'Why should this be ignored?'**
  String get whyIgnored;

  /// No description provided for @noRecommendation.
  ///
  /// In en, this message translates to:
  /// **'No recommendation is available to suppress.'**
  String get noRecommendation;

  /// No description provided for @recommendationSuppressed.
  ///
  /// In en, this message translates to:
  /// **'Recommendation suppressed.'**
  String get recommendationSuppressed;

  /// No description provided for @couldNotSuppress.
  ///
  /// In en, this message translates to:
  /// **'Could not suppress.'**
  String get couldNotSuppress;

  /// No description provided for @noThresholdRecommendation.
  ///
  /// In en, this message translates to:
  /// **'No threshold recommendation is available for this server.'**
  String get noThresholdRecommendation;

  /// No description provided for @alertRuleCreated.
  ///
  /// In en, this message translates to:
  /// **'Alert rule created successfully.'**
  String get alertRuleCreated;

  /// No description provided for @couldNotCreateAlert.
  ///
  /// In en, this message translates to:
  /// **'Could not create alert. It may already be applied.'**
  String get couldNotCreateAlert;

  /// No description provided for @couldNotCreateAlertError.
  ///
  /// In en, this message translates to:
  /// **'Could not create alert: {error}'**
  String couldNotCreateAlertError(String error);

  /// No description provided for @signalSuppressed.
  ///
  /// In en, this message translates to:
  /// **'Signal suppressed successfully.'**
  String get signalSuppressed;

  /// No description provided for @suppressError.
  ///
  /// In en, this message translates to:
  /// **'Could not suppress signal: {error}'**
  String suppressError(String error);

  /// No description provided for @unknown.
  ///
  /// In en, this message translates to:
  /// **'Unknown'**
  String get unknown;

  /// No description provided for @serverDetails.
  ///
  /// In en, this message translates to:
  /// **'Server Details'**
  String get serverDetails;

  /// No description provided for @couldNotLoadLogs.
  ///
  /// In en, this message translates to:
  /// **'Could not load sync logs'**
  String get couldNotLoadLogs;

  /// No description provided for @storage.
  ///
  /// In en, this message translates to:
  /// **'STORAGE'**
  String get storage;

  /// No description provided for @aiRisk.
  ///
  /// In en, this message translates to:
  /// **'AI RISK'**
  String get aiRisk;

  /// No description provided for @syncStats.
  ///
  /// In en, this message translates to:
  /// **'SYNC STATS'**
  String get syncStats;

  /// No description provided for @success.
  ///
  /// In en, this message translates to:
  /// **'Success'**
  String get success;

  /// No description provided for @failureRisk.
  ///
  /// In en, this message translates to:
  /// **'Failure Risk'**
  String get failureRisk;

  /// No description provided for @day14History.
  ///
  /// In en, this message translates to:
  /// **'14-Day Volume History'**
  String get day14History;

  /// No description provided for @volumeCopied.
  ///
  /// In en, this message translates to:
  /// **'Volume copied'**
  String get volumeCopied;

  /// No description provided for @today.
  ///
  /// In en, this message translates to:
  /// **'Today'**
  String get today;

  /// No description provided for @daysAgo.
  ///
  /// In en, this message translates to:
  /// **'-{days}d'**
  String daysAgo(int days);

  /// No description provided for @recentSyncOps.
  ///
  /// In en, this message translates to:
  /// **'Recent Sync Operations'**
  String get recentSyncOps;

  /// No description provided for @last20.
  ///
  /// In en, this message translates to:
  /// **'last 20'**
  String get last20;

  /// No description provided for @noSyncLogs.
  ///
  /// In en, this message translates to:
  /// **'No sync logs available.'**
  String get noSyncLogs;

  /// No description provided for @errorDetails.
  ///
  /// In en, this message translates to:
  /// **'Error Details'**
  String get errorDetails;

  /// No description provided for @close.
  ///
  /// In en, this message translates to:
  /// **'Close'**
  String get close;

  /// No description provided for @transferred.
  ///
  /// In en, this message translates to:
  /// **'{size} transferred'**
  String transferred(String size);

  /// No description provided for @durationLine.
  ///
  /// In en, this message translates to:
  /// **'Duration: {seconds}s - {mbps} Mbps'**
  String durationLine(String seconds, String mbps);

  /// No description provided for @settingsTitle.
  ///
  /// In en, this message translates to:
  /// **'Settings'**
  String get settingsTitle;

  /// No description provided for @preferences.
  ///
  /// In en, this message translates to:
  /// **'PREFERENCES'**
  String get preferences;

  /// No description provided for @pushAlerts.
  ///
  /// In en, this message translates to:
  /// **'Push Alerts'**
  String get pushAlerts;

  /// No description provided for @pushAlertsSubtitle.
  ///
  /// In en, this message translates to:
  /// **'Receive warnings for threshold breaches'**
  String get pushAlertsSubtitle;

  /// No description provided for @language.
  ///
  /// In en, this message translates to:
  /// **'Language'**
  String get language;

  /// No description provided for @languageEnglish.
  ///
  /// In en, this message translates to:
  /// **'English'**
  String get languageEnglish;

  /// No description provided for @languageFrench.
  ///
  /// In en, this message translates to:
  /// **'French'**
  String get languageFrench;

  /// No description provided for @systemLanguage.
  ///
  /// In en, this message translates to:
  /// **'System default'**
  String get systemLanguage;

  /// No description provided for @account.
  ///
  /// In en, this message translates to:
  /// **'ACCOUNT'**
  String get account;

  /// No description provided for @copilot.
  ///
  /// In en, this message translates to:
  /// **'COPILOT'**
  String get copilot;

  /// No description provided for @aiCopilotSuite.
  ///
  /// In en, this message translates to:
  /// **'AI Copilot Suite'**
  String get aiCopilotSuite;

  /// No description provided for @copilotSubtitle.
  ///
  /// In en, this message translates to:
  /// **'Predictive logs analysis & forecasts'**
  String get copilotSubtitle;

  /// No description provided for @signOut.
  ///
  /// In en, this message translates to:
  /// **'Sign Out'**
  String get signOut;

  /// No description provided for @signOutConfirm.
  ///
  /// In en, this message translates to:
  /// **'Are you sure you want to end your SentryOps session?'**
  String get signOutConfirm;

  /// No description provided for @verified.
  ///
  /// In en, this message translates to:
  /// **'Verified'**
  String get verified;

  /// No description provided for @notVerified.
  ///
  /// In en, this message translates to:
  /// **'Not verified'**
  String get notVerified;

  /// No description provided for @verifyEmailAddress.
  ///
  /// In en, this message translates to:
  /// **'Verify Email Address'**
  String get verifyEmailAddress;

  /// No description provided for @versionLabel.
  ///
  /// In en, this message translates to:
  /// **'SentryOps Vigilance System v4.0'**
  String get versionLabel;

  /// No description provided for @biometricSignIn.
  ///
  /// In en, this message translates to:
  /// **'Sign in with fingerprint'**
  String get biometricSignIn;

  /// No description provided for @biometricFaceId.
  ///
  /// In en, this message translates to:
  /// **'Sign in with Face ID'**
  String get biometricFaceId;

  /// No description provided for @biometricButtonLabel.
  ///
  /// In en, this message translates to:
  /// **'Continue'**
  String get biometricButtonLabel;

  /// No description provided for @biometricReason.
  ///
  /// In en, this message translates to:
  /// **'Authenticate to sign in to SentryOps'**
  String get biometricReason;

  /// No description provided for @usePasswordInstead.
  ///
  /// In en, this message translates to:
  /// **'Use password instead'**
  String get usePasswordInstead;

  /// No description provided for @enableBiometricTitle.
  ///
  /// In en, this message translates to:
  /// **'Sign in faster with biometrics?'**
  String get enableBiometricTitle;

  /// No description provided for @enableBiometricSubtitle.
  ///
  /// In en, this message translates to:
  /// **'Use your device\'s fingerprint instead of typing your password.'**
  String get enableBiometricSubtitle;

  /// No description provided for @enableBiometricFaceSubtitle.
  ///
  /// In en, this message translates to:
  /// **'Use Face ID instead of typing your password.'**
  String get enableBiometricFaceSubtitle;

  /// No description provided for @enable.
  ///
  /// In en, this message translates to:
  /// **'Enable'**
  String get enable;

  /// No description provided for @notNow.
  ///
  /// In en, this message translates to:
  /// **'Not Now'**
  String get notNow;

  /// No description provided for @biometricCredentialsInvalid.
  ///
  /// In en, this message translates to:
  /// **'Saved biometric credentials are no longer valid. Please sign in with your password.'**
  String get biometricCredentialsInvalid;

  /// No description provided for @fingerprintSignIn.
  ///
  /// In en, this message translates to:
  /// **'Fingerprint Sign-In'**
  String get fingerprintSignIn;

  /// No description provided for @fingerprintSignInSubtitle.
  ///
  /// In en, this message translates to:
  /// **'Sign in with your fingerprint or Face ID'**
  String get fingerprintSignInSubtitle;

  /// No description provided for @biometricUnavailable.
  ///
  /// In en, this message translates to:
  /// **'No fingerprint or Face ID is set up on this device'**
  String get biometricUnavailable;

  /// No description provided for @enableBiometricConfirmTitle.
  ///
  /// In en, this message translates to:
  /// **'Enable Fingerprint Sign-In'**
  String get enableBiometricConfirmTitle;

  /// No description provided for @enableBiometricConfirmSubtitle.
  ///
  /// In en, this message translates to:
  /// **'Enter your password to enable biometric sign-in'**
  String get enableBiometricConfirmSubtitle;

  /// No description provided for @confirmPasswordEmpty.
  ///
  /// In en, this message translates to:
  /// **'Please enter your password'**
  String get confirmPasswordEmpty;

  /// No description provided for @wrongPassword.
  ///
  /// In en, this message translates to:
  /// **'Incorrect password. Try again.'**
  String get wrongPassword;

  /// No description provided for @biometricEnabledSnack.
  ///
  /// In en, this message translates to:
  /// **'Fingerprint sign-in enabled'**
  String get biometricEnabledSnack;

  /// No description provided for @biometricDisabledSnack.
  ///
  /// In en, this message translates to:
  /// **'Fingerprint sign-in disabled'**
  String get biometricDisabledSnack;

  /// No description provided for @biometricAuthReason.
  ///
  /// In en, this message translates to:
  /// **'Authenticate to enable biometric sign-in'**
  String get biometricAuthReason;
}

class _AppLocalizationsDelegate extends LocalizationsDelegate<AppLocalizations> {
  const _AppLocalizationsDelegate();

  @override
  Future<AppLocalizations> load(Locale locale) {
    return SynchronousFuture<AppLocalizations>(lookupAppLocalizations(locale));
  }

  @override
  bool isSupported(Locale locale) => <String>['en', 'fr'].contains(locale.languageCode);

  @override
  bool shouldReload(_AppLocalizationsDelegate old) => false;
}

AppLocalizations lookupAppLocalizations(Locale locale) {


  // Lookup logic when only language code is specified.
  switch (locale.languageCode) {
    case 'en': return AppLocalizationsEn();
    case 'fr': return AppLocalizationsFr();
  }

  throw FlutterError(
    'AppLocalizations.delegate failed to load unsupported locale "$locale". This is likely '
    'an issue with the localizations generation tool. Please file an issue '
    'on GitHub with a reproducible sample app and the gen-l10n configuration '
    'that was used.'
  );
}
