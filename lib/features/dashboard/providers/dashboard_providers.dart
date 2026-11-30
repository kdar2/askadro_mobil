import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:vardiya_app/core/network/paginated.dart';
import 'package:vardiya_app/core/providers.dart';
import 'package:vardiya_app/features/job_listings/providers/paged_state.dart';

import '../data/dashboard_models.dart';
import '../data/dashboard_repository.dart';

final dashboardRepositoryProvider = Provider<DashboardRepository>(
  (ref) => DashboardRepository(ref.watch(apiClientProvider)),
);

/// Ana sayfa verisi. Yenileme: `ref.invalidate(dashboardProvider)` (mevcut veri korunur).
final dashboardProvider = FutureProvider<DashboardData>((ref) {
  ref.watch(sessionProvider.select((s) => s.isApproved));
  return ref.watch(dashboardRepositoryProvider).dashboard();
});

/// Vardiya teklifi kabul/ret: işlemdeki vardiya kimliği → gönderilen durum.
/// Yükleme yalnızca ilgili kartta gösterilir.
class ShiftActionController extends Notifier<Map<int, int>> {
  @override
  Map<int, int> build() => const {};

  /// Hata durumunda [ApiException] fırlatır (arayüz mesajı gösterir).
  Future<void> change(int id, int status) async {
    if (state.containsKey(id)) return;
    state = {...state, id: status};
    try {
      await ref.read(dashboardRepositoryProvider).changeStatus(id, status);
      ref.invalidate(workerJobsProvider);
      ref.invalidate(dashboardProvider);
      try {
        await ref.read(dashboardProvider.future);
      } catch (_) {
        // Yenileme hatası ekranda gösterilir; işlem başarılıydı.
      }
    } finally {
      if (ref.mounted) state = Map.of(state)..remove(id);
    }
  }
}

final shiftActionProvider = NotifierProvider<ShiftActionController, Map<int, int>>(ShiftActionController.new);

class ShiftQueryController extends Notifier<ShiftQuery> {
  @override
  ShiftQuery build() {
    final now = DateTime.now();
    return ShiftQuery(month: DateTime(now.year, now.month));
  }

  void setFilter(ShiftFilter f) => state = state.copyWith(filter: f);
  void shiftMonth(int delta) => state = state.copyWith(month: DateTime(state.month.year, state.month.month + delta));
}

final shiftQueryProvider = NotifierProvider<ShiftQueryController, ShiftQuery>(ShiftQueryController.new);

class WorkerJobsNotifier extends PagedNotifier<ShiftJob> {
  late ShiftQuery _q;

  @override
  Future<PagedState<ShiftJob>> build() {
    ref.watch(sessionProvider.select((s) => s.isApproved));
    _q = ref.watch(shiftQueryProvider);
    return loadFirst();
  }

  @override
  Future<Paginated<ShiftJob>> fetchPage(int page) => ref.read(dashboardRepositoryProvider).workerJobs(_q, page: page);

  @override
  Object idOf(ShiftJob item) => item.id;
}

final workerJobsProvider = AsyncNotifierProvider<WorkerJobsNotifier, PagedState<ShiftJob>>(WorkerJobsNotifier.new);
