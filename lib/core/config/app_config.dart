/// Derleme zamanı yapılandırması.
///
/// Örnek: `flutter run -d chrome --dart-define=API_BASE_URL=http://127.0.0.1:8007`
abstract final class AppConfig {
  /// Uygulamanın görünen adı. Marka netleşince burayı değiştirin.
  static const appName = String.fromEnvironment('APP_NAME', defaultValue: 'Vardiya');
  static const appTagline = 'İş fırsatları ve vardiyalarınız tek yerde';

  static const apiBaseUrl = String.fromEnvironment(
    'API_BASE_URL',
    defaultValue: 'https://www.worknplus.com',
  );

  static const connectTimeout = Duration(seconds: 30);
  static const receiveTimeout = Duration(seconds: 30);

  static const defaultPageSize = 20;

  // Destek iletişim bilgileri: gerçek değerler ürün sahibinden alınmalı.
  static const supportPhone = String.fromEnvironment('SUPPORT_PHONE', defaultValue: '');
  static const supportEmail = String.fromEnvironment('SUPPORT_EMAIL', defaultValue: '');
  static const supportWhatsapp = String.fromEnvironment('SUPPORT_WHATSAPP', defaultValue: '');
  static const companyWebsite = String.fromEnvironment('COMPANY_WEBSITE', defaultValue: '');
}
