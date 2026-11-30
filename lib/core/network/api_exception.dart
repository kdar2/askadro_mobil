/// Tüm ağ/sunucu hataları bu tipe çevrilir. Kullanıcıya her zaman [message]
/// gösterilir (asla `toString()` değil).
class ApiException implements Exception {
  const ApiException({
    required this.message,
    this.statusCode,
    this.code,
    this.fieldErrors = const {},
    this.data,
    this.kind = ApiErrorKind.server,
  });

  /// Kullanıcıya gösterilecek Türkçe mesaj.
  final String message;
  final int? statusCode;

  /// Sunucunun `code` veya `error_code` alanı (ör. `account_exists`,
  /// `LOCATION_TOO_FAR`, `SESSION_EXPIRED_NEW_LOGIN`).
  final String? code;

  /// 422 doğrulama hataları: alan adı → mesajlar.
  final Map<String, List<String>> fieldErrors;

  /// Ham yanıt gövdesi (özel durumlar için, ör. QR hata ayrıntıları).
  final Object? data;

  final ApiErrorKind kind;

  bool get isNetwork => kind == ApiErrorKind.network;
  bool get isUnauthorized => statusCode == 401;
  bool get isValidation => statusCode == 422;

  /// Bir alanın ilk hata mesajı.
  String? fieldError(String field) {
    final list = fieldErrors[field];
    return (list == null || list.isEmpty) ? null : list.first;
  }

  @override
  String toString() => message;
}

enum ApiErrorKind { network, timeout, server, cancelled, unknown }
