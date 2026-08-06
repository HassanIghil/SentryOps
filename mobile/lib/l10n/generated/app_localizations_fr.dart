// ignore: unused_import
import 'package:intl/intl.dart' as intl;
import 'app_localizations.dart';

// ignore_for_file: type=lint

/// The translations for French (`fr`).
class AppLocalizationsFr extends AppLocalizations {
  AppLocalizationsFr([String locale = 'fr']) : super(locale);

  @override
  String get tagline => 'Surveillance de sauvegardes assistée par IA';

  @override
  String get enterEmailAddress => 'Saisissez votre adresse e-mail.';

  @override
  String get enterValidEmail => 'Saisissez une adresse e-mail valide.';

  @override
  String get authErrorTryAgain => 'Erreur d\'authentification. Réessayez.';

  @override
  String get invalidEmailOrPassword => 'E-mail ou mot de passe invalide';

  @override
  String get emailAddress => 'Adresse e-mail';

  @override
  String get accessPassword => 'Mot de passe d\'accès';

  @override
  String get showPassword => 'Afficher le mot de passe';

  @override
  String get hidePassword => 'Masquer le mot de passe';

  @override
  String get forgotPasswordQ => 'Mot de passe oublié ?';

  @override
  String get signIn => 'Se connecter';

  @override
  String get protectedByTwoFactor => 'Protégé par l\'authentification à deux facteurs';

  @override
  String get forgotPassword => 'Mot de passe oublié';

  @override
  String get forgotPasswordSubtitle => 'Saisissez votre adresse e-mail et nous vous enverrons un code de réinitialisation.';

  @override
  String get sendResetCode => 'Envoyer le code';

  @override
  String get checkYourEmail => 'Vérifiez votre e-mail';

  @override
  String otpSentMessage(String email) {
    return 'Si un compte existe pour $email,\nun code de réinitialisation à 6 chiffres a été envoyé.\nSaisissez-le ci-dessous.';
  }

  @override
  String get failedToSendReset => 'Échec de l\'envoi de l\'e-mail de réinitialisation.';

  @override
  String get enterResetCode => 'Saisissez le code de réinitialisation reçu par e-mail.';

  @override
  String get continueAction => 'Continuer';

  @override
  String get resendCode => 'Renvoyer le code';

  @override
  String resendCodeCountdown(String seconds) {
    return 'Renvoyer le code (0:$seconds)';
  }

  @override
  String get changeEmail => 'Changer d\'e-mail';

  @override
  String get codeExpires30 => 'Le code expire dans 30 minutes';

  @override
  String get twoFactorAuth => 'Authentification à deux facteurs';

  @override
  String get enterAuthCode => 'Saisissez le code à 6 chiffres de votre application d\'authentification.';

  @override
  String get invalidCode => 'Code invalide.';

  @override
  String get enterRecoveryCode => 'Saisissez un code de récupération.';

  @override
  String get invalidRecoveryCode => 'Code de récupération invalide.';

  @override
  String get useRecoveryCode => 'Utiliser un code de récupération';

  @override
  String get recoveryCode => 'Code de récupération';

  @override
  String get recoveryCodeHint => 'XXXXX-XXXXX';

  @override
  String get verifyRecoveryCode => 'Vérifier le code de récupération';

  @override
  String get useAuthenticatorCode => 'Utiliser le code de l\'application';

  @override
  String get enter6DigitCode => 'Saisissez le code à 6 chiffres reçu par e-mail.';

  @override
  String get emailVerifiedSuccess => 'E-mail vérifié avec succès !';

  @override
  String verificationCodeSent(String email) {
    return 'Un code de vérification a été envoyé à $email.\nSaisissez-le ci-dessous.';
  }

  @override
  String get codeResent => 'Code renvoyé !';

  @override
  String get verifyEmail => 'Vérifier l\'e-mail';

  @override
  String get emailVerified => 'E-mail vérifié';

  @override
  String get passwordMin8 => 'Le mot de passe doit contenir au moins 8 caractères.';

  @override
  String get newPasswordMin8 => 'Le nouveau mot de passe doit contenir au moins 8 caractères.';

  @override
  String get passwordsDoNotMatch => 'Les mots de passe ne correspondent pas.';

  @override
  String get passwordsMatch => 'Les mots de passe correspondent';

  @override
  String get setNewPassword => 'Définir un nouveau mot de passe';

