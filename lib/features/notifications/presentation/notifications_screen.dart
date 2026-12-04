import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../core/network/api_exception.dart';
import '../../../core/providers.dart';
import '../../../core/router/app_routes.dart';
import '../../../core/theme/app_colors.dart';
import '../../../core/theme/app_theme.dart';
import '../../../core/utils/formatters.dart';
import '../../../core/widgets/widgets.dart';
import '../data/notification_models.dart';
import '../providers/notifications_provider.dart';
import 'notification_visuals.dart';

/// Bildirim merkezi: sayfalı liste, Tümü/Okunmamış filtresi, okundu işaretleme
/// ve türe göre yönlendirme. Misafir buraya gelemez (router).
class NotificationsScreen extends ConsumerStatefulWidget {
  const NotificationsScreen({super.key});

  @override
  ConsumerState<NotificationsScreen> createState() => _NotificationsScreenState();
}

class _NotificationsScreenState extends ConsumerState<NotificationsScreen> {
  final _scroll = ScrollController();
  bool _unreadOnly = false;
  bool _markingAll = false;

  @override
  void initState() {
    super.initState();
    _scroll.addListener(_onScroll);
  }

  @override
  void dispose() {
    _scroll.dispose();
    super.dispose();
  }

  void _onScroll() {
    if (!_scroll.hasClients) return;
    if (_scroll.position.extentAfter < 300) {
      final s = ref.read(notificationsProvider).value;
      if (s != null && s.hasMore && !s.loadingMore && !s.loadMoreFailed) {
        ref.read(notificationsProvider.notifier).loadMore();
      }
    }
  }

  Future<void> _refresh() async {
    try {
      ref.invalidate(notificationsProvider);
      await ref.read(notificationsProvider.future);
    } catch (_) {
      // Hata, listede gösterilir.
    }
  }

  Future<void> _markAll() async {
    setState(() => _markingAll = true);
    try {
      await ref.read(notificationsProvider.notifier).markAllRead();
      if (mounted) showSnack(context, 'Tüm bildirimler okundu olarak işaretlendi.', type: SnackType.success);
    } on ApiException catch (e) {
      if (mounted) showSnack(context, e, type: SnackType.error);
    } finally {
      if (mounted) setState(() => _markingAll = false);
    }
  }

  /// Türe göre hedef rota; null → detay alt sayfası.
  String? _routeFor(AppNotification n, bool approved) {
    switch (n.category) {
      case NotificationCategory.job:
        return approved ? AppRoutes.dashboard : AppRoutes.myApplications;
      case NotificationCategory.document:
        return approved ? AppRoutes.documents : null;
      case NotificationCategory.payment:
        if (!approved) return null;
        // DOĞRULANMADI: avans bildirimlerinin `advance...` türüyle geldiği varsayılıyor.
        return n.type.startsWith('advance') ? AppRoutes.advance : AppRoutes.finance;
      case NotificationCategory.attendance:
      case NotificationCategory.general:
        return null;
    }
  }

  Future<void> _open(AppNotification n) async {
    if (!n.isRead) {
      try {
        await ref.read(notificationsProvider.notifier).markRead(n);
      } on ApiException {
        // Okundu işaretlenemezse yalnızca rozet güncellenmez; yönlendirme sürer.
      }
    }
    if (!mounted) return;
    final route = _routeFor(n, ref.read(sessionProvider).isApproved);
    if (route != null) {
      context.go(route);
    } else {
      _showDetail(n);
    }
  }

  void _showDetail(AppNotification n) {
    final v = NotificationVisual.of(context, n);
    showAppSheet<void>(
      context,
      title: 'Bildirim',
      builder: (ctx) => SingleChildScrollView(
        padding: const EdgeInsets.fromLTRB(20, 4, 20, 24),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                IconBox(icon: v.icon, color: v.color),
                const SizedBox(width: 12),
                StatusBadge(label: v.label, color: v.color, dense: true),
              ],
            ),
            const SizedBox(height: 14),
            Text(
              n.title.isEmpty ? 'Bildirim' : n.title,
              style: const TextStyle(fontSize: 18, fontWeight: FontWeight.w700),
            ),
            const SizedBox(height: 4),
            Text(
              n.createdAt == null ? '' : '${Fmt.dateTime(n.createdAt)} · ${Fmt.relative(n.createdAt)}',
              style: TextStyle(fontSize: 12, color: ctx.palette.textMuted),
            ),
            const SizedBox(height: 14),
            SelectableText(n.body.isEmpty ? '-' : n.body, style: const TextStyle(fontSize: 15, height: 1.45)),
          ],
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final async = ref.watch(notificationsProvider);
    final s = async.value;
    final unread = s?.unreadCount ?? 0;

