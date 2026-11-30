import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/network/json.dart';
import '../../../core/providers.dart';
import '../../../core/widgets/fields.dart' show Option;
import '../data/profile_models.dart';
import '../data/profile_repository.dart';

final profileRepositoryProvider = Provider<ProfileRepository>((ref) => ProfileRepository(ref.watch(apiClientProvider)));

/// Oturum değişince (giriş/çıkış) profil verileri sıfırlanır.
bool _authed(Ref ref) => ref.watch(sessionProvider.select((s) => s.isAuthenticated));

/// Profil başlığı (ad, fotoğraf, ünvan). Yenilemek: `ref.invalidate(profileSummaryProvider)`.
final profileSummaryProvider = FutureProvider<ProfileSummary?>((ref) async {
  if (!_authed(ref)) return null;
  return ref.watch(profileRepositoryProvider).fetchSummary();
});

/// Profil tamamlama yüzdesi ve eksik alanlar.
final profileCompletionProvider = FutureProvider<ProfileCompletion?>((ref) async {
  if (!_authed(ref)) return null;
  return ref.watch(profileRepositoryProvider).fetchCompletion();
});

/// Form ekranları için birleşik profil verisi.
final profileDetailProvider = FutureProvider.autoDispose<Json>((ref) async {
  if (!_authed(ref)) return const {};
  return ref.watch(profileRepositoryProvider).fetchDetail();
});

/// Seçenek listeleri. Hata olursa boş listeler (form yine açılır, seçimler
/// "Seçenek yok" gösterir).
final profileFormOptionsProvider = FutureProvider<ProfileFormOptions>((ref) async {
  if (!_authed(ref)) return ProfileFormOptions.empty;
  try {
    return await ref.watch(profileRepositoryProvider).fetchFormOptions();
  } catch (_) {
    return ProfileFormOptions.empty;
  }
});

/// İl → ilçeler.
final profileDistrictsProvider = FutureProvider.autoDispose.family<List<Option<String>>, String>((ref, cityId) {
  return ref.watch(profileRepositoryProvider).fetchDistricts(cityId);
});

final bankInfoProvider = FutureProvider.autoDispose<BankInfo>((ref) {
  return ref.watch(profileRepositoryProvider).fetchBankInfo();
});

final availabilityProvider = FutureProvider.autoDispose<Availability>((ref) {
  return ref.watch(profileRepositoryProvider).fetchAvailability();
});

/// Kayıt sonrası profil ve tamamlama verilerini tazeler. `await` sonrasında
/// widget kapanmış olabileceği için konteyner üzerinden çağrılır:
/// `ProviderScope.containerOf(context, listen: false)`.
void invalidateProfileData(ProviderContainer c) {
  c.invalidate(profileSummaryProvider);
  c.invalidate(profileCompletionProvider);
  c.invalidate(profileDetailProvider);
}
