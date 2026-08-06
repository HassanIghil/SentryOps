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

class _NotificationsScreenState extends State<NotificationsScreen>
    with TickerProviderStateMixin {
  static const _warning = Color(0xFFB45309);

  List<NotificationEvent> _items = [];
  bool _fromServer = false;
  bool _loading = true;

  AnimationController? _skeletonController;
  Animation<double>? _skeletonPulse;

  @override
  void initState() {
    super.initState();
    _load();
    NotificationService.addListener(_onLocalHistoryChanged);
  }

  @override
  void dispose() {
    _skeletonController?.dispose();
    NotificationService.removeListener(_onLocalHistoryChanged);
    super.dispose();
  }

  bool get _reducedMotion => MediaQuery.disableAnimationsOf(context);

  void _ensureSkeletonRunning() {
    if (_reducedMotion) return;
    if (_skeletonController?.isAnimating ?? false) return;
    final controller = _skeletonController ??=
        AnimationController(
          vsync: this,
          duration: const Duration(milliseconds: 900),
        );
    _skeletonPulse ??= Tween<double>(begin: 0.45, end: 1.0).animate(
      CurvedAnimation(parent: controller, curve: Curves.easeInOut),
    );
    controller.repeat(reverse: true);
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
    final unreadCount = _items.where((e) => !e.isRead).length;

    return Scaffold(
      backgroundColor: AppColors.background,
      appBar: AppBar(
        title: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            Text(l10n.notifications),
            if (unreadCount > 0) ...[
              const SizedBox(width: 8),
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
                decoration: BoxDecoration(
                  color: _warning.withValues(alpha: 0.1),
                  borderRadius: BorderRadius.circular(8),
                ),
                child: Text(
                  '$unreadCount',
                  style: GoogleFonts.inter(
                    fontSize: 11,
                    fontWeight: FontWeight.w700,
                    color: _warning,
                  ),
                ),
              ),
            ],
          ],
        ),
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
          if (_fromServer && unreadCount > 0)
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
      return _buildSkeleton();
    }

    if (_items.isEmpty) {
      return _buildEmpty();
    }

    return RefreshIndicator(
      onRefresh: _load,
      child: _buildList(),
    );
  }

  // -------------------------------------------------------------------------
  // Loading skeleton
  // -------------------------------------------------------------------------
  Widget _buildSkeleton() {
    _ensureSkeletonRunning();
    Widget skeletonCard() => Container(
          height: 96,
          decoration: BoxDecoration(
            color: AppColors.surfaceContainerLowest,
            borderRadius: BorderRadius.circular(20),
            border: Border.all(
                color: AppColors.outline.withValues(alpha: 0.35)),
          ),
          padding: const EdgeInsets.all(16),
          child: Row(
            children: [
              Container(
                width: 44,
                height: 44,
                decoration: BoxDecoration(
                  color: AppColors.surfaceContainerHigh,
                  borderRadius: BorderRadius.circular(12),
                ),
              ),
              const SizedBox(width: 14),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  mainAxisAlignment: MainAxisAlignment.center,
                  children: [
                    Container(
                      width: 160,
                      height: 14,
                      decoration: BoxDecoration(
                        color: AppColors.surfaceContainerHigh,
                        borderRadius: BorderRadius.circular(7),
                      ),
                    ),
                    const SizedBox(height: 10),
                    Container(
                      width: 220,
                      height: 10,
                      decoration: BoxDecoration(
                        color: AppColors.surfaceContainerHigh,
                        borderRadius: BorderRadius.circular(5),
                      ),
                    ),
                  ],
                ),
              ),
            ],
          ),
        );

    final cards = List.generate(
      4,
      (_) => Padding(
        padding: const EdgeInsets.only(bottom: 12),
        child: skeletonCard(),
      ),
    );

    if (_reducedMotion) {
      return ListView(
        padding: const EdgeInsets.all(24),
        physics: const AlwaysScrollableScrollPhysics(),
        children: cards,
      );
    }

    return FadeTransition(
      opacity: _skeletonPulse!,
      child: ListView(
        padding: const EdgeInsets.all(24),
        physics: const AlwaysScrollableScrollPhysics(),
        children: cards,
      ),
    );
  }

  // -------------------------------------------------------------------------
  // Empty state
  // -------------------------------------------------------------------------
  Widget _buildEmpty() {
    final l10n = AppLocalizations.of(context);
    return SingleChildScrollView(
      physics: const AlwaysScrollableScrollPhysics(),
      child: SizedBox(
        height: MediaQuery.of(context).size.height,
        child: Center(
          child: Padding(
            padding: const EdgeInsets.all(24),
            child: Column(
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                Container(
                  width: 80,
                  height: 80,
                  decoration: BoxDecoration(
                    color: AppColors.successContainer,
                    shape: BoxShape.circle,
                    border: Border.all(
                        color: AppColors.success.withValues(alpha: 0.3)),
                  ),
                  child: Icon(
                    Icons.check_circle,
                    size: 40,
                    color: AppColors.success,
                  ),
                ),
                const SizedBox(height: 24),
                Text(
                  l10n.noAlerts,
                  style: GoogleFonts.inter(
                    fontSize: 20,
                    fontWeight: FontWeight.w700,
                    letterSpacing: -0.3,
                  ),
                ),
                const SizedBox(height: 8),
                Text(
                  _fromServer
                      ? l10n.allSystemsOperational
                      : l10n.noAlertsDevice,
                  textAlign: TextAlign.center,
                  style: GoogleFonts.inter(
                    fontSize: 14,
                    height: 1.4,
                    fontWeight: FontWeight.w500,
                    color: AppColors.secondary,
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }

  // -------------------------------------------------------------------------
  // Stats row + grouped list
  // -------------------------------------------------------------------------
  Widget _buildList() {
    final l10n = AppLocalizations.of(context);
    final unread = _items.where((e) => !e.isRead).toList();
    final read = _items.where((e) => e.isRead).toList();
    final failures = _items.where((e) => e.type == 'sync_fail').length;

    return ListView(
      padding: const EdgeInsets.all(24),
      physics: const AlwaysScrollableScrollPhysics(),
      children: [
        if (!_fromServer) ...[
          Container(
            width: double.infinity,
            padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
            decoration: BoxDecoration(
              color: Colors.amber.shade50,
              borderRadius: BorderRadius.circular(12),
              border: Border.all(color: Colors.amber.shade200),
            ),
            child: Row(
              children: [
                Icon(Icons.history, size: 18, color: _warning),
                const SizedBox(width: 8),
                Expanded(
                  child: Text(
                    l10n.serverUnreachableLocal,
                    style: GoogleFonts.inter(
                      fontSize: 12,
                      fontWeight: FontWeight.w600,
                      color: _warning,
                    ),
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(height: 20),
        ],
        Row(
          children: [
            Expanded(
                child: _statCard(l10n.alertsLabel, '${_items.length}',
                    Icons.notifications_outlined, AppColors.primary)),
            const SizedBox(width: 12),
            Expanded(
                child: _statCard(l10n.unread, '${unread.length}',
                    Icons.mark_email_unread_outlined, _warning)),
            const SizedBox(width: 12),
            Expanded(
                child: _statCard(l10n.failed, '$failures',
                    Icons.error_outline, AppColors.error)),
          ],
        ),
        const SizedBox(height: 28),
        if (unread.isNotEmpty) ...[
          _groupHeader(l10n.unread, unread.length, _warning),
          const SizedBox(height: 10),
          ..._eventTiles(unread, 0),
        ],
        if (read.isNotEmpty) ...[
          const SizedBox(height: 20),
          _groupHeader(l10n.read, read.length, AppColors.outline),
          const SizedBox(height: 10),
          ..._eventTiles(read, unread.length),
        ],
        const SizedBox(height: 20),
      ],
    );
  }

  List<Widget> _eventTiles(List<NotificationEvent> events, int startIndex) {
    return [
      for (var i = 0; i < events.length; i++)
        _eventCard(events[i], startIndex + i),
    ];
  }

  Widget _groupHeader(String label, int count, Color color) {
    return Row(
      children: [
        Container(
          width: 8,
          height: 8,
          decoration: BoxDecoration(color: color, shape: BoxShape.circle),
        ),
        const SizedBox(width: 8),
        Text(
          label.toUpperCase(),
          style: GoogleFonts.inter(
            fontSize: 12,
            fontWeight: FontWeight.w700,
            letterSpacing: 0.12,
            color: AppColors.secondary,
          ),
        ),
        const SizedBox(width: 8),
        Container(
          padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 2),
          decoration: BoxDecoration(
            color: color.withValues(alpha: 0.1),
            borderRadius: BorderRadius.circular(8),
          ),
          child: Text(
            '$count',
            style: GoogleFonts.inter(
              fontSize: 11,
              fontWeight: FontWeight.w700,
              color: color,
            ),
          ),
        ),
      ],
    );
  }

  Widget _statCard(String label, String value, IconData icon, Color color) {
    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: AppColors.surfaceContainerLowest,
        borderRadius: BorderRadius.circular(24),
        border: Border.all(color: AppColors.outline.withValues(alpha: 0.45)),
        boxShadow: [
          BoxShadow(
            color: AppColors.outline.withValues(alpha: 0.12),
            blurRadius: 16,
            offset: const Offset(0, 6),
            spreadRadius: -3,
          ),
        ],
      ),
      child: Column(
        children: [
          Container(
            width: 40,
            height: 40,
            decoration: BoxDecoration(
              color: color.withValues(alpha: 0.14),
              borderRadius: BorderRadius.circular(12),
            ),
            child: Icon(icon, color: color, size: 20),
          ),
          const SizedBox(height: 12),
          FittedBox(
            fit: BoxFit.scaleDown,
            child: Text(
              value,
              maxLines: 1,
              style: GoogleFonts.inter(
                  fontSize: 20, fontWeight: FontWeight.w700, color: color),
            ),
          ),
          const SizedBox(height: 6),
          Text(
            label,
            style: GoogleFonts.inter(
                color: AppColors.secondary,
                fontSize: 11,
                fontWeight: FontWeight.w600,
                letterSpacing: 0.06),
          ),
        ],
      ),
    );
  }

  // -------------------------------------------------------------------------
  // Event card
  // -------------------------------------------------------------------------
  Widget _eventCard(NotificationEvent event, int index) {
    final isFail = event.type == 'sync_fail';
    final color = isFail ? AppColors.error : _warning;
    final icon = isFail ? Icons.error_outline : Icons.warning_amber_rounded;
    final unread = !event.isRead;

    Widget card = Container(
      decoration: BoxDecoration(
        color: unread
            ? AppColors.surfaceContainerLowest
            : AppColors.surfaceContainerHigh.withValues(alpha: 0.6),
        borderRadius: BorderRadius.circular(20),
        border: Border.all(
          color: unread
              ? AppColors.outline.withValues(alpha: 0.35)
              : AppColors.outline.withValues(alpha: 0.15),
        ),
        boxShadow: unread
            ? [
                BoxShadow(
                  color: AppColors.outline.withValues(alpha: 0.08),
                  blurRadius: 16,
                  offset: const Offset(0, 4),
                  spreadRadius: -2,
                ),
              ]
            : null,
      ),
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Container(
              width: 44,
              height: 44,
              decoration: BoxDecoration(
                color: unread
                    ? color.withValues(alpha: 0.12)
                    : AppColors.outline.withValues(alpha: 0.08),
                borderRadius: BorderRadius.circular(12),
              ),
              child: Icon(
                icon,
                color: unread ? color : AppColors.outline,
                size: 22,
              ),
            ),
            const SizedBox(width: 14),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    children: [
                      Expanded(
                        child: Text(
                          event.title,
                          style: GoogleFonts.inter(
                            fontWeight: FontWeight.w700,
                            fontSize: 14,
                            height: 1.3,
                            color: unread
                                ? AppColors.onSurface
                                : AppColors.onSurfaceVariant,
                          ),
                        ),
                      ),
                      if (unread) ...[
                        const SizedBox(width: 8),
                        Container(
                          width: 8,
                          height: 8,
                          decoration: BoxDecoration(
                            color: color,
                            shape: BoxShape.circle,
                          ),
                        ),
                      ],
                    ],
                  ),
                  if (event.body.isNotEmpty) ...[
                    const SizedBox(height: 4),
                    Text(
                      event.body,
                      maxLines: 2,
                      overflow: TextOverflow.ellipsis,
                      style: GoogleFonts.inter(
                        color: unread
                            ? AppColors.secondary
                            : AppColors.outline,
                        fontSize: 13,
                        height: 1.4,
                      ),
                    ),
                  ],
                  const SizedBox(height: 6),
                  Text(
                    _formatTime(event.timestamp),
                    style: GoogleFonts.inter(
                      color: AppColors.outline,
                      fontSize: 11,
                      fontWeight: FontWeight.w500,
                    ),
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );

    if (_reducedMotion) {
      return Padding(padding: const EdgeInsets.only(bottom: 12), child: card);
    }

    return Padding(
      padding: const EdgeInsets.only(bottom: 12),
      child: TweenAnimationBuilder<double>(
        tween: Tween(begin: 0.0, end: 1.0),
        duration: Duration(milliseconds: 300 + (index * 50)),
        curve: Curves.easeOut,
        builder: (context, value, child) {
          return Opacity(
            opacity: value,
            child: Transform.translate(
              offset: Offset(0, 8 * (1 - value)),
              child: child,
            ),
          );
        },
        child: card,
      ),
    );
  }

  String _formatTime(DateTime time) {
    final l10n = AppLocalizations.of(context);
    final now = DateTime.now();
    final diff = now.difference(time);

    if (diff.inMinutes < 1) {
      return l10n.justNow;
    }
    if (diff.inHours < 1) {
      return l10n.mAgo(diff.inMinutes);
    }
    if (diff.inDays < 1) {
      return l10n.hAgo(diff.inHours);
    }
    return DateFormat('MMM d, HH:mm').format(time);
  }
}
