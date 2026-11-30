import 'dart:async';

import 'package:dio/dio.dart';
import 'package:flutter/foundation.dart';

import '../config/app_config.dart';
import '../storage/secure_store.dart';
import 'api_endpoints.dart';
import 'api_exception.dart';
import 'json.dart';

/// Dosya yükleme için platformdan bağımsız parça (web'de yol yok, byte var).
class UploadFile {
  const UploadFile({required this.bytes, required this.filename});
  final Uint8List bytes;
  final String filename;

  MultipartFile toMultipart() => MultipartFile.fromBytes(bytes, filename: filename);
}

/// Tek HTTP istemcisi.
///
/// - Her istekte `Authorization: Bearer` ve `X-Device-Id` ekler.
/// - 401'de: `SESSION_EXPIRED_NEW_LOGIN` / `DEVICE_MISMATCH` → oturumu bitirir;
///   diğerlerinde tek seferlik (eşzamanlı isteklerde ortak) token yenileme dener.
/// - Tüm hataları [ApiException]'a çevirir.
/// - Dönen değer yanıt gövdesidir (`response.data`).
class ApiClient {
  ApiClient(this._store, {Dio? dio})
      : _dio = dio ??
            Dio(BaseOptions(
              baseUrl: AppConfig.apiBaseUrl,
              connectTimeout: AppConfig.connectTimeout,
              receiveTimeout: AppConfig.receiveTimeout,
              headers: const {'Accept': 'application/json'},
            )) {
    _dio.interceptors.add(InterceptorsWrapper(
      onRequest: _onRequest,
      onError: _onError,
    ));
    if (kDebugMode) {
      _dio.interceptors.add(LogInterceptor(requestBody: false, responseBody: false, logPrint: (o) => debugPrint('[API] $o')));
    }
  }

  final Dio _dio;
  final SecureStore _store;

  final _sessionExpired = StreamController<String?>.broadcast();

  /// Oturum sunucu tarafından sonlandırıldığında yayınlanır. Değer: hata kodu
  /// (`SESSION_EXPIRED_NEW_LOGIN`, `DEVICE_MISMATCH` veya null).
  Stream<String?> get sessionExpired => _sessionExpired.stream;

  Completer<bool>? _refreshing;

  // ---------------------------------------------------------------- istekler

  Future<dynamic> get(String path, {Map<String, dynamic>? query}) =>
      _send(() => _dio.get(path, queryParameters: _clean(query)));

  Future<dynamic> post(String path, {Object? body, Map<String, dynamic>? query}) =>
      _send(() => _dio.post(path, data: body, queryParameters: _clean(query)));

  Future<dynamic> put(String path, {Object? body}) => _send(() => _dio.put(path, data: body));

  Future<dynamic> delete(String path, {Object? body}) => _send(() => _dio.delete(path, data: body));

  /// multipart/form-data. [files]: alan adı → dosya.
  Future<dynamic> upload(
    String path, {
    Map<String, Object?> fields = const {},
    Map<String, UploadFile> files = const {},
    void Function(int sent, int total)? onProgress,
  }) {
    return _send(() {
      final form = FormData();
      fields.forEach((k, v) {
        if (v != null) form.fields.add(MapEntry(k, v.toString()));
      });
      files.forEach((k, f) => form.files.add(MapEntry(k, f.toMultipart())));
      return _dio.post(path, data: form, onSendProgress: onProgress);
    });
  }

  Map<String, dynamic>? _clean(Map<String, dynamic>? q) {
    if (q == null) return null;
    final m = Map<String, dynamic>.from(q)..removeWhere((_, v) => v == null || (v is String && v.isEmpty));
    return m;
  }

  Future<dynamic> _send(Future<Response<dynamic>> Function() run) async {
    try {
      final res = await run();
      return res.data;
    } on DioException catch (e) {
      throw _toApiException(e);
    }
  }

  // ------------------------------------------------------------ interceptor

  Future<void> _onRequest(RequestOptions o, RequestInterceptorHandler h) async {
    final token = await _store.readToken();
    if (token != null && token.isNotEmpty) o.headers['Authorization'] = 'Bearer $token';
    o.headers['X-Device-Id'] = await _store.deviceId();
    h.next(o);
  }

