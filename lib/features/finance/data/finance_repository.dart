import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/network/api_client.dart';
import '../../../core/network/api_endpoints.dart';
import '../../../core/network/json.dart';
import '../../../core/providers.dart';
import 'finance_models.dart';

class FinanceRepository {
  FinanceRepository(this._api);
  final ApiClient _api;

  Future<MonthlySummary> monthlySummary({required int month, required int year}) async {
    final body = await _api.get(Api.monthlySummary, query: {'month': month, 'year': year});
    return MonthlySummary.fromResponse(body, month: month, year: year);
  }

  Future<List<Payment>> payments({required int month, required int year}) async {
    final body = await _api.get(Api.payments, query: {'month': month, 'year': year});
    final list = unwrapList(body, keys: const ['payments']);
    final items = asMapList(list).map(Payment.fromJson).toList()
      ..sort((a, b) {
        final da = a.date, db = b.date;
        if (da == null && db == null) return 0;
        if (da == null) return 1;
        if (db == null) return -1;
        return db.compareTo(da);
      });
    return items;
  }
}

final financeRepositoryProvider = Provider<FinanceRepository>((ref) => FinanceRepository(ref.watch(apiClientProvider)));
