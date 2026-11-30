import '../../../core/network/api_client.dart';
import '../../../core/network/api_endpoints.dart';
import '../../../core/network/json.dart';
import '../../../core/widgets/fields.dart' show Option;
import 'profile_models.dart';

/// Profil, banka ve müsaitlik uçları.
///
/// Backend sözleşmesi (eski uygulama kod yorumu): profil formlarında
/// `null` = alanı temizle, `""` = 422, anahtar yok = mevcut değeri koru.
class ProfileRepository {
  ProfileRepository(this._api);
  final ApiClient _api;

  Future<ProfileSummary> fetchSummary() async {
    final body = await _api.get(Api.profile);
    return ProfileSummary.fromJson(profileBody(body));
  }

  /// Form ekranları için birleşik profil verisi: `/profile` + bölüm uçları
  /// (`/personal`, `/contact`, `/education`). Bölüm uçlarının değerleri
  /// genel profilin üzerine yazılır. Hepsi başarısızsa ilk hata fırlatılır.
  Future<Json> fetchDetail() async {
    Future<Json?> safe(Future<Json> Function() f, List<Object> errors) async {
      try {
        return await f();
      } catch (e) {
        errors.add(e);
        return null;
      }
    }

    final errors = <Object>[];
    final results = await Future.wait([
      safe(() async => profileBody(await _api.get(Api.profile)), errors),
      safe(() async => unwrapMap(await _api.get(Api.profileContact)), errors),
      safe(() async => unwrapMap(await _api.get(Api.profileEducation)), errors),
      safe(() async => unwrapMap(await _api.get(Api.profilePersonal)), errors),
    ]);
    // Genel profil uç noktası olmadan form güvenilir değil (eksik alanlar boş
    // görünür); bu durumda hata göster.
    if (results.first == null) throw errors.first;
    final merged = <String, dynamic>{};
    for (final r in results) {
      if (r == null) continue;
      r.forEach((k, v) {
        if (v != null) merged[k] = v;
      });
    }
    // Eğitim ucu `education_level` adıyla da dönebilir.
    merged['education'] ??= merged['education_level'];
    return merged;
  }

  Future<ProfileCompletion> fetchCompletion() async =>
      ProfileCompletion.fromResponse(await _api.get(Api.profileCompletion));

  Future<ProfileFormOptions> fetchFormOptions() async =>
      ProfileFormOptions.fromResponse(await _api.get(Api.profileFormOptions));

  /// `GET /profile/districts/{cityId}` → `data` | `districts`.
  Future<List<Option<String>>> fetchDistricts(String cityId) async {
    final body = await _api.get('${Api.profileDistricts}/$cityId');
    return parseOptions(unwrapList(body, keys: const ['districts']));
  }

  /// `POST /profile/personal` (JSON). Yalnızca değişen anahtarlar.
  Future<void> savePersonal(Json body) => _api.post(Api.profilePersonal, body: body);

  /// `POST /profile/contact`: `phone, phone2, email`.
  Future<void> saveContact(Json body) => _api.post(Api.profileContact, body: body);

  /// `POST /profile/education`: `education, language1, blood_type, height, weight, shoe_size`.
  Future<void> saveEducation(Json body) => _api.post(Api.profileEducation, body: body);

  /// DOĞRULANMADI: eski uygulamada bu uç hiç çağrılmıyordu. Alan adı `photo`
  /// varsayıldı. Yanıtta yeni URL varsa döndürülür.
  Future<String?> uploadPhoto(UploadFile file, {void Function(int, int)? onProgress}) async {
    final body = await _api.upload(Api.profilePhoto, files: {'photo': file}, onProgress: onProgress);
    final d = unwrapMap(body);
    return asStringOrNull(d['profile_image'] ?? d['url'] ?? d['photo_url'] ?? d['profile_photo']);
  }

  Future<BankInfo> fetchBankInfo() async => BankInfo.fromResponse(await _api.get(Api.bankInfo));

  /// `PUT /bank-info`. Dört anahtarın hepsi gönderilir (eski uygulama da öyle
  /// yapıyordu); boş alan `null`.
  /// DOĞRULANMADI: backend'in eksik anahtarı koruyup korumadığı bilinmiyor,
  /// bu yüzden kısmi gövde yerine tam gövde gönderiliyor.
  Future<void> saveBankInfo(Json body) => _api.put(Api.bankInfo, body: body);

  Future<Availability> fetchAvailability() async => Availability.fromResponse(await _api.get(Api.availability));

  /// `PUT /availability`: `{monday: bool, ..., sunday: bool}`.
  Future<void> saveAvailability(Map<String, bool> days) => _api.put(Api.availability, body: days);
}
