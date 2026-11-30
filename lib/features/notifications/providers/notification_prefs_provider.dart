import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/providers.dart';

/// Bildirim tercih kategorileri. Anahtarlar eski uygulamayla aynı
/// (`notification_job` ...) ki taşıma gerekirse uyumlu olsun.
enum NotificationPrefCategory {
  job('notification_job'),
  document('notification_document'),
  payment('notification_payment'),
  general('notification_general');

  const NotificationPrefCategory(this.key);
  final String key;
}

class NotificationPrefs {
  const NotificationPrefs({required this.all, required this.categories});

  /// Ana anahtar (`notification_all`).
  final bool all;
  final Map<NotificationPrefCategory, bool> categories;

  bool isOn(NotificationPrefCategory c) => categories[c] ?? true;

  /// Ana anahtar açık ve kategori açıksa etkin.
  bool isEffective(NotificationPrefCategory c) => all && isOn(c);
}

/// Cihazda saklanan bildirim tercihleri (hepsi varsayılan açık).
///
/// DOĞRULANMADI / EKSİK: tercihler backend'e gönderilmiyor (uç yok); push
/// entegrasyonu yapıldığında sunucu tarafına taşınmalı.
final notificationPrefsProvider =
    NotifierProvider<NotificationPrefsController, NotificationPrefs>(NotificationPrefsController.new);

class NotificationPrefsController extends Notifier<NotificationPrefs> {
  static const allKey = 'notification_all';

  @override
  NotificationPrefs build() {
    final p = ref.watch(sharedPreferencesProvider);
    return NotificationPrefs(
      all: p.getBool(allKey) ?? true,
      categories: {for (final c in NotificationPrefCategory.values) c: p.getBool(c.key) ?? true},
    );
  }

  Future<void> setAll(bool value) async {
    state = NotificationPrefs(all: value, categories: state.categories);
    await ref.read(sharedPreferencesProvider).setBool(allKey, value);
  }

  Future<void> setCategory(NotificationPrefCategory c, bool value) async {
    state = NotificationPrefs(all: state.all, categories: {...state.categories, c: value});
    await ref.read(sharedPreferencesProvider).setBool(c.key, value);
  }
}