  @override
  String createNewPasswordFor(String email) {
    return 'Créez un nouveau mot de passe pour $email';
  }

  @override
  String get newPassword => 'Nouveau mot de passe';

  @override
  String get confirmPassword => 'Confirmer le mot de passe';

  @override
  String get resetPassword => 'Réinitialiser le mot de passe';

  @override
  String get minimum8Chars => '8 caractères minimum';

  @override
  String get strengthWeak => 'Faible';

  @override
  String get strengthFair => 'Moyen';

  @override
  String get strengthGood => 'Bon';

  @override
  String get strengthStrong => 'Fort';

  @override
  String get passwordResetTitle => 'Mot de passe réinitialisé !';

  @override
  String get passwordUpdatedSuccess => 'Votre mot de passe a été mis à jour avec succès.';

  @override
  String get backToSignIn => 'Retour à la connexion';

  @override
  String get resetFailed => 'Échec de la réinitialisation.';

  @override
  String get enterCurrentPassword => 'Saisissez votre mot de passe actuel.';

  @override
  String get changePassword => 'Changer le mot de passe';

  @override
  String get changePasswordTitle => 'Mot de passe mis à jour !';

  @override
  String get changePasswordSubtitle => 'Mettre à jour le mot de passe du compte';

  @override
  String get changePasswordHint => 'Utilisez au moins 8 caractères pour votre nouveau mot de passe.';

  @override
  String get currentPassword => 'Mot de passe actuel';

  @override
  String get updatePassword => 'Mettre à jour le mot de passe';

  @override
  String get done => 'Terminé';

  @override
  String get tapBackAgainToExit => 'Appuyez à nouveau pour quitter';

  @override
  String get notifications => 'Notifications';

  @override
  String get settings => 'Paramètres';

  @override
  String get offlineServerUnreachable => 'Hors ligne — serveur inaccessible';

  @override
  String offlineShowingDataTime(String time) {
    return 'Hors ligne — affichage des données du $time';
  }

  @override
  String get emailNotVerified => 'E-mail non vérifié';

  @override
  String get verify => 'Vérifier';

  @override
  String get overview => 'Aperçu';

  @override
  String get thresholds => 'Seuils';

  @override
  String get aiInsights => 'Insights IA';

  @override
  String get addRule => 'Ajouter une règle';

  @override
  String get refresh => 'Actualiser';

  @override
  String get clearAll => 'Tout effacer';

  @override
  String get markAllRead => 'Tout marquer comme lu';

  @override
  String get notificationsCleared => 'Notifications effacées';

  @override
  String get alertsLabel => 'Alertes';

  @override
  String get unread => 'Non lues';

  @override
  String get read => 'Lues';

  @override
  String get serverUnreachableLocal => 'Serveur inaccessible — affichage de l\'historique local';

  @override
  String requestFailed(String code) {
    return 'Échec de la requête ($code)';
  }

  @override
  String get noAlerts => 'Aucune alerte';

  @override
  String get allSystemsOperational => 'Tous les systèmes sont opérationnels';

  @override
  String get noAlertsDevice => 'Aucune alerte enregistrée sur cet appareil';

  @override
  String get failedToSync => 'Échec de la synchronisation du tableau de bord';

  @override
  String get unknownError => 'Erreur inconnue';

  @override
  String get retry => 'Réessayer';

  @override
  String get supervisedServers => 'Serveurs supervisés';

  @override
  String onlineCount(String count) {
    return '$count en ligne';
  }

  @override
  String get backupVolumeHistory => 'Historique du volume de sauvegarde';

  @override
  String get syncRuns => 'Synchronisations';

  @override
  String get failed => 'Échecs';

  @override
  String get copied => 'Copié';

  @override
  String hostColon(String hostname) {
    return 'Hôte : $hostname';
  }

  @override
  String lastSyncLine(String date, String runs, String failed) {
    return 'Dernière synchro : $date - $runs exécutions, $failed échecs';
  }

  @override
  String riskScore(String score) {
    return 'Risque $score%';
  }

  @override
  String get never => 'jamais';

  @override
  String get noVolumeData => 'Aucune donnée de volume pour le moment.';

  @override
  String get syncRunsRecord => 'Les synchronisations s\'enregistrent ici.';

  @override
  String get backupThroughput => 'Débit de sauvegarde';

  @override
  String get tapAnyPoint => 'Touchez un point pour plus de détails';

