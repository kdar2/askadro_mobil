import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/network/api_client.dart';
import '../../../core/network/api_endpoints.dart';
import '../../../core/providers.dart';
import 'notification_models.dart';

final notificationsRepositoryProvider = Provider<NotificationsRepository>(
  (ref) => NotificationsRepository(ref.watch(apiClientProvider)),
);

class NotificationsRepository {
  NotificationsRepository(this._api);
  final ApiClient _api;

  /// `GET notifications?page=N` → `data[]` + `meta{current_page, last_page, total, unread_count}`.
  Future<NotificationPage> fetch({int page = 1}) async =>
      NotificationPage.fromResponse(await _api.get(Api.notifications, query: {'page': page}));

  Future<void> markRead(int id) => _api.post(Api.markNotificationRead(id));

  Future<void> markAllRead() => _api.post(Api.markAllNotificationsRead);
}
