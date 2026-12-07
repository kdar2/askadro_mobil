/// Derleme zamanı yapılandırması.
///
/// Örnek: `flutter run -d chrome --dart-define=API_BASE_URL=http://127.0.0.1:8007`
abstract final class AppConfig {
  /// Uygulamanın görünen adı (marka: AsKadro).
  static const appName = String.fromEnvironment('APP_NAME', defaultValue: 'AsKadro');
  static const appTagline = 'Vardiyan, iş fırsatların ve kazancın tek yerde';

  static const apiBaseUrl = String.fromEnvironment(
    'API_BASE_URL',
    defaultValue: 'https://www.worknplus.com',
  );

  static const connectTimeout = Duration(seconds: 30);
  static const receiveTimeout = Duration(seconds: 30);

  static const defaultPageSize = 20;

  // Destek iletişim bilgileri: gerçek değerler ürün sahibinden alınmalı.
  static const supportPhone = String.fromEnvironment('SUPPORT_PHONE', defaultValue: '');
  static const supportEmail = String.fromEnvironment('SUPPORT_EMAIL', defaultValue: 'demirtassistem@gmail.com');
  static const supportWhatsapp = String.fromEnvironment('SUPPORT_WHATSAPP', defaultValue: '');
  /// Veri sorumlusu ve gizlilik politikası (Play Console'daki URL ile aynı).
  static const dataController = 'Demirtaş Sistem';
  static const privacyPolicyUrl = 'https://kdar2.github.io/askadro-gizlilik/';

  static const companyWebsite = String.fromEnvironment('COMPANY_WEBSITE', defaultValue: '');
}