  @override
  String get vsStart => 'vs début';

  @override
  String failedRuns(int count) {
    return '$count exécution(s) en échec';
  }

  @override
  String avgLabel(String value, String unit) {
    return 'Moy. $value $unit';
  }

  @override
  String peakLabel(String value, String unit) {
    return 'Pic $value $unit';
  }

  @override
  String get failedDays => 'Jours en échec';

  @override
  String dayX(String day) {
    return 'Jour $day';
  }

  @override
  String get deleteRuleQ => 'Supprimer la règle ?';

  @override
  String get deleteRuleConfirm => 'Voulez-vous vraiment supprimer définitivement cette règle de seuil d\'alerte ?';

  @override
  String get cancel => 'Annuler';

  @override
  String get confirm => 'Confirmer';

  @override
  String get or => 'ou';

  @override
  String get delete => 'Supprimer';

  @override
  String get deleteFailed => 'Échec de la suppression de la règle de seuil';

  @override
  String get alertThresholds => 'Seuils d\'alerte';

  @override
  String get noRules => 'Aucune règle configurée';

  @override
  String get noRulesSubtitle => 'Touchez le bouton Ajouter ci-dessous pour définir les paramètres de seuil de sauvegarde.';

  @override
  String get backupVolume => 'Volume de sauvegarde';

  @override
  String get syncDuration => 'Durée de synchronisation';

  @override
  String get diskFree => 'Espace disque libre';

  @override
  String get opLessThan => 'inférieur à';

  @override
  String get opGreaterThan => 'supérieur à';

  @override
  String get opLessOrEqual => 'inférieur ou égal à';

  @override
  String get opGreaterOrEqual => 'supérieur ou égal à';

  @override
  String get opEqual => 'égal à';

  @override
  String serverIdLabel(String id) {
    return 'ID du serveur : $id';
  }

  @override
  String get globalRule => 'Règle globale';

  @override
  String alertIfLine(String metric, String operator, String value, String unit) {
    return 'Alerte si $metric est $operator $value $unit';
  }

  @override
  String get active => 'Actif';

  @override
  String get paused => 'En pause';

  @override
  String get deleteRule => 'Supprimer la règle';

  @override
  String get rulesLabel => 'Règles';

  @override
  String get aiRules => 'Règles IA';

  @override
  String get backupVolumeMetric => 'Volume de sauvegarde';

  @override
  String get syncDurationSeconds => 'Durée de synchronisation (secondes)';

  @override
  String get diskFreePercent => 'Espace disque libre (%)';

  @override
  String get failureRate => 'Taux d\'échec (%)';

  @override
  String get opLt => '<  Inférieur à';

  @override
  String get opGt => '>  Supérieur à';

  @override
  String get opLte => '≤  Inférieur ou égal à';

  @override
  String get opGte => '≥  Supérieur ou égal à';

  @override
  String get opEq => '=  Égal à';

  @override
  String get storedAsBytes => 'Stocké en octets sur le serveur.';

  @override
  String equalsBytes(String value) {
    return '= $value octets (brut)';
  }

  @override
  String get selectServerFirst => 'Veuillez d\'abord sélectionner un serveur.';

  @override
  String errorColon(String error) {
    return 'Erreur : $error';
  }

  @override
  String get editAlertRule => 'Modifier la règle d\'alerte';

  @override
  String get createAlertRule => 'Créer une règle d\'alerte';

  @override
  String get alertConditions => 'Conditions d\'alerte';

  @override
  String get conditionsSubtitle => 'Définissez les garde-fous qui maintiennent les sauvegardes et les serveurs dans des limites saines.';

  @override
  String get targetServer => 'Serveur cible';

  @override
  String get serverRequired => 'Le serveur est requis';

  @override
  String get conditionMetric => 'Métrique de condition';

  @override
  String get conditionOperator => 'Opérateur de condition';

  @override
  String get thresholdValue => 'Valeur du seuil';

  @override
  String get enterThresholdHint => 'Saisissez une valeur numérique de seuil';

  @override
  String get required => 'Requis';

  @override
  String get mustBeNumber => 'Doit être un nombre valide';

  @override
  String get zeroOrGreater => 'Doit être zéro ou supérieur';

  @override
  String get activeRule => 'Règle active';

  @override
  String get deactivatePauses => 'La désactivation mettra en pause les évaluations d\'alerte';

