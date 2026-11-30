import 'formatters.dart';

/// Form doğrulayıcıları. `TextFormField(validator: V.required('Ad'))` gibi kullanın.
/// Hepsi trim edilmiş değere bakar (yalnızca boşluk = boş).
abstract final class V {
  static String? Function(String?) required(String field) =>
      (v) => (v == null || v.trim().isEmpty) ? '$field zorunludur' : null;

  static String? Function(String?) minLength(int n, String field) =>
      (v) => (v ?? '').trim().length < n ? '$field en az $n karakter olmalı' : null;

  static String? email(String? v, {bool required = true}) {
    final s = (v ?? '').trim();
    if (s.isEmpty) return required ? 'E-posta zorunludur' : null;
    final ok = RegExp(r'^[\w.+\-]+@[\w\-]+(\.[\w\-]+)+$').hasMatch(s);
    return ok ? null : 'Geçerli bir e-posta adresi girin';
  }

  /// Maske uygulanmış veya ham Türkiye cep telefonu (10 hane, 5 ile başlar).
  static String? trMobile(String? v, {bool required = true}) {
    final d = TrPhoneInputFormatter.digits(v ?? '');
    if (d.isEmpty) return required ? 'Cep telefonu zorunludur' : null;
    if (d.length != 10 || !d.startsWith('5')) return 'Geçerli bir cep telefonu girin (5XX XXX XX XX)';
    return null;
  }

  static String? password(String? v) {
    final s = v ?? '';
    if (s.isEmpty) return 'Şifre zorunludur';
    if (s.length < 6) return 'Şifre en az 6 karakter olmalı';
    return null;
  }

  static String? Function(String?) confirm(String Function() other) =>
      (v) => (v ?? '').isEmpty ? 'Şifre tekrarı zorunludur' : (v != other() ? 'Şifreler eşleşmiyor' : null);

  /// T.C. Kimlik No algoritma kontrolü.
  static String? tcKimlik(String? v, {bool required = true}) {
    final s = (v ?? '').trim();
    if (s.isEmpty) return required ? 'T.C. Kimlik No zorunludur' : null;
    if (!isValidTc(s)) return 'Geçerli bir T.C. Kimlik No girin';
    return null;
  }

  static bool isValidTc(String s) {
    if (!RegExp(r'^[1-9]\d{10}$').hasMatch(s)) return false;
    final d = s.split('').map(int.parse).toList();
    final odd = d[0] + d[2] + d[4] + d[6] + d[8];
    final even = d[1] + d[3] + d[5] + d[7];
    final d10 = ((odd * 7) - even) % 10;
    if ((d10 + 10) % 10 != d[9]) return false;
    final sum10 = d.sublist(0, 10).reduce((a, b) => a + b);
    return sum10 % 10 == d[10];
  }

  /// TR IBAN (26 karakter, mod-97). Boşluklar yok sayılır.
  static String? iban(String? v, {bool required = false}) {
    final s = (v ?? '').replaceAll(' ', '').toUpperCase();
    if (s.isEmpty) return required ? 'IBAN zorunludur' : null;
    if (!RegExp(r'^TR\d{24}$').hasMatch(s)) return 'IBAN "TR" ile başlamalı ve 26 karakter olmalı';
    final rearranged = s.substring(4) + s.substring(0, 4);
    final numeric = rearranged.split('').map((c) {
      final code = c.codeUnitAt(0);
      return code >= 65 ? (code - 55).toString() : c;
    }).join();
    var rem = 0;
    for (final ch in numeric.split('')) {
      rem = (rem * 10 + int.parse(ch)) % 97;
    }
    return rem == 1 ? null : 'Geçerli bir IBAN girin';
  }
}
