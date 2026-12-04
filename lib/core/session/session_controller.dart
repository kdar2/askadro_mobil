import 'package:flutter/foundation.dart';
import 'dart:async';

import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../network/api_endpoints.dart';
import '../network/api_exception.dart';
import '../network/json.dart';
import '../providers.dart';
import 'session_models.dart';

/// Oturum durumu: açılışta token kontrolü, giriş, kayıt, çıkış, onay durumu.
///
/// Ekranlar yalnızca bu sınıfı kullanır; token'a doğrudan dokunmaz.
class SessionController extends Notifier<SessionState> {
  StreamSubscription<String?>? _expiredSub;

  @override
  SessionState build() {
    final api = ref.watch(apiClientProvider);
    _expiredSub?.cancel();
    _expiredSub = api.sessionExpired.listen(_onExpired);
    ref.onDispose(() => _expiredSub?.cancel());
    Future.microtask(_restore);
    return SessionState.unknown;
  }

  Future<void> _restore() async {
    final token = await ref.read(secureStoreProvider).readToken();
    if (token == null || token.isEmpty) {
      // Yalnız debug: --dart-define=DEV_EMAIL/DEV_PASSWORD ile otomatik giriş (ekran testleri için).
      const devEmail = String.fromEnvironment('DEV_EMAIL');
      const devPassword = String.fromEnvironment('DEV_PASSWORD');
      if (kDebugMode && devEmail.isNotEmpty && devPassword.isNotEmpty) {
        try {
          await login(devEmail, devPassword);
          return;
        } catch (e) {
          debugPrint('[dev-login] failed: $e');
        }
      }
      state = SessionState.guest;
      return;
    }
    try {
      final approval = await _fetchApproval();
      state = SessionState(status: SessionStatus.authenticated, approval: approval);
    } on ApiException catch (e) {
      if (e.isNetwork || e.kind == ApiErrorKind.timeout) {
        // Çevrimdışı açılış: oturumu koru, onay durumunu bekleyen say.
        state = const SessionState(status: SessionStatus.authenticated, approval: ApprovalStatus.pendingDefault);
      } else {
        await ref.read(secureStoreProvider).clearToken();
        state = SessionState.guest;
      }
    }
  }

  Future<ApprovalStatus> _fetchApproval() async {
    final body = await ref.read(apiClientProvider).get(Api.approvalStatus);
    return ApprovalStatus.fromResponse(body);
  }

  /// Onay durumunu yeniden çeker (ör. başvuru gönderildikten sonra).
  Future<void> refreshApproval() async {
    if (!state.isAuthenticated) return;
    try {
      final approval = await _fetchApproval();
      state = state.copyWith(approval: approval);
    } on ApiException {
      state = state.copyWith(approval: state.approval ?? ApprovalStatus.pendingDefault);
    }
  }

  /// Hata durumunda [ApiException] fırlatır (mesajı doğrudan gösterin).
  Future<void> login(String identifier, String password, {bool rememberMe = true}) async {
    final store = ref.read(secureStoreProvider);
    final identity = await ref.read(deviceIdentityProvider.future);
    final body = await ref.read(apiClientProvider).post(Api.login, body: {
      'identifier': identifier.trim(),
      'password': password,
      'device_id': await store.deviceId(),
      ...identity.toLoginFields(),
    });
    final token = _tokenOf(body);
    if (token == null) {
      throw const ApiException(message: 'Giriş yapılamadı: sunucu oturum bilgisi döndürmedi.');
    }
    await store.saveToken(token, persist: rememberMe);
    await store.setLastIdentifier(rememberMe ? identifier.trim() : null);
    state = const SessionState(status: SessionStatus.authenticated);
    await refreshApproval();
  }

  /// Kayıt; başarılıysa kullanıcı giriş yapmış sayılır.
  /// 422 + `code == 'account_exists'` durumunda [ApiException] fırlatır.
  Future<void> register(RegisterRequest req) async {
    final store = ref.read(secureStoreProvider);
    final identity = await ref.read(deviceIdentityProvider.future);
    final body = await ref.read(apiClientProvider).post(Api.register, body: {
      ...req.toJson(),
      'device_id': await store.deviceId(),
      ...identity.toLoginFields(),
    });
    final token = _tokenOf(body);
    if (token == null) {
      throw const ApiException(message: 'Kayıt tamamlandı ancak oturum açılamadı. Lütfen giriş yapın.');
    }
    await store.saveToken(token);
    state = const SessionState(status: SessionStatus.authenticated);
    await refreshApproval();
  }

  Future<void> logout() async {
    try {
      await ref.read(apiClientProvider).post(Api.logout);
    } catch (_) {}
    await ref.read(secureStoreProvider).clearToken();
    state = SessionState.guest;
  }

  /// Hesap silme. Başarıda oturum kapanır.
  Future<void> deleteAccount(String password) async {
    await ref.read(apiClientProvider).delete(Api.deleteAccount, body: {'password': password});
    await ref.read(secureStoreProvider).clearToken();
    state = SessionState.guest;
  }

  /// "Oturum sonlandırıldı" bildirimi gösterildikten sonra çağrılır.
  void clearExpiredNotice() => state = state.copyWith(clearExpired: true);

  void _onExpired(String? code) {
    if (state.isGuest && code == null) return;
    state = SessionState(status: SessionStatus.guest, expiredCode: code ?? 'SESSION_EXPIRED');
  }

  static String? _tokenOf(Object? body) {
    final m = asMap(body);
    final d = asMap(m['data']);
    return asStringOrNull(m['access_token'] ?? m['token'] ?? d['access_token'] ?? d['token']);
  }
}