  @override
  String get updateAlertRule => 'Mettre à jour la règle';

  @override
  String get saveAlertRule => 'Enregistrer la règle';

  @override
  String get noRecentObservation => 'Aucune observation récente';

  @override
  String get justNow => 'À l\'instant';

  @override
  String mAgo(int minutes) {
    return 'il y a $minutes min';
  }

  @override
  String hAgo(int hours) {
    return 'il y a $hours h';
  }

  @override
  String dAgo(int days) {
    return 'il y a $days j';
  }

  @override
  String get aiServiceOffline => 'Service IA hors ligne';

  @override
  String get aiMonitoring => 'L\'IA surveille vos serveurs';

  @override
  String get aiAnalyzing => 'La télémétrie récente est analysée pour détecter les risques et les dérives.';

  @override
  String confidenceLabel(String value) {
    return 'Confiance $value%';
  }

  @override
  String get healthy => 'Sains';

  @override
  String get atRisk => 'À risque';

  @override
  String get critical => 'Critiques';

  @override
  String get priorityServers => 'Serveurs prioritaires';

  @override
  String get allServersHealthy => 'Tous les serveurs sont sains, aucune action requise';

  @override
  String get recommendedThresholds => 'Seuils recommandés';

  @override
  String get need14Days => 'Collectez 14+ jours de données pour des recommandations';

  @override
  String get detectedAnomalies => 'Anomalies détectées';

  @override
  String get noAnomalies => 'Aucune anomalie détectée';

  @override
  String get forecastPressure => 'Prévisions et pression';

  @override
  String serverLabel(String id) {
    return 'Serveur $id';
  }

  @override
  String get high => 'ÉLEVÉ';

  @override
  String get medium => 'MOYEN';

  @override
  String get low => 'FAIBLE';

  @override
  String anomaliesCount(int count) {
    return '$count anomalies';
  }

  @override
  String failedCount(int count) {
    return '$count échecs';
  }

  @override
  String get signalLabel => 'Signal';

  @override
  String get reviewTelemetry => 'Examiner la télémétrie récente';

  @override
  String get applied => 'Appliqué';

  @override
  String get suppressed => 'Supprimé';

  @override
  String get applyAlert => 'Appliquer l\'alerte';

  @override
  String get suppress => 'Masquer';

  @override
  String get details => 'Détails';

  @override
  String get createRule => 'Créer une règle';

  @override
  String get anomaly => 'Anomalie';

  @override
  String get statisticalAnomaly => 'Anomalie statistique détectée';

  @override
  String rootCause(String cause) {
    return 'Cause racine : $cause';
  }

  @override
  String get rootCauseTitle => 'Cause racine';

  @override
  String get noRootCause => 'Aucune estimation de cause racine disponible.';

  @override
  String get less => 'Moins';

  @override
  String get forecastNeedsData => 'Les prévisions nécessitent plus de télémétrie';

  @override
  String get diskPressure => 'Pression disque';

  @override
  String projectedUsage(String value) {
    return '$value% d\'utilisation prévue';
  }

  @override
  String get disk80Warning => 'Le disque atteindra bientôt 80 %. Prévoyez une extension.';

  @override
  String get planExpansion => 'Planifier l\'extension';

  @override
  String get suppressSignal => 'Masquer le signal';

  @override
  String get reason => 'Raison';

  @override
  String get whyIgnored => 'Pourquoi ignorer ce signal ?';

  @override
  String get noRecommendation => 'Aucune recommandation disponible à masquer.';

  @override
  String get recommendationSuppressed => 'Recommandation masquée.';

  @override
  String get couldNotSuppress => 'Impossible de masquer.';

  @override
  String get noThresholdRecommendation => 'Aucune recommandation de seuil disponible pour ce serveur.';

  @override
  String get alertRuleCreated => 'Règle d\'alerte créée avec succès.';

  @override
  String get couldNotCreateAlert => 'Impossible de créer l\'alerte. Elle est peut-être déjà appliquée.';

  @override
  String couldNotCreateAlertError(String error) {
    return 'Impossible de créer l\'alerte : $error';
  }

  @override
  String get signalSuppressed => 'Signal masqué avec succès.';

  @override
  String suppressError(String error) {
    return 'Impossible de masquer le signal : $error';
  }

  @override
  String get unknown => 'Inconnu';

  @override
  String get serverDetails => 'Détails du serveur';

