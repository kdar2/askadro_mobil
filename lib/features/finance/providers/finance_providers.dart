import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../data/finance_models.dart';
import '../data/finance_repository.dart';

/// Seçili ay (gün = 1). Gelecek aylar seçilemez.
class FinanceMonthController extends Notifier<DateTime> {
  static DateTime get currentMonth {
    final n = DateTime.now();
    return DateTime(n.year, n.month);
  }

  @override
  DateTime build() => currentMonth;

  void select(DateTime month) {
    final v = DateTime(month.year, month.month);
    if (v.isAfter(currentMonth)) return;
    state = v;
  }

  void previous() => select(DateTime(state.year, state.month - 1));
  void next() => select(DateTime(state.year, state.month + 1));

  bool get canGoNext => DateTime(state.year, state.month + 1).isAfter(currentMonth) == false;
}

final financeMonthProvider =
    NotifierProvider.autoDispose<FinanceMonthController, DateTime>(FinanceMonthController.new);

/// Ay değişince yeniden yüklenir; bu sırada önceki ayın verisi korunur
/// (`AsyncLoading` + önceki değer).
final monthlySummaryProvider = FutureProvider.autoDispose<MonthlySummary>((ref) {
  final m = ref.watch(financeMonthProvider);
  return ref.watch(financeRepositoryProvider).monthlySummary(month: m.month, year: m.year);
});

final paymentsProvider = FutureProvider.autoDispose<List<Payment>>((ref) {
  final m = ref.watch(financeMonthProvider);
  return ref.watch(financeRepositoryProvider).payments(month: m.month, year: m.year);
});
