import '../../../core/network/json.dart';

/// Avans talebi (`pending_request` ve geçmiş listesi öğesi).
class AdvanceRequest {
  const AdvanceRequest({
    required this.id,
    required this.amount,
    required this.reason,
    required this.status,
    required this.statusLabel,
    required this.adminNote,
    required this.rejectReason,
    required this.createdAt,
    required this.updatedAt,
  });

  final int id;

  /// 0 = girilmemiş.
  final double amount;
  final String reason;

  /// Ham durum (küçük harfe çevrilmiş değil).
  final String status;
  final String? statusLabel;
  final String? adminNote;
  final String? rejectReason;
  final DateTime? createdAt;
  final DateTime? updatedAt;

  /// Etiket: `status_label` > `status_text` > ham durum.
  String get label => statusLabel ?? (status.isEmpty ? 'Beklemede' : status);

  bool get isPendingWorker => isPendingWorkerStatus(status);

  static bool isPendingWorkerStatus(String raw) {
    final s = raw.toLowerCase();
    return s.contains('pending_worker') || s.contains('pendingworker') || s.contains('pending-worker');
  }

  factory AdvanceRequest.fromJson(Json j) => AdvanceRequest(
        id: asInt(j['id']),
        amount: asDouble(j['amount']),
        reason: asString(j['reason']).trim(),
        status: asString(j['status'], 'pending').trim(),
        statusLabel: asStringOrNull(j['status_label']) ?? asStringOrNull(j['status_text']),
        adminNote: asStringOrNull(j['admin_note']),
        rejectReason: asStringOrNull(j['reject_reason']),
        createdAt: asDate(j['created_at']),
        updatedAt: asDate(j['updated_at']),
      );
}

/// `GET /api/v2/worker/advance/status`.
class AdvanceStatus {
  const AdvanceStatus({required this.canRequest, required this.message, required this.pending});

  final bool canRequest;
  final String message;
  final AdvanceRequest? pending;

  factory AdvanceStatus.fromResponse(Object? body) {
    final j = unwrapMap(body);
    // Eski uygulama alan yoksa true sayıyordu; panelde genel bir "Avans Talebi
    // Aktif Et" anahtarı var. Alan eksikse güvenli taraf: kapalı.
    final flag = j['can_request'] ?? j['canRequest'] ?? j['is_active'] ?? j['active'];
    final p = j['pending_request'] ?? j['pendingRequest'];
    return AdvanceStatus(
      canRequest: asBool(flag),
      message: asString(j['message']).trim(),
      pending: p is Map ? AdvanceRequest.fromJson(asMap(p)) : null,
    );
  }
}

/// `GET /api/v2/worker/advance/form-info`.
class AdvanceFormInfo {
  const AdvanceFormInfo({
    required this.minAmount,
    required this.maxAmount,
    required this.calculatedMax,
    required this.currency,
  });

  /// 0 = alt sınır yok.
  final double minAmount;

  /// 0 = üst sınır yok (limit kontrolü yapılmaz).
  final double maxAmount;
  final double calculatedMax;
  final String currency;

  static const empty = AdvanceFormInfo(minAmount: 0, maxAmount: 0, calculatedMax: 0, currency: 'TRY');

  bool get isTry {
    final c = currency.toUpperCase();
    return c == 'TRY' || c == 'TL' || c == '₺';
  }

  factory AdvanceFormInfo.fromResponse(Object? body) {
    final j = unwrapMap(body);
    final max = asDouble(j['max_amount'] ?? j['maxAmount'] ?? j['maximum_amount'] ?? j['limit']);
    final min = asDouble(j['min_amount'] ?? j['minAmount'] ?? j['minimum_amount']);
    final calc = j['calculated_max_advance'] ?? j['calculatedMaxAdvance'] ?? j['available_amount'] ?? j['availableAmount'];
    return AdvanceFormInfo(
      minAmount: min,
      maxAmount: max,
      calculatedMax: calc == null ? max : asDouble(calc),
      currency: asString(j['currency'], 'TRY').trim().isEmpty ? 'TRY' : asString(j['currency'], 'TRY').trim(),
    );
  }
}

/// Dilekçe için profil bilgisi (`GET /api/v2/worker/profile`).
class PetitionProfile {
  const PetitionProfile({required this.fullName, required this.idNumber, required this.titles});

  final String fullName;
  final String idNumber;
  final List<String> titles;

  static const empty = PetitionProfile(fullName: '', idNumber: '', titles: []);

  factory PetitionProfile.fromResponse(Object? body) {
    final root = asMap(body);
    final p = root['profile'] is Map
        ? asMap(root['profile'])
        : (asMap(root['data'])['profile'] is Map ? asMap(asMap(root['data'])['profile']) : unwrapMap(body));
    final name = '${asString(p['name']).trim()} ${asString(p['surname']).trim()}'.trim();
    final rawTitles = p['titles'];
    final titles = <String>[
      if (rawTitles is List)
        for (final t in rawTitles)
          if (t is Map) asString(t['name'] ?? t['title']).trim() else asString(t).trim(),
      if (rawTitles is String) rawTitles.trim(),
    ].where((t) => t.isNotEmpty).toList();
    return PetitionProfile(
      fullName: name.isNotEmpty ? name : asString(p['full_name']).trim(),
      idNumber: asString(p['id_number']).trim(),
      titles: titles,
    );
  }
}
