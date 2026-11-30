import 'dart:convert';

import '../../../core/network/json.dart';
import '../../../core/network/paginated.dart';

/// Bildirim kategorisi (ham `type` değerinden).
enum NotificationCategory { job, document, payment, attendance, general }

/// Sunucudaki bildirim kaydı.
class AppNotification {
  const AppNotification({
    required this.id,
    required this.title,
    required this.body,
    required this.type,
    required this.createdAt,
    required this.isRead,
    required this.data,
  });

  final int id;
  final String title;
  final String body;

  /// Ham tür, küçük harf (`job_offer`, `document`, `payment` ...).
  final String type;
  final DateTime? createdAt;
  final bool isRead;
  final Json data;

  NotificationCategory get category {
    final t = type;
    if (t.startsWith('job')) return NotificationCategory.job;
    if (t.startsWith('document')) return NotificationCategory.document;
    if (t.startsWith('payment') || t.startsWith('advance')) return NotificationCategory.payment;
    if (t == 'check_in' || t == 'check_out') return NotificationCategory.attendance;
    return NotificationCategory.general;
  }

  AppNotification markRead() => AppNotification(
        id: id,
        title: title,
        body: body,
        type: type,
        createdAt: createdAt,
        isRead: true,
        data: data,
      );

  factory AppNotification.fromJson(Json j) {
    final rawData = j['data'];
    Json data = asMap(rawData);
    if (rawData is String && rawData.trim().startsWith('{')) {
      try {
        data = asMap(jsonDecode(rawData));
      } on FormatException {
        data = {};
      }
    }
    return AppNotification(
      id: asInt(j['id']),
      title: asString(j['title']),
      body: asString(j['body'] ?? j['message']),
      type: asString(j['type'] ?? data['type']).trim().toLowerCase(),
      createdAt: asDate(j['created_at']),
      isRead: asBool(j['is_read']) || j['read_at'] != null,
      data: data,
    );
  }
}

/// Bir bildirim sayfası + sunucunun okunmamış sayısı.
class NotificationPage {
  const NotificationPage({required this.page, required this.unreadCount});

  final Paginated<AppNotification> page;

  /// `meta.unread_count`; yoksa null.
  final int? unreadCount;

  factory NotificationPage.fromResponse(Object? body) {
    final root = asMap(body);
    final data = root['data'];
    final meta = asMap(root['meta'] ?? root['pagination'] ?? (data is Map ? (data['meta'] ?? data['pagination']) : null));
    final unread = asIntOrNull(meta['unread_count'] ?? root['unread_count'] ?? (data is Map ? data['unread_count'] : null));
    return NotificationPage(
      page: Paginated.fromResponse(body, AppNotification.fromJson),
      unreadCount: unread,
    );
  }

  /// Sunucu sayısı; yoksa bu sayfadaki okunmamışlar.
  // DOĞRULANMADI: `unread_count` gelmezse yalnızca ilk sayfa sayılır (eksik olabilir).
  int get unreadOrCounted => unreadCount ?? page.items.where((n) => !n.isRead).length;
}
