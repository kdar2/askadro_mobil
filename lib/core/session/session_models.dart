import '../network/json.dart';

/// `GET /api/approval-status` → `permissions`: modül düzeyi erişim.
class ModulePermissions {
  const ModulePermissions({
    required this.canViewJobs,
    required this.canApplyJobs,
    required this.canViewApplications,
    required this.canViewProfile,
    required this.canEditProfile,
    required this.canViewNotifications,
    required this.canViewShifts,
    required this.canViewPayments,
  });

  final bool canViewJobs;
  final bool canApplyJobs;
  final bool canViewApplications;
  final bool canViewProfile;
  final bool canEditProfile;
  final bool canViewNotifications;
  final bool canViewShifts;
  final bool canViewPayments;

  /// Onay bekleyen kullanıcı için güvenli varsayılan.
  static const pending = ModulePermissions(
    canViewJobs: true,
    canApplyJobs: false,
    canViewApplications: false,
    canViewProfile: true,
    canEditProfile: false,
    canViewNotifications: false,
    canViewShifts: false,
    canViewPayments: false,
  );

  static const full = ModulePermissions(
    canViewJobs: true,
    canApplyJobs: true,
    canViewApplications: true,
    canViewProfile: true,
    canEditProfile: true,
    canViewNotifications: true,
    canViewShifts: true,
    canViewPayments: true,
  );

  factory ModulePermissions.fromJson(Json j) => ModulePermissions(
        canViewJobs: asBool(j['can_view_jobs'], true),
        canApplyJobs: asBool(j['can_apply_jobs']),
        canViewApplications: asBool(j['can_view_applications']),
        canViewProfile: asBool(j['can_view_profile'], true),
        canEditProfile: asBool(j['can_edit_profile']),
        canViewNotifications: asBool(j['can_view_notifications']),
        canViewShifts: asBool(j['can_view_shifts']),
        canViewPayments: asBool(j['can_view_payments']),
      );
}

/// `GET /api/approval-status` yanıtı.
///
/// `mobileApproved`: 0 = bekliyor, 1 = onaylı, 2 = reddedildi.
class ApprovalStatus {
  const ApprovalStatus({
    required this.mobileApproved,
    required this.label,
    required this.isApproved,
    required this.isPending,
    required this.message,
    required this.permissions,
  });

  final int mobileApproved;
  final String label;
  final bool isApproved;
  final bool isPending;
  final String message;
  final ModulePermissions permissions;

  bool get isRejected => mobileApproved == 2;

  static const pendingDefault = ApprovalStatus(
    mobileApproved: 0,
    label: 'Onay Bekliyor',
    isApproved: false,
    isPending: true,
    message: '',
    permissions: ModulePermissions.pending,
  );

  factory ApprovalStatus.fromResponse(Object? body) {
    final j = unwrapMap(body);
    final approved = asBool(j['is_approved'], asInt(j['mobile_approved']) == 1);
    return ApprovalStatus(
      mobileApproved: asInt(j['mobile_approved'], approved ? 1 : 0),
      label: asString(j['mobile_approved_label'], approved ? 'Onaylandı' : 'Onay Bekliyor'),
      isApproved: approved,
      isPending: asBool(j['is_pending'], !approved),
      message: asString(j['message']),
      permissions: j['permissions'] is Map
          ? ModulePermissions.fromJson(asMap(j['permissions']))
          : (approved ? ModulePermissions.full : ModulePermissions.pending),
    );
  }
}

enum SessionStatus { unknown, guest, authenticated }

class SessionState {
  const SessionState({required this.status, this.approval, this.expiredCode});

  final SessionStatus status;

  /// Giriş yapılmış ama henüz yüklenmemişse null.
  final ApprovalStatus? approval;

  /// Oturum sunucu tarafından sonlandırıldıysa sebep kodu (bir kez gösterilir).
  final String? expiredCode;

  static const unknown = SessionState(status: SessionStatus.unknown);
  static const guest = SessionState(status: SessionStatus.guest);

  bool get isUnknown => status == SessionStatus.unknown;
  bool get isGuest => status == SessionStatus.guest;
  bool get isAuthenticated => status == SessionStatus.authenticated;
  bool get isApproved => isAuthenticated && (approval?.isApproved ?? false);

  /// Giriş yapmış ama onaylanmamış (bekleyen veya reddedilmiş).
  bool get isPendingWorker => isAuthenticated && !(approval?.isApproved ?? false);

  ModulePermissions get permissions => approval?.permissions ?? ModulePermissions.pending;

  SessionState copyWith({SessionStatus? status, ApprovalStatus? approval, String? expiredCode, bool clearExpired = false}) =>
      SessionState(
        status: status ?? this.status,
        approval: approval ?? this.approval,
        expiredCode: clearExpired ? null : (expiredCode ?? this.expiredCode),
      );
}

/// Kayıt isteği.
class RegisterRequest {
  const RegisterRequest({
    required this.name,
    required this.surname,
    required this.email,
    required this.phone,
    required this.password,
  });

  final String name;
  final String surname;
  final String email;

  /// 10 hane, başında 0 olmadan: `5XXXXXXXXX`.
  final String phone;
  final String password;

  Json toJson() => {
        'name': name.trim(),
        'surname': surname.trim(),
        'email': email.trim(),
        'phone': phone,
        'password': password,
        'password_confirmation': password,
      };
}