  @override
  String get couldNotLoadLogs => 'Impossible de charger les journaux de synchronisation';

  @override
  String get storage => 'STOCKAGE';

  @override
  String get aiRisk => 'RISQUE IA';

  @override
  String get syncStats => 'STATISTIQUES SYNC';

  @override
  String get success => 'Réussites';

  @override
  String get failureRisk => 'Risque d\'échec';

  @override
  String get day14History => 'Historique des volumes (14 jours)';

  @override
  String get volumeCopied => 'Volume copié';

  @override
  String get today => 'Aujourd\'hui';

  @override
  String daysAgo(int days) {
    return '-${days}j';
  }

  @override
  String get recentSyncOps => 'Opérations de synchronisation récentes';

  @override
  String get last20 => '20 dernières';

  @override
  String get noSyncLogs => 'Aucun journal de synchronisation disponible.';

  @override
  String get errorDetails => 'Détails de l\'erreur';

  @override
  String get close => 'Fermer';

  @override
  String transferred(String size) {
    return '$size transférés';
  }

  @override
  String durationLine(String seconds, String mbps) {
    return 'Durée : ${seconds}s - $mbps Mbps';
  }

  @override
  String get settingsTitle => 'Paramètres';

  @override
  String get preferences => 'PRÉFÉRENCES';

  @override
  String get pushAlerts => 'Alertes push';

  @override
  String get pushAlertsSubtitle => 'Recevoir des avertissements en cas de dépassement de seuil';

  @override
  String get language => 'Langue';

  @override
  String get languageEnglish => 'Anglais';

  @override
  String get languageFrench => 'Français';

  @override
  String get systemLanguage => 'Langue du système';

  @override
  String get account => 'COMPTE';

  @override
  String get copilot => 'COPILOTE';

  @override
  String get aiCopilotSuite => 'Suite Copilot IA';

  @override
  String get copilotSubtitle => 'Analyse prédictive des journaux et prévisions';

  @override
  String get signOut => 'Se déconnecter';

  @override
  String get signOutConfirm => 'Voulez-vous vraiment mettre fin à votre session SentryOps ?';

  @override
  String get verified => 'Vérifié';

  @override
  String get notVerified => 'Non vérifié';

  @override
  String get verifyEmailAddress => 'Vérifier l\'adresse e-mail';

  @override
  String get versionLabel => 'Système de vigilance SentryOps v4.0';

  @override
  String get biometricSignIn => 'Se connecter avec empreinte';

  @override
  String get biometricFaceId => 'Se connecter avec Face ID';

  @override
  String get biometricButtonLabel => 'Continuer';

  @override
  String get biometricReason => 'Authentifiez-vous pour accéder à SentryOps';

  @override
  String get usePasswordInstead => 'Utiliser le mot de passe';

  @override
  String get enableBiometricTitle => 'Se connecter plus vite grâce aux données biométriques ?';

  @override
  String get enableBiometricSubtitle => 'Utilisez l\'empreinte de votre appareil au lieu de saisir votre mot de passe.';

  @override
  String get enableBiometricFaceSubtitle => 'Utilisez Face ID au lieu de saisir votre mot de passe.';

  @override
  String get enable => 'Activer';

  @override
  String get notNow => 'Plus tard';

  @override
  String get biometricCredentialsInvalid => 'Les identifiants biométriques enregistrés ne sont plus valides. Veuillez vous connecter avec votre mot de passe.';

  @override
  String get fingerprintSignIn => 'Connexion par empreinte';

  @override
  String get fingerprintSignInSubtitle => 'Connectez-vous avec votre empreinte ou Face ID';

  @override
  String get biometricUnavailable => 'Aucune empreinte ni Face ID n\'est configuré sur cet appareil';

  @override
  String get enableBiometricConfirmTitle => 'Activer la connexion par empreinte';

  @override
  String get enableBiometricConfirmSubtitle => 'Saisissez votre mot de passe pour activer la connexion biométrique';

  @override
  String get confirmPasswordEmpty => 'Veuillez saisir votre mot de passe';

  @override
  String get wrongPassword => 'Mot de passe incorrect. Réessayez.';

  @override
  String get biometricEnabledSnack => 'Connexion par empreinte activée';

  @override
  String get biometricDisabledSnack => 'Connexion par empreinte désactivée';

  @override
  String get biometricAuthReason => 'Authentifiez-vous pour activer la connexion biométrique';
}
