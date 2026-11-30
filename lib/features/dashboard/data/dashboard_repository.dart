import 'package:vardiya_app/core/network/api_client.dart';
import 'package:vardiya_app/core/network/api_endpoints.dart';
import 'package:vardiya_app/core/network/api_exception.dart';
import 'package:vardiya_app/core/network/paginated.dart';

import 'dashboard_models.dart';

class DashboardRepository {
  const DashboardRepository(this._api);
  final ApiClient _api;

  /// Eski uygulama ve API dokümanı `POST /api/v2/dashboard` (gövdesiz) kullanıyor.
  /// DOĞRULANMADI: GET desteği; sunucu 405 dönerse GET ile tekrar denenir.
  Future<DashboardData> dashboard() async {
    Object? body;
    try {
      body = await _api.post(Api.dashboard);
    } on ApiException catch (e) {
      if (e.statusCode != 405) rethrow;
      body = await _api.get(Api.dashboard);
    }
    return DashboardData.fromResponse(body);
  }

  Future<Paginated<ShiftJob>> workerJobs(ShiftQuery q, {int page = 1}) async {
    final body = await _api.get(Api.workerJobs, query: {
      'month': q.month.month,
      'year': q.month.year,
      'status': q.filter.api,
      'page': page,
      'per_page': 20,
    });
    return Paginated.fromResponse(body, ShiftJob.fromJson, listKeys: const ['jobs', 'items', 'data']);
  }

  /// 1 = kabul, 0 = ret.
  Future<void> changeStatus(int id, int status) => _api.post(Api.changeJobStatus, body: {'id': id, 'status': status});
}
