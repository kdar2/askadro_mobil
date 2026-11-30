/// Backend uç noktaları.
///
/// Kaynak: eski uygulamanın gerçekte kullandığı uçlar (bkz.
/// plusvardiya/docs/donusum-notlari). `{id}` gibi yer tutucular için
/// yardımcı fonksiyonları kullanın.
abstract final class Api {
  // Kimlik
  static const login = '/api/login';
  static const register = '/api/register';
  static const logout = '/api/logout';
  static const refresh = '/api/refresh';
  static const approvalStatus = '/api/approval-status';
  static const passwordSendCode = '/api/password/send-code';
  static const passwordCheckCode = '/api/password/check-code';
  static const passwordReset = '/api/password/reset';
  static const changePassword = '/api/v2/worker/change-password';
  static const deleteAccount = '/api/account';

  // Başvuru (onaysız kullanıcı)
  static const applicationFormData = '/api/application/form-data';
  static String applicationDistricts(int cityId) => '/api/application/districts/$cityId';
  static const applicationStore = '/api/application/store';
  static const applicationMe = '/api/application/me';
  static const completionStatus = '/api/profile/completion-status';

  // Dashboard / vardiyalar
  static const dashboard = '/api/v2/dashboard';
  static const workerJobs = '/api/v2/worker/jobs';
  /// Vardiya kabul/ret: body `{id, status}`; 1 = kabul, 0 = ret.
  static const changeJobStatus = '/api/v2/change-status-demand';

  // İş ilanları (herkese açık)
  static const jobListings = '/api/jobs';
  static String jobDetail(int id) => '/api/jobs/$id';
  static const jobFilters = '/api/jobs/filters';

  // İlan başvuruları
  static const myJobApplications = '/api/v2/worker/job-applications';
  static String applyToJob(int jobId) => '/api/v2/worker/job-applications/$jobId';
  static String jobApplication(int id) => '/api/v2/worker/job-applications/$id';

  // Profil
  static const profile = '/api/v2/worker/profile';
  static const profilePhoto = '/api/v2/worker/profile/photo';
  static const profileCompletion = '/api/v2/worker/profile/completion';
  static const profileFormOptions = '/api/v2/worker/profile/form-options';
  static const profilePersonal = '/api/v2/worker/profile/personal';
  static const profileContact = '/api/v2/worker/profile/contact';
  static const profileEducation = '/api/v2/worker/profile/education';
  static const profileDistricts = '/api/v2/worker/profile/districts';
  static const bankInfo = '/api/v2/worker/bank-info';
  static const availability = '/api/v2/worker/availability';
  static const editPermissions = '/api/v2/worker/edit-permissions';

  // Evrak
  static const documents = '/api/v2/worker/documents';
  static const additionalDocuments = '/api/v2/worker/documents/additional';

  // Finans
  static const monthlySummary = '/api/v2/worker/monthly-summary';
  static const payments = '/api/v2/worker/payments';

  // Avans
  static const advanceStatus = '/api/v2/worker/advance/status';
  static const advanceFormInfo = '/api/v2/worker/advance/form-info';
  static const advanceSubmit = '/api/v2/worker/advance/submit';
  static const advanceHistory = '/api/v2/worker/advance/history';

  // QR giriş/çıkış
  static const qrValidate = '/api/v2/worker/qr/validate';
  static const qrCheckIn = '/api/v2/worker/qr/check-in';
  static const qrCheckOut = '/api/v2/worker/qr/check-out';
  static const qrTodayStatus = '/api/v2/worker/qr/today-status';

  // Yardımcı
  static const cities = '/api/cities';
  static const districts = '/api/cities/districts';

  // Bildirimler
  static const deviceToken = '/api/v2/worker/device-token';
  static const notifications = '/api/v2/worker/notifications';
  static String markNotificationRead(int id) => '/api/v2/worker/notifications/$id/read';
  static const markAllNotificationsRead = '/api/v2/worker/notifications/read-all';
}
