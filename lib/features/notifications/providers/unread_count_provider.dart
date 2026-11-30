import 'dart:async';

import 'package:flutter/widgets.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/providers.dart';
import '../data/notifications_repository.dart';

/// Okunmamış bildirim sayısı.
///
/// Sözleşme: `ref.watch(unreadNotificationsCountProvider)` → `int`
/// (kabuk rozeti ve dashboard kullanır).
/// - Yalnızca giriş yapmış kullanıcıda istek atar; misafirde 0.
/// - Uygulama açıkken 2 dakikada bir ve uygulamaya dönüldüğünde yenilenir.
/// - Hata durumunda son değeri korur (ilk yüklemede 0); asla istisna fırlatmaz.
final unreadNotificationsCountProvider =
    NotifierProvider<UnreadNotificationsCount, int>(UnreadNotificationsCount.new);

class UnreadNotificationsCount extends Notifier<int> {
  static const interval = Duration(minutes: 2);

  bool _loading = false;

  @override
  int build() {
    final authenticated = ref.watch(sessionProvider.select((s) => s.isAuthenticated));
    if (!authenticated) return 0;

    final timer = Timer.periodic(interval, (_) {
      final life = WidgetsBinding.instance.lifecycleState;
      if (life == null || life == AppLifecycleState.resumed) refresh();
    });
    final lifecycle = AppLifecycleListener(onResume: refresh);
    ref.onDispose(() {
      timer.cancel();
      lifecycle.dispose();
    });

    Future.microtask(refresh);
    return 0;
  }

  /// Sunucudan yeniden okur. Bildirim listesi yanıtındaki `unread_count`;
  /// yoksa ilk sayfadaki okunmamışlar sayılır.
  Future<void> refresh() async {
    if (_loading || !ref.mounted) return;
    if (!ref.read(sessionProvider).isAuthenticated) return;
    _loading = true;
    try {
      final page = await ref.read(notificationsRepositoryProvider).fetch(page: 1);
      if (!ref.mounted) return;
      state = page.unreadOrCounted;
    } catch (_) {
      // Rozet sessizce eski değerinde kalır.
    } finally {
      _loading = false;
    }
  }

  /// Bildirim ekranı sunucu sayısını öğrendiğinde.
  void set(int count) {
    if (ref.mounted) state = count < 0 ? 0 : count;
  }

  /// Tek bildirim okundu işaretlendiğinde.
  void decrement() {
    if (ref.mounted && state > 0) state = state - 1;
  }
}
