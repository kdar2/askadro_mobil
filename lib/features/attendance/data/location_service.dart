import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:geolocator/geolocator.dart';

/// Konum alınamama nedeni.
enum LocationFailure { serviceDisabled, denied, deniedForever, timeout, unavailable }

/// Konum isteğinin sonucu: ya konum ya neden.
class LocationOutcome {
  const LocationOutcome.ok(Position this.position) : failure = null;
  const LocationOutcome.failed(LocationFailure this.failure) : position = null;

  final Position? position;
  final LocationFailure? failure;

  bool get ok => position != null;
}

/// İzin ister ve tek seferlik konum alır (yüksek doğruluk, 15 sn zaman aşımı).
///
/// Mesafe kontrolü istemcide yapılmaz; yalnızca enlem/boylam gönderilir,
/// yarıçap kararını sunucu verir (`LOCATION_REQUIRED` / `LOCATION_TOO_FAR`).
abstract final class AttendanceLocation {
  static const timeout = Duration(seconds: 15);

  static Future<LocationOutcome> current() async {
    try {
      // Web'de servis kontrolü anlamlı değil (tarayıcı izin isteğiyle birleşik).
      if (!kIsWeb && !await Geolocator.isLocationServiceEnabled()) {
        return const LocationOutcome.failed(LocationFailure.serviceDisabled);
      }
      var permission = await Geolocator.checkPermission();
      if (permission == LocationPermission.denied) {
        permission = await Geolocator.requestPermission();
      }
      if (permission == LocationPermission.deniedForever) {
        return const LocationOutcome.failed(LocationFailure.deniedForever);
      }
      if (permission == LocationPermission.denied || permission == LocationPermission.unableToDetermine) {
        return const LocationOutcome.failed(LocationFailure.denied);
      }
      final pos = await Geolocator.getCurrentPosition(
        locationSettings: const LocationSettings(accuracy: LocationAccuracy.high, timeLimit: timeout),
      ).timeout(timeout + const Duration(seconds: 2));
      return LocationOutcome.ok(pos);
    } on TimeoutException {
      return const LocationOutcome.failed(LocationFailure.timeout);
    } on LocationServiceDisabledException {
      return const LocationOutcome.failed(LocationFailure.serviceDisabled);
    } on PermissionDeniedException {
      return const LocationOutcome.failed(LocationFailure.denied);
    } catch (_) {
      return const LocationOutcome.failed(LocationFailure.unavailable);
    }
  }

  /// Kullanıcıya gösterilecek açıklama.
  static String message(LocationFailure f) {
    if (kIsWeb) {
      return switch (f) {
        LocationFailure.denied || LocationFailure.deniedForever =>
          'Tarayıcınız konum iznini engelledi. Adres çubuğundaki kilit veya konum simgesinden bu site için konuma izin verip tekrar deneyin.',
        LocationFailure.serviceDisabled =>
          'Cihazınızın konum servisi kapalı görünüyor. Konumu açıp tekrar deneyin.',
        LocationFailure.timeout => 'Konum 15 saniye içinde alınamadı. Açık alana geçip tekrar deneyin.',
        LocationFailure.unavailable =>
          'Konum alınamadı. Tarayıcınız konumu desteklemiyor olabilir; konum yalnızca güvenli (HTTPS) bağlantıda çalışır.',
      };
    }
    return switch (f) {
      LocationFailure.serviceDisabled => 'Konum servisi kapalı. Giriş/çıkış için konum servisini açın.',
      LocationFailure.denied => 'Konum izni reddedildi. Giriş/çıkış için konum izni gereklidir.',
      LocationFailure.deniedForever => 'Konum izni kalıcı olarak reddedilmiş. Uygulama ayarlarından konum iznini verin.',
      LocationFailure.timeout => 'Konum 15 saniye içinde alınamadı. Açık alana geçip tekrar deneyin.',
      LocationFailure.unavailable => 'Konum alınamadı. Lütfen tekrar deneyin.',
    };
  }

  /// Mobilde ilgili ayar sayfası (web'de yok).
  static ({String label, Future<bool> Function() open})? settingsAction(LocationFailure f) {
    if (kIsWeb) return null;
    return switch (f) {
      LocationFailure.serviceDisabled => (label: 'Konumu Aç', open: Geolocator.openLocationSettings),
      LocationFailure.denied || LocationFailure.deniedForever => (label: 'Ayarlara Git', open: Geolocator.openAppSettings),
      _ => null,
    };
  }
}
