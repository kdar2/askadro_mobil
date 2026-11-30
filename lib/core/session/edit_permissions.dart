import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../network/api_endpoints.dart';
import '../network/json.dart';
import '../providers.dart';

/// Bir belge tipi için izinler.
class DocumentPermission {
  const DocumentPermission({this.canView = false, this.canUpload = false, this.canDelete = false});
  final bool canView;
  final bool canUpload;
  final bool canDelete;

  factory DocumentPermission.fromJson(Json j) => DocumentPermission(
        canView: asBool(j['can_view']),
        canUpload: asBool(j['can_upload']),
        canDelete: asBool(j['can_delete']),
      );
}

/// `GET /api/v2/worker/edit-permissions` → alan düzeyi görme/düzenleme izinleri.
///
/// Panelde "Personel Düzenle → Mobil İzinler" sekmesiyle yönetilir.
/// Hata durumunda [EditPermissions.readOnly] kullanılır: bölümler görünür,
/// hiçbir alan düzenlenemez, belge ve finans izinleri kapalı.
class EditPermissions {
  const EditPermissions({
    required this.view,
    required this.edit,
    required this.documents,
    required this.stats,
  });

  /// `can_view_personal_info`, `can_view_contact_info`, `can_view_education_info`,
  /// `can_view_bank_info`, `can_view_physical_info`, `can_view_availability`
  /// (yoksa true).
  final Map<String, bool> view;

  /// `can_edit_name`, `can_edit_surname`, `can_edit_id_number`, `can_edit_birth_date`,
  /// `can_edit_birth_place`, `can_edit_gender`, `can_edit_phone`, `can_edit_phone2`,
  /// `can_edit_email`, `can_edit_address`, `can_edit_neighborhood`,
  /// `can_edit_bank_info`, `can_edit_physical_info`, `can_edit_availability`,
  /// `can_edit_education_level`, `can_edit_language1` (yoksa false).
  final Map<String, bool> edit;

  /// Belge tipi anahtarı → izin. Tipler: id, residence, criminal_record,
  /// health_report, hygiene, isa, sgk, contract, kvkk, additional.
  final Map<String, DocumentPermission> documents;

  /// `can_view_worked_hours`, `can_view_extra_hours`, `can_view_monthly_count`,
  /// `can_view_accounting` (yoksa false). Panelde "Personel Erişim Ayarları".
  final Map<String, bool> stats;

  static const viewKeys = [
    'can_view_personal_info',
    'can_view_contact_info',
    'can_view_education_info',
    'can_view_bank_info',
    'can_view_physical_info',
    'can_view_availability',
  ];

  static const editKeys = [
    'can_edit_name',
    'can_edit_surname',
    'can_edit_id_number',
    'can_edit_birth_date',
    'can_edit_birth_place',
    'can_edit_gender',
    'can_edit_phone',
    'can_edit_phone2',
    'can_edit_email',
    'can_edit_address',
    'can_edit_neighborhood',
    'can_edit_bank_info',
    'can_edit_physical_info',
    'can_edit_availability',
    'can_edit_education_level',
    'can_edit_language1',
  ];

  static const statKeys = [
    'can_view_worked_hours',
    'can_view_extra_hours',
    'can_view_monthly_count',
    'can_view_accounting',
  ];

  static final readOnly = EditPermissions(
    view: {for (final k in viewKeys) k: true},
    edit: {for (final k in editKeys) k: false},
    documents: const {},
    stats: {for (final k in statKeys) k: false},
  );

  /// Onay bekleyen kullanıcı tüm alanları düzenleyebilir (eski uygulama kuralı).
  static final pendingWorker = EditPermissions(
    view: {for (final k in viewKeys) k: true},
    edit: {for (final k in editKeys) k: true},
    documents: const {},
    stats: {for (final k in statKeys) k: false},
  );

  bool canView(String key) => view[key] ?? true;
  bool canEdit(String key) => edit[key] ?? false;
  bool stat(String key) => stats[key] ?? false;

  /// `<tip>` ve `<tip>_file` aynı izne gider.
  DocumentPermission document(String type) {
    final k = type.endsWith('_file') ? type.substring(0, type.length - 5) : type;
    return documents[k] ?? const DocumentPermission();
  }

  factory EditPermissions.fromResponse(Object? body) {
    final root = asMap(body);
    final p = asMap(root['permissions'] ?? unwrapMap(body)['permissions']);
    final profile = asMap(p['profile']);
    final docs = asMap(p['documents']);
    final v = asMap(p['view']);
    return EditPermissions(
      view: {for (final k in viewKeys) k: asBool(profile[k], true)},
      edit: {for (final k in editKeys) k: asBool(profile[k])},
      documents: docs.map((k, val) => MapEntry(k, DocumentPermission.fromJson(asMap(val)))),
      stats: {for (final k in statKeys) k: asBool(v[k])},
    );
  }
}

/// Onaylı kullanıcıda sunucudan, onaysız kullanıcıda [EditPermissions.pendingWorker].
/// Yenilemek için: `ref.invalidate(editPermissionsProvider)`.
final editPermissionsProvider = FutureProvider<EditPermissions>((ref) async {
  final session = ref.watch(sessionProvider);
  if (!session.isAuthenticated) return EditPermissions.readOnly;
  if (!session.isApproved) return EditPermissions.pendingWorker;
  try {
    final body = await ref.read(apiClientProvider).get(Api.editPermissions);
    return EditPermissions.fromResponse(body);
  } catch (_) {
    return EditPermissions.readOnly;
  }
});