  Future<void> _onError(DioException err, ErrorInterceptorHandler h) async {
    final path = err.requestOptions.path;
    if (err.response?.statusCode != 401 || path == Api.login || path == Api.register) {
      return h.next(err);
    }
    if (path == Api.refresh || path == Api.logout) {
      if (path == Api.refresh) await _expire(null);
      return h.next(err);
    }
    final code = _codeOf(err.response?.data);
    if (code == 'SESSION_EXPIRED_NEW_LOGIN' || code == 'DEVICE_MISMATCH') {
      await _expire(code);
      return h.next(err);
    }
    if (err.requestOptions.extra['retried'] == true) return h.next(err);

    final ok = await _refreshOnce();
    if (!ok) {
      await _expire(null);
      return h.next(err);
    }
    try {
      final opts = err.requestOptions..extra['retried'] = true;
      final token = await _store.readToken();
      opts.headers['Authorization'] = 'Bearer $token';
      final res = await _dio.fetch(opts);
      return h.resolve(res);
    } on DioException catch (e) {
      return h.next(e);
    }
  }

  Future<bool> _refreshOnce() {
    final pending = _refreshing;
    if (pending != null) return pending.future;
    final c = _refreshing = Completer<bool>();
    () async {
      try {
        final token = await _store.readToken();
        if (token == null) return c.complete(false);
        final plain = Dio(BaseOptions(baseUrl: _dio.options.baseUrl, headers: {
          'Accept': 'application/json',
          'Authorization': 'Bearer $token',
          'X-Device-Id': await _store.deviceId(),
        }));
        final res = await plain.post(Api.refresh);
        final m = asMap(res.data);
        final d = asMap(m['data']);
        final newToken = asStringOrNull(m['access_token'] ?? m['token'] ?? d['access_token'] ?? d['token']);
        if (newToken == null) return c.complete(false);
        await _store.replaceToken(newToken);
        c.complete(true);
      } catch (_) {
        c.complete(false);
      } finally {
        _refreshing = null;
      }
    }();
    return c.future;
  }

  Future<void> _expire(String? code) async {
    await _store.clearToken();
    _sessionExpired.add(code);
  }

  // ------------------------------------------------------------ hata eşleme

  static String? _codeOf(Object? data) {
    if (data is Map) return asStringOrNull(data['code'] ?? data['error_code']);
    return null;
  }

  static String _messageOf(Object? data) {
    if (data is Map) {
      final m = data['message'];
      if (m is String && m.trim().isNotEmpty) return m;
      if (m is Map) return m.values.map((e) => e is List ? e.join(', ') : '$e').join(', ');
      final err = data['error'];
      if (err is String && err.trim().isNotEmpty) return err;
    }
    return '';
  }

  static Map<String, List<String>> _fieldErrorsOf(Object? data) {
    if (data is! Map || data['errors'] is! Map) return const {};
    return (data['errors'] as Map).map((k, v) => MapEntry(
          k.toString(),
          v is List ? v.map((e) => e.toString()).toList() : [v.toString()],
        ));
  }

  ApiException _toApiException(DioException e) {
    switch (e.type) {
      case DioExceptionType.connectionTimeout:
      case DioExceptionType.sendTimeout:
      case DioExceptionType.receiveTimeout:
        return const ApiException(message: 'Bağlantı zaman aşımına uğradı. Lütfen tekrar deneyin.', kind: ApiErrorKind.timeout);
      case DioExceptionType.connectionError:
        return const ApiException(message: 'İnternet bağlantısı kurulamadı.', kind: ApiErrorKind.network);
      case DioExceptionType.cancel:
        return const ApiException(message: 'İstek iptal edildi.', kind: ApiErrorKind.cancelled);
      case DioExceptionType.badResponse:
        final status = e.response?.statusCode;
        final data = e.response?.data;
        final serverMsg = _messageOf(data);
        final fallback = switch (status) {
          401 => 'Oturumunuzun süresi doldu. Lütfen tekrar giriş yapın.',
          403 => 'Bu işlem için yetkiniz yok.',
          404 => 'İstenen kayıt bulunamadı.',
          422 => 'Lütfen bilgileri kontrol edin.',
          429 => 'Çok fazla istek gönderildi. Biraz sonra tekrar deneyin.',
          _ when (status ?? 0) >= 500 => 'Sunucuda bir hata oluştu. Lütfen daha sonra tekrar deneyin.',
          _ => 'Bir hata oluştu.',
        };
        return ApiException(
          message: serverMsg.isNotEmpty && (status ?? 0) < 500 ? serverMsg : fallback,
          statusCode: status,
          code: _codeOf(data),
          fieldErrors: _fieldErrorsOf(data),
          data: data,
        );
      default:
        return ApiException(message: 'Beklenmeyen bir hata oluştu.', kind: ApiErrorKind.unknown, data: e.error);
    }
  }
}
