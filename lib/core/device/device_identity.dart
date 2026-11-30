import 'package:device_info_plus/device_info_plus.dart';
import 'package:flutter/foundation.dart';
import 'package:package_info_plus/package_info_plus.dart';

/// Giriş isteğine eklenen cihaz bilgileri (`device_name`, `device_model`,
/// `os_version`, `app_version`). Hepsi opsiyonel; hata olursa boş kalır.
class DeviceIdentity {
  const DeviceIdentity({this.name, this.model, this.osVersion, this.appVersion, required this.platform});

  final String? name;
  final String? model;
  final String? osVersion;
  final String? appVersion;

  /// `android`, `ios` veya `web` (FCM `device_type` için).
  final String platform;

  Map<String, String> toLoginFields() => {
        'device_name': ?name,
        'device_model': ?model,
        'os_version': ?osVersion,
        'app_version': ?appVersion,
      };

  static Future<DeviceIdentity> load() async {
    String? appVersion;
    try {
      appVersion = (await PackageInfo.fromPlatform()).version;
    } catch (_) {}
    final plugin = DeviceInfoPlugin();
    try {
      if (kIsWeb) {
        final w = await plugin.webBrowserInfo;
        return DeviceIdentity(
          name: w.browserName.name,
          model: w.platform,
          osVersion: 'Web',
          appVersion: appVersion,
          platform: 'web',
        );
      }
      switch (defaultTargetPlatform) {
        case TargetPlatform.android:
          final a = await plugin.androidInfo;
          return DeviceIdentity(
            name: a.device,
            model: '${a.manufacturer} ${a.model}',
            osVersion: 'Android ${a.version.release}',
            appVersion: appVersion,
            platform: 'android',
          );
        case TargetPlatform.iOS:
          final i = await plugin.iosInfo;
          return DeviceIdentity(
            name: i.name,
            model: i.utsname.machine,
            osVersion: 'iOS ${i.systemVersion}',
            appVersion: appVersion,
            platform: 'ios',
          );
        default:
          return DeviceIdentity(appVersion: appVersion, platform: defaultTargetPlatform.name);
      }
    } catch (_) {
      return DeviceIdentity(appVersion: appVersion, platform: kIsWeb ? 'web' : defaultTargetPlatform.name);
    }
  }
}
