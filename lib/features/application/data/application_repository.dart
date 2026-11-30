import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:vardiya_app/core/network/api_client.dart';
import 'package:vardiya_app/core/network/api_endpoints.dart';
import 'package:vardiya_app/core/network/json.dart';
import 'package:vardiya_app/core/providers.dart';
import 'package:vardiya_app/core/widgets/widgets.dart';

/// `GET /api/application/form-data` seçenek listeleri (`[{id, name}]`).
/// Eksik liste boş kabul edilir.
class ApplicationFormOptions {
  const ApplicationFormOptions({
    required this.titles,
    required this.referralSources,
    required this.cities,
    required this.educationLevels,
    required this.bloodTypes,
    required this.maritalStatuses,
    required this.genders,
    required this.workingStatuses,
    required this.languages,
  });

  final List<Option<int>> titles;
  final List<Option<int>> referralSources;
  final List<Option<int>> cities;
  final List<Option<int>> educationLevels;
  final List<Option<int>> bloodTypes;
  final List<Option<int>> maritalStatuses;
  final List<Option<int>> genders;
  final List<Option<int>> workingStatuses;
  final List<Option<int>> languages;

  factory ApplicationFormOptions.fromResponse(Object? body) {
    final j = unwrapMap(body);
    List<Option<int>> list(String key) => optionsOf(j[key]);
    return ApplicationFormOptions(
      titles: list('titles'),
      referralSources: list('referral_sources'),
      cities: list('cities'),
      educationLevels: list('education_levels'),
      bloodTypes: list('blood_types'),
      maritalStatuses: list('marital_statuses'),
      genders: list('genders'),
      workingStatuses: list('working_statuses'),
      languages: list('languages'),
    );
  }

  static List<Option<int>> optionsOf(Object? raw) => [
        for (final m in asMapList(raw))
          if (asIntOrNull(m['id']) != null) Option(asInt(m['id']), asString(m['name'], '-')),
      ];
}

class ApplicationRepository {
  ApplicationRepository(this._api);
  final ApiClient _api;

  Future<ApplicationFormOptions> formOptions() async =>
      ApplicationFormOptions.fromResponse(await _api.get(Api.applicationFormData));

  /// Yanıt `{data: [...]}`, `{districts: [...]}` veya düz dizi olabilir.
  Future<List<Option<int>>> districts(int cityId) async {
    final body = await _api.get(Api.applicationDistricts(cityId));
    return ApplicationFormOptions.optionsOf(unwrapList(body, keys: const ['districts']));
  }

  /// Mevcut başvuru (reddedilmiş kullanıcının yeniden başvurusu için ön doldurma).
  ///
  /// DOĞRULANMADI: Eski uygulamada tanımlı ama hiçbir ekrandan çağrılmıyordu.
  /// Başvuru yoksa veya yanıt beklenmedikse `null` döner.
  Future<Json?> myApplication() async {
    final body = await _api.get(Api.applicationMe);
    final j = unwrapMap(body);
    final hasData = j.containsKey('id_number') || j.containsKey('name') || j.containsKey('id');
    return hasData ? j : null;
  }

  /// Yanıt gövdesi kullanılmıyor.
  Future<void> store(Json body) => _api.post(Api.applicationStore, body: body);
}

final applicationRepositoryProvider =
    Provider<ApplicationRepository>((ref) => ApplicationRepository(ref.watch(apiClientProvider)));
