import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/network/paginated.dart';
import '../data/notification_models.dart';
import '../data/notifications_repository.dart';
import 'unread_count_provider.dart';

class NotificationsState {
  const NotificationsState({required this.page, required this.unreadCount, this.loadingMore = false, this.loadMoreFailed = false});

  final Paginated<AppNotification> page;
  final int unreadCount;
  final bool loadingMore;
  final bool loadMoreFailed;

  List<AppNotification> get items => page.items;
  bool get hasMore => page.hasMore;

  NotificationsState copyWith({
    Paginated<AppNotification>? page,
    int? unreadCount,
    bool? loadingMore,
    bool? loadMoreFailed,
  }) =>
      NotificationsState(
        page: page ?? this.page,
        unreadCount: unreadCount ?? this.unreadCount,
        loadingMore: loadingMore ?? this.loadingMore,
        loadMoreFailed: loadMoreFailed ?? this.loadMoreFailed,
      );
}

/// Bildirim listesi (sayfalı). Okundu işaretlemeleri yalnızca sunucu başarı
/// dönerse yerelde uygulanır ve okunmamış rozetine yansıtılır.
final notificationsProvider =
    AsyncNotifierProvider.autoDispose<NotificationsController, NotificationsState>(NotificationsController.new);

class NotificationsController extends AsyncNotifier<NotificationsState> {
  NotificationsRepository get _repo => ref.read(notificationsRepositoryProvider);

  @override
  Future<NotificationsState> build() async {
    final first = await ref.watch(notificationsRepositoryProvider).fetch(page: 1);
    final unread = first.unreadOrCounted;
    if (ref.mounted) ref.read(unreadNotificationsCountProvider.notifier).set(unread);
    return NotificationsState(page: first.page, unreadCount: unread);
  }

  Future<void> loadMore() async {
    final s = state.value;
    if (s == null || !s.hasMore || s.loadingMore) return;
    state = AsyncData(s.copyWith(loadingMore: true, loadMoreFailed: false));
    try {
      final next = await _repo.fetch(page: s.page.currentPage + 1);
      if (!ref.mounted) return;
      final cur = state.value ?? s;
      // Sayfalar arasında kayan kayıtları tekrar gösterme.
      final seen = cur.items.map((e) => e.id).toSet();
      final fresh = next.page.items.where((e) => !seen.contains(e.id)).toList();
      state = AsyncData(cur.copyWith(
        page: cur.page.appendPage(Paginated(
          items: fresh,
          currentPage: next.page.currentPage,
          lastPage: next.page.lastPage,
          total: next.page.total,
        )),
        unreadCount: next.unreadCount ?? cur.unreadCount,
        loadingMore: false,
      ));
    } catch (_) {
      if (!ref.mounted) return;
      final cur = state.value ?? s;
      state = AsyncData(cur.copyWith(loadingMore: false, loadMoreFailed: true));
    }
  }

  /// Okundu işaretler; hata [ApiException] olarak fırlar.
  Future<void> markRead(AppNotification n) async {
    if (n.isRead) return;
    await _repo.markRead(n.id);
    if (!ref.mounted) return;
    final s = state.value;
    if (s == null) return;
    final unread = s.unreadCount > 0 ? s.unreadCount - 1 : 0;
    state = AsyncData(s.copyWith(
      page: Paginated(
        items: [for (final e in s.items) e.id == n.id ? e.markRead() : e],
        currentPage: s.page.currentPage,
        lastPage: s.page.lastPage,
        total: s.page.total,
      ),
      unreadCount: unread,
    ));
    ref.read(unreadNotificationsCountProvider.notifier).set(unread);
  }

  /// Tümünü okundu işaretler; hata [ApiException] olarak fırlar.
  Future<void> markAllRead() async {
    await _repo.markAllRead();
    if (!ref.mounted) return;
    final s = state.value;
    if (s != null) {
      state = AsyncData(s.copyWith(
        page: Paginated(
          items: [for (final e in s.items) e.markRead()],
          currentPage: s.page.currentPage,
          lastPage: s.page.lastPage,
          total: s.page.total,
        ),
        unreadCount: 0,
      ));
    }
    ref.read(unreadNotificationsCountProvider.notifier).set(0);
  }
}
