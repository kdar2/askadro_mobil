import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:vardiya_app/core/network/api_client.dart';
import 'package:vardiya_app/core/network/api_endpoints.dart';
import 'package:vardiya_app/core/network/api_exception.dart';
import 'package:vardiya_app/core/network/json.dart';
import 'package:vardiya_app/core/providers.dart';

/// Şifre sıfırlama (3 adım): kod gönder → kodu doğrula → yeni şifre.
///
/// DOĞRULANMADI: Eski uygulamada bu akış arayüze bağlı değildi; veri katmanı
/// `send-code {email}`, `check-code {code}`, `reset {password,
/// password_confirmation}` gönderiyordu. Sunucunun kodu hangi kullanıcıyla
/// ilişkilendirdiği bilinmediğinden her adımda e-posta ve kod da gönderilir;
/// `check-code` yanıtında bir sıfırlama anahtarı (`token` / `reset_token`)
/// dönerse `reset` isteğine eklenir.
class PasswordResetRepository {
  PasswordResetRepository(this._api);
  final ApiClient _api;

  Future<String?> sendCode(String email) async {
    final body = await _api.post(Api.passwordSendCode, body: {'email': email.trim()});
    _ensureOk(body);
    return _messageOf(body);
  }

  /// Başarılıysa (varsa) sunucunun döndürdüğü sıfırlama anahtarını verir.
  Future<String?> checkCode(String email, String code) async {
    final body = await _api.post(Api.passwordCheckCode, body: {'email': email.trim(), 'code': code.trim()});
    _ensureOk(body);
    final m = asMap(body);
    final d = asMap(m['data']);
    // DOĞRULANMADI: anahtarın adı ve yeri.
    return asStringOrNull(m['reset_token'] ?? m['token'] ?? d['reset_token'] ?? d['token']);
  }

  Future<void> reset({
    required String email,
    required String code,
    required String password,
    String? token,
  }) async {
    final body = await _api.post(Api.passwordReset, body: {
      'email': email.trim(),
      'code': code.trim(),
      'token': ?token,
      'password': password,
      'password_confirmation': password,
    });
    _ensureOk(body);
  }

  /// DOĞRULANMADI: bazı uçlar 200 ile `{success: false}` / `{status: false}`
  /// dönebiliyor; bu durumda hata sayılır.
  static void _ensureOk(Object? body) {
    if (body is! Map) return;
    final success = body['success'];
    final status = body['status'];
    final failed = success == false || status == false || (status is num && status == 0);
    if (failed) {
      throw ApiException(message: _messageOf(body) ?? 'İşlem tamamlanamadı. Lütfen tekrar deneyin.');
    }
  }

  static String? _messageOf(Object? body) => body is Map ? asStringOrNull(body['message']) : null;
}

final passwordResetRepositoryProvider =
    Provider<PasswordResetRepository>((ref) => PasswordResetRepository(ref.watch(apiClientProvider)));