    final items = s == null ? const <AppNotification>[] : (_unreadOnly ? s.items.where((n) => !n.isRead).toList() : s.items);

    return AppPage(
      title: 'Bildirimler',
      subtitle: 'Tüm bildirimlerinizi buradan takip edin',
      scrollController: _scroll,
      onRefresh: _refresh,
      actions: [
        if (unread > 0)
          _markingAll
              ? const Padding(
                  padding: EdgeInsets.all(12),
                  child: SizedBox(width: 22, height: 22, child: CircularProgressIndicator(strokeWidth: 2.5, color: Colors.white)),
                )
              : HeaderIconButton(icon: Icons.done_all_rounded, tooltip: 'Tümünü okundu işaretle', onPressed: _markAll),
        if (context.isWide) HeaderIconButton(icon: Icons.refresh_rounded, tooltip: 'Yenile', onPressed: _refresh),
        HeaderIconButton(
          icon: Icons.tune_rounded,
          tooltip: 'Bildirim ayarları',
          onPressed: () => context.push(AppRoutes.notificationSettings),
        ),
      ],
      header: Row(
        children: [
          Expanded(
            child: _Stat(
              icon: Icons.mark_email_unread_rounded,
              color: Theme.of(context).colorScheme.primary,
              label: 'Okunmamış',
              value: s == null ? '-' : Fmt.number(unread),
            ),
          ),
          const SizedBox(width: 12),
          Expanded(
            child: _Stat(
              icon: Icons.notifications_active_rounded,
              color: AppColors.accent,
              label: 'Toplam',
              value: s == null ? '-' : Fmt.number(s.page.total),
            ),
          ),
        ],
      ),
      slivers: [
        SliverToBoxAdapter(
          child: Padding(
            padding: const EdgeInsets.only(top: 16, bottom: 12),
            // Üstteki kartla aynı genişlikte, iki eşit yarı.
            child: SizedBox(
              width: double.infinity,
              child: SegmentedButton<bool>(
                style: const ButtonStyle(
                  visualDensity: VisualDensity(vertical: 1),
                  tapTargetSize: MaterialTapTargetSize.padded,
                ),
                showSelectedIcon: false,
                segments: [
                  const ButtonSegment(value: false, label: Text('Tümü'), icon: Icon(Icons.inbox_rounded)),
                  ButtonSegment(
                    value: true,
                    label: Text(unread > 0 ? 'Okunmamış ($unread)' : 'Okunmamış'),
                    icon: const Icon(Icons.mark_email_unread_outlined),
                  ),
                ],
                selected: {_unreadOnly},
                onSelectionChanged: (v) => setState(() => _unreadOnly = v.first),
              ),
            ),
          ),
        ),
        if (s == null)
          SliverToBoxAdapter(
            child: AsyncValueView<NotificationsState>(
              value: async,
              onRetry: () => ref.invalidate(notificationsProvider),
              data: (_) => const SizedBox.shrink(),
            ),
          )
        else if (items.isEmpty)
          SliverToBoxAdapter(
            child: _unreadOnly
                ? EmptyState(
                    icon: Icons.mark_email_read_outlined,
                    title: 'Okunmamış bildirim yok',
                    message: s.hasMore
                        ? 'Yüklenen bildirimlerin hepsi okunmuş. Daha eskilerini görmek için aşağıdan yükleyin.'
                        : 'Tüm bildirimlerinizi okudunuz.',
                  )
                : const EmptyState(
                    icon: Icons.notifications_off_outlined,
                    title: 'Bildirim yok',
                    message: 'Henüz bildiriminiz bulunmuyor.\nYeni bildirimler burada görünecek.',
                  ),
          )
        else
          SliverList.separated(
            itemCount: items.length,
            separatorBuilder: (_, _) => const SizedBox(height: 10),
            itemBuilder: (_, i) => _NotificationTile(notification: items[i], onTap: () => _open(items[i])),
          ),
        if (s != null && s.hasMore)
          SliverToBoxAdapter(
            child: Padding(
              padding: const EdgeInsets.only(top: 16),
              child: Center(
                child: s.loadingMore
                    ? const SizedBox(width: 28, height: 28, child: CircularProgressIndicator(strokeWidth: 2.5))
                    : Column(
                        children: [
                          if (s.loadMoreFailed)
                            Padding(
                              padding: const EdgeInsets.only(bottom: 8),
                              child: Text(
                                'Sonraki sayfa yüklenemedi.',
                                style: TextStyle(fontSize: 13, color: context.palette.textMuted),
                              ),
                            ),
                          SecondaryButton(
                            label: s.loadMoreFailed ? 'Tekrar Dene' : 'Daha Fazla Göster',
                            icon: Icons.expand_more_rounded,
                            expanded: false,
                            onPressed: () => ref.read(notificationsProvider.notifier).loadMore(),
                          ),
                        ],
                      ),
              ),
            ),
          ),
      ],
    );
  }
}

