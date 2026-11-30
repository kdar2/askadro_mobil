import 'package:flutter/foundation.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/network/api_client.dart';
import '../../../core/network/api_endpoints.dart';
import '../../../core/providers.dart';

/// Anlık (push) bildirim token kaydı.
///
/// HENÜZ KULLANILMIYOR: projede Firebase yapılandırılmadı (firebase_core /
/// firebase_messaging paketi yok). Entegrasyon yapıldığında:
/// - girişte ve token yenilendiğinde [PushService.registerToken],
/// - normal çıkışta, logout isteğinden ÖNCE [PushService.unregister] çağrılmalı.
///
/// DOĞRULANMADI:
/// - Backend'in `device_type: "web"` değerini kabul edip etmediği (eski
///   uygulama yalnızca `ios` / `android` gönderiyordu).
/// - Bildirim tercihlerinin (cihazda saklanan) backend'e taşınması için uç yok;
///   eski uygulama FCM topic aboneliği kullanıyordu.
abstract interface class PushService {
  Future<void> registerToken(String token);
  Future<void> unregister(String token);
}

/// `POST /api/v2/worker/device-token` `{fcm_token, device_type}` ve
/// `DELETE` aynı uç `{fcm_token}`.
class ApiPushService implements PushService {
  ApiPushService(this._api);
  final ApiClient _api;

  static String get deviceType {
    if (kIsWeb) return 'web';
    return defaultTargetPlatform == TargetPlatform.iOS ? 'ios' : 'android';
  }

  @override
  Future<void> registerToken(String token) async {
    if (token.trim().isEmpty) return;
    await _api.post(Api.deviceToken, body: {'fcm_token': token, 'device_type': deviceType});
  }

  @override
  Future<void> unregister(String token) async {
    if (token.trim().isEmpty) return;
    await _api.delete(Api.deviceToken, body: {'fcm_token': token});
  }
}

final pushServiceProvider = Provider<PushService>((ref) => ApiPushService(ref.watch(apiClientProvider)));
