import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:package_info_plus/package_info_plus.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'device/device_identity.dart';
import 'network/api_client.dart';
import 'session/session_controller.dart';
import 'session/session_models.dart';
import 'storage/secure_store.dart';

/// Çekirdek sağlayıcılar. Özellik kodu bunları import eder:
/// `import 'package:vardiya_app/core/providers.dart';`
final secureStoreProvider = Provider<SecureStore>((ref) => SecureStore());

final apiClientProvider = Provider<ApiClient>((ref) => ApiClient(ref.watch(secureStoreProvider)));

final deviceIdentityProvider = FutureProvider<DeviceIdentity>((ref) => DeviceIdentity.load());

final sessionProvider = NotifierProvider<SessionController, SessionState>(SessionController.new);

/// Uygulama sürümü: `1.2.3 (45)`. Okunamazsa boş.
final appVersionProvider = FutureProvider<String>((ref) async {
  try {
    final info = await PackageInfo.fromPlatform();
    final build = info.buildNumber.trim();
    return build.isEmpty || build == info.version ? info.version : '${info.version} ($build)';
  } catch (_) {
    return '';
  }
});

/// main() içinde override edilir.
final sharedPreferencesProvider = Provider<SharedPreferences>(
  (ref) => throw UnimplementedError('sharedPreferencesProvider main() içinde override edilmeli'),
);

/// Tema tercihi (Ayarlar ekranından değiştirilir), cihazda saklanır.
class ThemeModeController extends Notifier<ThemeMode> {
  static const _key = 'theme_mode';

  @override
  ThemeMode build() {
    final v = ref.watch(sharedPreferencesProvider).getString(_key);
    return ThemeMode.values.firstWhere((m) => m.name == v, orElse: () => ThemeMode.system);
  }

  Future<void> set(ThemeMode mode) async {
    state = mode;
    await ref.read(sharedPreferencesProvider).setString(_key, mode.name);
  }
}

final themeModeProvider = NotifierProvider<ThemeModeController, ThemeMode>(ThemeModeController.new);
