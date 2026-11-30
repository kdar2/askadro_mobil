import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/network/api_client.dart';
import '../../../core/network/api_endpoints.dart';
import '../../../core/network/json.dart';
import '../../../core/network/paginated.dart';
import '../../../core/providers.dart';
import 'advance_models.dart';

class AdvanceRepository {
  AdvanceRepository(this._api);
  final ApiClient _api;

  static const pageSize = 10;

  Future<AdvanceStatus> status() async => AdvanceStatus.fromResponse(await _api.get(Api.advanceStatus));

  Future<AdvanceFormInfo> formInfo() async => AdvanceFormInfo.fromResponse(await _api.get(Api.advanceFormInfo));

  /// İki yanıt biçimi: `data` liste + kökte `pagination`/`meta`, ya da
  /// `data: {requests: [...], pagination: {...}}`. [Paginated] ikisini de okur.
  Future<Paginated<AdvanceRequest>> history(int page) async {
    final body = await _api.get(Api.advanceHistory, query: {'page': page, 'per_page': pageSize});
    return Paginated.fromResponse(body, AdvanceRequest.fromJson, listKeys: const ['requests', 'items', 'history']);
  }

  /// Dilekçe önizlemesi için ad soyad, T.C. ve ünvan.
  Future<PetitionProfile> petitionProfile() async => PetitionProfile.fromResponse(await _api.get(Api.profile));

  /// multipart: `amount` (tam sayı metni), `reason`, `form_image`.
  Future<Json> submit({required int amount, required String reason, required UploadFile image}) async {
    final body = await _api.upload(
      Api.advanceSubmit,
      fields: {'amount': amount.toString(), 'reason': reason.trim()},
      files: {'form_image': image},
    );
    return asMap(body);
  }
}

final advanceRepositoryProvider = Provider<AdvanceRepository>((ref) => AdvanceRepository(ref.watch(apiClientProvider)));
