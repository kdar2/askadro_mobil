import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/network/paginated.dart';
import '../data/advance_models.dart';
import '../data/advance_repository.dart';

final advanceStatusProvider = FutureProvider.autoDispose<AdvanceStatus>(
  (ref) => ref.watch(advanceRepositoryProvider).status(),
);

/// Form bilgisi yüklenemezse form limitsiz çalışır (sunucu yine kontrol eder).
final advanceFormInfoProvider = FutureProvider.autoDispose<AdvanceFormInfo>(
  (ref) => ref.watch(advanceRepositoryProvider).formInfo(),
);

/// Dilekçe için profil bilgisi. Hata olursa boş değer (dilekçede noktalı boşluk).
final advancePetitionProfileProvider = FutureProvider.autoDispose<PetitionProfile>((ref) async {
  try {
    return await ref.watch(advanceRepositoryProvider).petitionProfile();
  } catch (_) {
    return PetitionProfile.empty;
  }
});

/// Sayfalı talep geçmişi.
class AdvanceHistoryController extends AsyncNotifier<Paginated<AdvanceRequest>> {
  bool _loadingMore = false;

  @override
  Future<Paginated<AdvanceRequest>> build() => ref.watch(advanceRepositoryProvider).history(1);

  /// Sonraki sayfa. Hata olursa [ApiException] fırlatır; liste korunur.
  Future<void> loadMore() async {
    final current = state.value;
    if (current == null || !current.hasMore || _loadingMore || state.isLoading) return;
    _loadingMore = true;
    try {
      final next = await ref.read(advanceRepositoryProvider).history(current.currentPage + 1);
      if (!ref.mounted) return;
      state = AsyncData(current.appendPage(next));
    } finally {
      _loadingMore = false;
    }
  }
}

final advanceHistoryProvider =
    AsyncNotifierProvider.autoDispose<AdvanceHistoryController, Paginated<AdvanceRequest>>(AdvanceHistoryController.new);
