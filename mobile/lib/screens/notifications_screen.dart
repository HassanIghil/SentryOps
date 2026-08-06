import 'package:dio/dio.dart';
import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:intl/intl.dart';
import 'package:provider/provider.dart';

import '../l10n/generated/app_localizations.dart';
import '../services/api_service.dart';
import '../services/notification_service.dart';
import '../theme/app_theme.dart';

class NotificationsScreen extends StatefulWidget {
  const NotificationsScreen({super.key});

  @override
  State<NotificationsScreen> createState() => _NotificationsScreenState();
}

class _NotificationsScreenState extends State<NotificationsScreen> {
  List<NotificationEvent> _items = [];
  bool _fromServer = false;
  bool _loading = true;

  @override
  void initState() {
    super.initState();
    _load();
    NotificationService.addListener(_onLocalHistoryChanged);
  }

  @override
  void dispose() {
    NotificationService.removeListener(_onLocalHistoryChanged);
    super.dispose();
  }

  void _onLocalHistoryChanged() {
    // Only react when showing the local fallback list.
    if (!_fromServer && mounted) {
      setState(() => _items = List.of(NotificationService.history));
    }
  }

  Future<void> _load() async {
    setState(() => _loading = true);
    final api = context.read<ApiService>();
    await NotificationService.loadHistory();
    await api.sessionReady;

    if (!api.hasToken) {
      _showLocal();
      return;
    }

    try {
      final rows = await api.getNotifications();
      if (!mounted) return;
      setState(() {
        _items = rows
            .map((r) => NotificationEvent(
                  id: (r['id'] as num?)?.toInt() ?? 0,
                  title: (r['title'] as String?) ?? '',
                  body: (r['body'] as String?) ?? '',
                  timestamp:
                      DateTime.tryParse((r['created_at'] as String?) ?? '') ??
                      DateTime.now(),
                  type: (r['type'] as String?) ?? 'alert',
                  sourceKey: 'server-${r['id']}',
                  isRead: (r['is_read'] as bool?) ?? false,
                ))
            .toList();
        _fromServer = true;
        _loading = false;
      });
    } on DioException {
      // Offline or auth failure: fall back to the on-device history.
      _showLocal();
    }
  }

  void _showLocal() {
    if (!mounted) return;
    setState(() {
      _items = List.of(NotificationService.history);
      _fromServer = false;
      _loading = false;
    });
  }

  Future<void> _markAllRead() async {
    final api = context.read<ApiService>();
    try {
      await api.markAllNotificationsRead();
      if (!mounted) return;
      setState(() {
        _items = _items.map((e) => e.copyWith(isRead: true)).toList();
      });
    } on DioException catch (e) {
      _showError(e);
    }
  }

  Future<void> _clearAll() async {
    final l10n = AppLocalizations.of(context);
    final api = context.read<ApiService>();
    await NotificationService.clearHistory();
    if (!_fromServer) {
      if (mounted) setState(() => _items = []);
      _snack(l10n.notificationsCleared);
      return;
    }

    try {
      await api.clearNotifications();
      if (!mounted) return;
      setState(() => _items = []);
      _snack(l10n.notificationsCleared);
    } on DioException catch (e) {
      _showError(e);
    }
  }

  void _showError(DioException e) {
    final l10n = AppLocalizations.of(context);
    final offline = e.response == null;
    _snack(offline
        ? l10n.serverUnreachableLocal
        : l10n.requestFailed('${e.response?.statusCode}'));
  }

  void _snack(String message) {
    if (!mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(content: Text(message)),
    );
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    return Scaffold(
      backgroundColor: AppColors.background,
      appBar: AppBar(
        title: Text(l10n.notifications),
        automaticallyImplyLeading: true,
        actions: [
          IconButton(
            icon: const Icon(Icons.refresh),
            tooltip: l10n.refresh,
            onPressed: _loading ? null : _load,
          ),
          if (_items.isNotEmpty)
            IconButton(
              icon: const Icon(Icons.clear_all),
              tooltip: l10n.clearAll,
              onPressed: _clearAll,
            ),
          if (_fromServer && _items.any((e) => !e.isRead))
            IconButton(
              icon: const Icon(Icons.done_all),
              tooltip: l10n.markAllRead,
              onPressed: _markAllRead,
            ),
        ],
      ),
      body: _buildBody(),
    );
  }

  Widget _buildBody() {
    if (_loading) {
      return const Center(child: CircularProgressIndicator());
    }

    if (_items.isEmpty) {
      return Center(
        child: Padding(
          padding: const EdgeInsets.all(24),
          child: Column(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              Container(
                width: 100,
                height: 100,
                decoration: BoxDecoration(
                  color: AppColors.success.withAlpha(36),
                  shape: BoxShape.circle,
                ),
                child: Icon(
                  Icons.check_circle,
                  size: 60,
                  color: AppColors.success,
                ),
              ),
              const SizedBox(height: 28),
              Text(
                AppLocalizations.of(context).noAlerts,
                style: GoogleFonts.inter(
                  fontSize: 22,
                  fontWeight: FontWeight.w800,
                  letterSpacing: -0.4,
                ),
              ),
              const SizedBox(height: 10),
              Text(
                _fromServer
                    ? AppLocalizations.of(context).allSystemsOperational
                    : AppLocalizations.of(context).noAlertsDevice,
                textAlign: TextAlign.center,
                style: GoogleFonts.inter(
                  fontSize: 14,
                  fontWeight: FontWeight.w500,
                  color: AppColors.secondary,
                ),
              ),
            ],
          ),
        ),
      );
    }

    return ListView.separated(
      padding: const EdgeInsets.all(16),
      itemCount: _items.length,
      separatorBuilder: (_, __) => const SizedBox(height: 8),
      itemBuilder: (context, index) {
        final event = _items[index];
        final isFail = event.type == 'sync_fail';
        final icon =
            isFail ? Icons.error_outline : Icons.warning_amber_rounded;
        final color = isFail ? AppColors.error : Colors.orange.shade700;
        final time = DateFormat('MMM d, HH:mm').format(event.timestamp);

        return Container(
          decoration: BoxDecoration(
            color: AppColors.surfaceContainerLowest,
            borderRadius: BorderRadius.circular(16),
            border: Border.all(
              color: color.withAlpha(77),
            ),
          ),
          child: ListTile(
            contentPadding: const EdgeInsets.symmetric(
              horizontal: 16,
              vertical: 8,
            ),
            leading: Icon(icon, color: color, size: 28),
            title: Row(
              children: [
                Expanded(
                  child: Text(
                    event.title,
                    style: GoogleFonts.inter(
                      fontWeight: FontWeight.w600,
                      fontSize: 14,
                    ),
                  ),
                ),
                if (_fromServer && !event.isRead)
                  Container(
                    width: 8,
                    height: 8,
                    decoration: BoxDecoration(
                      color: color,
                      shape: BoxShape.circle,
                    ),
                  ),
              ],
            ),
            subtitle: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                const SizedBox(height: 4),
                Text(
                  event.body,
                  style: GoogleFonts.inter(
                    color: AppColors.secondary,
                    fontSize: 12,
                  ),
                ),
                const SizedBox(height: 4),
                Text(
                  time,
                  style: GoogleFonts.inter(
                    color: AppColors.outline,
                    fontSize: 11,
                  ),
                ),
              ],
            ),
          ),
        );
      },
    );
  }
}
