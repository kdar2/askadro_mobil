import 'package:flutter/material.dart';

/// Uygulamanın tek renk kaynağı.
///
/// Paleti değiştirmek için yalnızca bu dosyayı düzenleyin; ekranlarda sabit
/// hex renk kullanılmaz, her şey buradaki rollere bağlanır.
abstract final class AppColors {
  // Marka
  static const primary = Color(0xFF0F766E); // petrol yeşili
  static const primaryDark = Color(0xFF0B4F4A);
  static const primaryLight = Color(0xFF14B8A6);
  static const secondary = Color(0xFF0369A1); // derin mavi
  static const accent = Color(0xFFF59E0B); // amber

  // Durum renkleri (accent ve warning bilinçli olarak ayrı)
  static const success = Color(0xFF16A34A);
  static const warning = Color(0xFFEA580C);
  static const error = Color(0xFFDC2626);
  static const info = Color(0xFF0284C7);
  static const neutral = Color(0xFF64748B);

  // Açık tema
  static const background = Color(0xFFF4F7F7);
  static const surface = Color(0xFFFFFFFF);
  static const border = Color(0xFFE1E8E8);
  static const textPrimary = Color(0xFF0F1C1F);
  static const textSecondary = Color(0xFF5B6B70);
  static const textDisabled = Color(0xFFA3B1B4);

  // Koyu tema
  static const darkBackground = Color(0xFF0A1214);
  static const darkSurface = Color(0xFF111B1E);
  static const darkCard = Color(0xFF172529);
  static const darkBorder = Color(0xFF243538);
  static const darkTextPrimary = Color(0xFFE6EEF0);
  static const darkTextSecondary = Color(0xFF93A5AA);
  static const darkTextDisabled = Color(0xFF5B6B70);

  /// Başlık bantları, ana butonlar ve marka yüzeyleri için.
  static const brandGradient = LinearGradient(
    begin: Alignment.topLeft,
    end: Alignment.bottomRight,
    colors: [primaryDark, primary, primaryLight],
  );

  /// Vurgu (amber) gradyanı: avans, uyarı kartları vb.
  static const accentGradient = LinearGradient(
    begin: Alignment.topLeft,
    end: Alignment.bottomRight,
    colors: [Color(0xFFF59E0B), Color(0xFFEA580C)],
  );
}
