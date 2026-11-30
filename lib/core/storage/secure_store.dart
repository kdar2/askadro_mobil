import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:uuid/uuid.dart';

/// Token ve cihaz kimliği deposu.
///
/// Eski uygulamadan farkları:
/// - Parola **asla** saklanmaz. "Beni hatırla" yalnızca token'ın kalıcı
///   saklanıp saklanmayacağını belirler.
/// - Cihaz kimliği bir kez üretilen kalıcı UUID'dir (web dahil her platformda
///   aynı kalır), böylece tek-cihaz kuralı sahte `DEVICE_MISMATCH` üretmez.
class SecureStore {
  SecureStore([FlutterSecureStorage? storage]) : _storage = storage ?? const FlutterSecureStorage();

  final FlutterSecureStorage _storage;

  static const _kToken = 'auth_token';
  static const _kDeviceId = 'device_id';
  static const _kLastIdentifier = 'last_identifier';

  String? _memoryToken;
  String? _deviceId;

  Future<String?> readToken() async {
    if (_memoryToken != null) return _memoryToken;
    try {
      _memoryToken = await _storage.read(key: _kToken);
    } catch (_) {
      _memoryToken = null;
    }
    return _memoryToken;
  }

  /// [persist] false ise token yalnızca bellekte tutulur (uygulama kapanınca
  /// oturum biter).
  Future<void> saveToken(String token, {bool persist = true}) async {
    _memoryToken = token;
    if (persist) {
      await _storage.write(key: _kToken, value: token);
    } else {
      await _storage.delete(key: _kToken);
    }
  }

  /// Token yenilemede mevcut kalıcılık tercihini korur.
  Future<void> replaceToken(String token) async {
    final persisted = await _storage.read(key: _kToken);
    await saveToken(token, persist: persisted != null);
  }

  Future<void> clearToken() async {
    _memoryToken = null;
    await _storage.delete(key: _kToken);
  }

  Future<String> deviceId() async {
    if (_deviceId != null) return _deviceId!;
    var id = await _storage.read(key: _kDeviceId);
    if (id == null || id.isEmpty) {
      id = const Uuid().v4();
      await _storage.write(key: _kDeviceId, value: id);
    }
    return _deviceId = id;
  }

  /// Giriş formunda kolaylık için yalnızca kullanıcı adı (parola değil).
  Future<String?> lastIdentifier() => _storage.read(key: _kLastIdentifier);
  Future<void> setLastIdentifier(String? v) =>
      v == null ? _storage.delete(key: _kLastIdentifier) : _storage.write(key: _kLastIdentifier, value: v);
}
