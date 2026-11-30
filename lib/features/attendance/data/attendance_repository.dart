import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/network/api_client.dart';
import '../../../core/network/api_endpoints.dart';
import '../../../core/network/api_exception.dart';
import '../../../core/providers.dart';
import 'attendance_models.dart';

final attendanceRepositoryProvider = Provider<AttendanceRepository>(
  (ref) => AttendanceRepository(ref.watch(apiClientProvider)),
);

/// QR ile giriş/çıkış uçları.
class AttendanceRepository {
  AttendanceRepository(this._api);
  final ApiClient _api;

  Future<TodayStatus> todayStatus() async => TodayStatus.fromResponse(await _api.get(Api.qrTodayStatus));

  /// `POST qr/validate` `{office_id, token?}`.
  ///
  /// Atama yoksa sunucu 4xx ile `has_assignment: false` dönebilir; bu durumda
  /// da sonuç olarak okunur.
  Future<QrValidation> validate(QrPayload qr) async {
    try {
      final body = await _api.post(Api.qrValidate, body: {'office_id': qr.officeId, ...qr.tokenFields});
      return QrValidation.fromResponse(body);
    } on ApiException catch (e) {
      final d = e.data;
      // DOĞRULANMADI: validate'in atama yokken 200 mü 4xx mi döndüğü bilinmiyor.
      if (d is Map && d.containsKey('has_assignment')) return QrValidation.fromResponse(d);
      rethrow;
    }
  }

  /// `POST qr/check-in` veya `qr/check-out`.
  ///
  /// Gövde: `{office_id, latitude?, longitude?, token?, job_id?}`. Koordinatlar
  /// yalnızca ikisi birden varsa eklenir. HTTP 400 (ve `error_code` içeren
  /// diğer 4xx) gövdesi de [AttendanceResult] olarak döner; ağ/sunucu hataları
  /// [ApiException] fırlatır.
  Future<AttendanceResult> submit({
    required AttendanceDirection direction,
    required QrPayload qr,
    double? latitude,
    double? longitude,
    int? jobId,
  }) async {
    final body = <String, Object>{
      'office_id': qr.officeId,
      if (latitude != null && longitude != null) ...{'latitude': latitude, 'longitude': longitude},
      ...qr.tokenFields,
      // DOĞRULANMADI: eski uygulama job_id göndermiyordu; backend yok sayabilir.
      'job_id': ?jobId,
    };
    try {
      final res = await _api.post(direction.isIn ? Api.qrCheckIn : Api.qrCheckOut, body: body);
      return AttendanceResult.fromResponse(res);
    } on ApiException catch (e) {
      final status = e.statusCode ?? 0;
      if (status == 400 || (status >= 400 && status < 500 && status != 401 && AttendanceResult.looksLikeResult(e.data))) {
        if (e.data is Map) return AttendanceResult.fromResponse(e.data);
      }
      rethrow;
    }
  }
}
