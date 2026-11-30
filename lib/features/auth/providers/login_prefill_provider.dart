import 'package:flutter_riverpod/flutter_riverpod.dart';

/// Giriş ekranına bir sonraki açılışta ön doldurulacak kimlik.
///
/// Kayıt ekranındaki "hesap zaten var" kartı (telefon) ve şifre sıfırlama
/// akışı (e-posta) burayı doldurur; giriş ekranı açılınca okur ve temizler.
class LoginPrefill extends Notifier<String?> {
  @override
  String? build() => null;

  void set(String? identifier) => state = identifier;

  void clear() => state = null;
}

final loginPrefillProvider = NotifierProvider<LoginPrefill, String?>(LoginPrefill.new);
