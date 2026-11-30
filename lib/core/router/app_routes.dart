/// Tüm rota yolları. Ekranlarda `context.go(AppRoutes.x)` / `context.push(...)`.
abstract final class AppRoutes {
  static const splash = '/splash';

  // Herkese açık
  static const login = '/login';
  static const register = '/register';
  static const forgotPassword = '/forgot-password';
  static const jobs = '/jobs';
  static String jobDetail(int id) => '/jobs/$id';
  static const support = '/support';
  static const about = '/about';
  static const profile = '/profile'; // misafire giriş çağrısı gösterir

  // Giriş gerekli
  static const myApplications = '/my-applications';
  static const applicationForm = '/application';
  static const notifications = '/notifications';
  static const settings = '/settings';
  static const changePassword = '/settings/password';
  static const notificationSettings = '/settings/notifications';
  static const profilePersonal = '/profile/personal';
  static const profileContact = '/profile/contact';
  static const profileEducation = '/profile/education';

  // Onaylı çalışan gerekli
  static const dashboard = '/dashboard';
  /// Opsiyonel: `?job=<id>&mode=in|out` (dashboard'daki iş kartından).
  static const qr = '/qr';
  static const documents = '/documents';
  /// `?url=<belge url>&title=<başlık>`
  static const documentViewer = '/documents/view';
  static const workInfo = '/profile/work-info';
  static const advance = '/advance';
  static const finance = '/finance';

  static const publicPaths = {splash, login, register, forgotPassword, jobs, support, about, profile};
  static const approvedPaths = {dashboard, qr, documents, documentViewer, workInfo, advance, finance};

  static bool isPublic(String path) => publicPaths.contains(path) || path.startsWith('$jobs/');
  static bool needsApproval(String path) => approvedPaths.contains(path);
}