class _Stat extends StatelessWidget {
  const _Stat({required this.icon, required this.color, required this.label, required this.value});
  final IconData icon;
  final Color color;
  final String label;
  final String value;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        color: color.withValues(alpha: 0.1),
        borderRadius: BorderRadius.circular(AppRadius.md),
      ),
      child: Row(
        children: [
          Icon(icon, color: color),
          const SizedBox(width: 10),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(value, style: const TextStyle(fontSize: 18, fontWeight: FontWeight.w800)),
                Text(label, style: TextStyle(fontSize: 12, color: context.palette.textMuted)),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

class _NotificationTile extends StatelessWidget {
  const _NotificationTile({required this.notification, required this.onTap});
  final AppNotification notification;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final n = notification;
    final v = NotificationVisual.of(context, n);
    final primary = Theme.of(context).colorScheme.primary;
    return AppCard(
      onTap: onTap,
      color: n.isRead ? null : Color.alphaBlend(primary.withValues(alpha: 0.06), context.palette.card),
      borderColor: n.isRead ? null : primary.withValues(alpha: 0.25),
      padding: const EdgeInsets.all(14),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          IconBox(icon: v.icon, color: v.color, padding: 10),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Expanded(
                      child: Text(
                        n.title.isEmpty ? v.label : n.title,
                        maxLines: 2,
                        overflow: TextOverflow.ellipsis,
                        style: TextStyle(fontSize: 15, fontWeight: n.isRead ? FontWeight.w500 : FontWeight.w700),
                      ),
                    ),
                    if (!n.isRead)
                      Padding(
                        padding: const EdgeInsets.only(left: 8, top: 5),
                        child: Semantics(
                          label: 'Okunmadı',
                          child: Container(
                            width: 10,
                            height: 10,
                            decoration: const BoxDecoration(gradient: AppColors.brandGradient, shape: BoxShape.circle),
                          ),
                        ),
                      ),
                  ],
                ),
                if (n.body.isNotEmpty) ...[
                  const SizedBox(height: 4),
                  Text(
                    n.body,
                    maxLines: 2,
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(fontSize: 13, height: 1.35, color: context.palette.textMuted),
                  ),
                ],
                const SizedBox(height: 8),
                Row(
                  children: [
                    Icon(Icons.access_time_rounded, size: 14, color: context.palette.textMuted),
                    const SizedBox(width: 4),
                    Text(Fmt.relative(n.createdAt), style: TextStyle(fontSize: 12, color: context.palette.textMuted)),
                    const SizedBox(width: 10),
                    Flexible(child: StatusBadge(label: v.label, color: v.color, dense: true)),
                  ],
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}
