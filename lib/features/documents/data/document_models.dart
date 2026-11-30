import '../../../core/network/json.dart';

/// Bilinen evrak tipleri için yedek Türkçe adlar (sunucu `name` göndermezse).
const documentTypeNames = <String, String>{
  'id': 'Kimlik Fotokopisi',
  'residence': 'İkametgâh Belgesi',
  'criminal_record': 'Adli Sicil Kaydı',
  'health_report': 'Sağlık Raporu',
  'hygiene': 'Hijyen Belgesi',
  'isa': 'İSG Belgesi',
  'sgk': 'SGK Giriş Bildirgesi',
  'contract': 'Sözleşme',
  'kvkk': 'KVKK Metni',
  'additional': 'Ek Dosyalar',
};

/// Zorunlu evrak yuvası (`documents.<tip>`).
///
/// İzin alanları yanıtta yoksa `null` (o zaman yalnızca
/// `editPermissionsProvider` belirler).
class DocumentSlot {
  const DocumentSlot({
    required this.type,
    required this.name,
    required this.uploaded,
    required this.url,
    required this.canView,
    required this.canUpload,
    required this.canDelete,
    required this.canUpdate,
    required this.date,
    required this.expired,
  });

  /// Yükleme URL'inde kullanılan tip kodu (ör. `criminal_record`).
  final String type;
  final String name;
  final bool uploaded;
  final String? url;
  final bool? canView;
  final bool? canUpload;
  final bool? canDelete;
  final bool? canUpdate;

  /// Belge tarihi (ör. adli sicil kayıt tarihi), varsa.
  final DateTime? date;

  /// Sunucu süresinin dolduğunu bildiriyorsa true.
  final bool expired;

  factory DocumentSlot.fromJson(String type, Json j) {
    final url = asStringOrNull(j['url'] ?? j['file_url']);
    return DocumentSlot(
      type: type,
      name: asStringOrNull(j['name'] ?? j['label']) ?? documentTypeNames[type] ?? type,
      uploaded: asBool(j['uploaded'], url != null),
      url: url,
      canView: _optBool(j['can_view']),
      canUpload: _optBool(j['can_upload']),
      canDelete: _optBool(j['can_delete']),
      canUpdate: _optBool(j['can_update']),
      // DOĞRULANMADI: tarih/süre alan adları. Panelde yalnız adli sicilde
      // `criminal_record_date` ve `is_criminal_record_date_expired` var.
      date: asDate(j['date'] ?? j['criminal_record_date'] ?? j['document_date'] ?? j['expires_at']),
      expired: asBool(j['expired'] ?? j['is_expired'] ?? j['is_criminal_record_date_expired']),
    );
  }
}

/// Ek dosya (`additional_files[]`).
class AdditionalFile {
  const AdditionalFile({
    required this.id,
    required this.name,
    required this.url,
    required this.createdAt,
    required this.createdAtRaw,
    required this.canView,
    required this.canDelete,
  });

  final int id;
  final String name;
  final String? url;
  final DateTime? createdAt;
  final String createdAtRaw;
  final bool? canView;
  final bool? canDelete;

  factory AdditionalFile.fromJson(Json j) {
    final url = asStringOrNull(j['url']);
    return AdditionalFile(
      id: asInt(j['id']),
      name: asStringOrNull(j['original_name'] ?? j['name']) ?? (url == null ? 'Dosya' : Uri.parse(url).pathSegments.lastOrNull ?? 'Dosya'),
      url: url,
      createdAt: asDate(j['created_at']),
      createdAtRaw: asString(j['created_at']),
      canView: _optBool(j['can_view']),
      canDelete: _optBool(j['can_delete']),
    );
  }
}

/// `GET /api/v2/worker/documents`.
class DocumentsData {
  const DocumentsData({required this.slots, required this.additional, required this.additionalSlot});

  final List<DocumentSlot> slots;
  final List<AdditionalFile> additional;

  /// `documents.additional` geldiyse (ek dosya izinleri için).
  final DocumentSlot? additionalSlot;

  factory DocumentsData.fromResponse(Object? body) {
    final root = asMap(body);
    final d = unwrapMap(body);
    final docs = asMap(root['documents'] ?? d['documents']);
    final slots = <DocumentSlot>[];
    DocumentSlot? additional;
    docs.forEach((k, v) {
      if (v is! Map) return;
      final slot = DocumentSlot.fromJson(k, asMap(v));
      if (k == 'additional' || k == 'additional_files') {
        additional = slot;
      } else {
        slots.add(slot);
      }
    });
    final files = asMapList(root['additional_files'] ?? d['additional_files'])
        .map(AdditionalFile.fromJson)
        .where((f) => f.id != 0)
        .toList();
    return DocumentsData(slots: slots, additional: files, additionalSlot: additional);
  }
}

bool? _optBool(Object? v) => v == null ? null : asBool(v);
