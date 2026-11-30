import 'dart:convert';

import '../../../core/network/json.dart';
import '../../../core/utils/formatters.dart';

/// Giriş mi çıkış mı.
enum AttendanceDirection {
  checkIn,
  checkOut;

  /// Rota parametresi: `in` | `out`.
  static AttendanceDirection? fromMode(String? mode) => switch (mode?.trim().toLowerCase()) {
        'in' || 'checkin' || 'check-in' || 'giris' || 'giriş' => AttendanceDirection.checkIn,
        'out' || 'checkout' || 'check-out' || 'cikis' || 'çıkış' => AttendanceDirection.checkOut,
        _ => null,
      };

  bool get isIn => this == AttendanceDirection.checkIn;
  String get label => isIn ? 'Giriş' : 'Çıkış';
}

/// QR kodun içeriği.
///
/// Desteklenen biçimler:
/// - Yönetim paneli: `{"type":"office_checkin","office_id":N,"token":"<64 karakter>"}`
/// - Eski: `{"office_id": N}`
/// - Düz pozitif tam sayı (QR altındaki ofis kodu, elle girişte de kullanılır).
///
/// `office_id` string olarak gelse de kabul edilir (eski uygulama reddediyordu).
class QrPayload {
  const QrPayload({required this.officeId, this.token});

  final int officeId;
  final String? token;

  static QrPayload? parse(String? raw) {
    if (raw == null) return null;
    final text = raw.trim();
    if (text.isEmpty) return null;

    final plain = int.tryParse(text);
    if (plain != null) return plain > 0 ? QrPayload(officeId: plain) : null;

    if (text.startsWith('{')) {
      try {
        final decoded = jsonDecode(text);
        if (decoded is Map) {
          final id = asIntOrNull(decoded['office_id'] ?? decoded['officeId']);
          if (id == null || id <= 0) return null;
          final token = asStringOrNull(decoded['token'] ?? decoded['qr_token']);
          return QrPayload(officeId: id, token: token?.trim());
        }
      } on FormatException {
        return null;
      }
    }
    return null;
  }

  /// İsteklere eklenecek token alanları.
  // DOĞRULANMADI: backend'in token'ı doğrulayıp doğrulamadığı ve alan adı
  // (`token` / `qr_token`) bilinmiyor; ikisi birden gönderiliyor. Eski
  // uygulama token'ı hiç göndermiyordu.
  Map<String, Object> get tokenFields =>
      token == null || token!.isEmpty ? const {} : {'token': token!, 'qr_token': token!};
}

/// `GET today-status` öğesi.
class TodayAssignment {
  const TodayAssignment({
    required this.id,
    required this.officeId,
    required this.companyName,
    required this.officeName,
    required this.departmentName,
    required this.scheduledStart,
    required this.scheduledEnd,
    required this.entryTime,
    required this.exitTime,
    required this.totalWorkTime,
    required this.canCheckIn,
    required this.canCheckOut,
    required this.isCompleted,
  });

  final int id;
  final int? officeId;
  final String companyName;
  final String officeName;
  final String departmentName;
  final String? scheduledStart;
  final String? scheduledEnd;
  final String? entryTime;
  final String? exitTime;
  final String? totalWorkTime;
  final bool canCheckIn;
  final bool canCheckOut;
  final bool isCompleted;

  bool get hasEntry => entryTime != null;
  bool get hasExit => exitTime != null;

  /// Başlıkta gösterilecek ad: şirket, yoksa ofis.
  String get title => companyName.isNotEmpty ? companyName : (officeName.isNotEmpty ? officeName : 'İş yeri');

  factory TodayAssignment.fromJson(Json j) {
    final ee = asMap(j['entry_exit']);
    final entry = asStringOrNull(ee['entry_time'] ?? j['entry_time']);
    final exit = asStringOrNull(ee['exit_time'] ?? j['exit_time']);
    return TodayAssignment(
      id: asInt(j['id']),
      officeId: asIntOrNull(j['office_id']),
      companyName: asString(j['company_name']),
      officeName: asString(j['office_name']),
      departmentName: asString(j['department_name']),
      scheduledStart: asStringOrNull(j['scheduled_start'] ?? j['start_time']),
      scheduledEnd: asStringOrNull(j['scheduled_end'] ?? j['end_time']),
      entryTime: entry,
      exitTime: exit,
      totalWorkTime: asStringOrNull(ee['total_work_time'] ?? j['total_work_time']),
      canCheckIn: asBool(j['can_check_in']),
      canCheckOut: asBool(j['can_check_out']),
      isCompleted: asBool(j['is_completed'], entry != null && exit != null),
    );
  }
}

/// `GET today-status` yanıtı: `{has_assignments, date, assignments[]}`.
class TodayStatus {
  const TodayStatus({required this.hasAssignments, required this.date, required this.assignments});

  final bool hasAssignments;
  final DateTime? date;
  final List<TodayAssignment> assignments;

  factory TodayStatus.fromResponse(Object? body) {
    final j = unwrapMap(body);
    final list = asMapList(j['assignments']).map(TodayAssignment.fromJson).toList();
    return TodayStatus(
      hasAssignments: asBool(j['has_assignments'], list.isNotEmpty) && list.isNotEmpty,
      date: asDate(j['date']),
      assignments: list,
    );
  }

  TodayAssignment? forOffice(int officeId) {
    for (final a in assignments) {
      if (a.officeId == officeId) return a;
    }
    return null;
  }

  TodayAssignment? byId(int id) {
    for (final a in assignments) {
      if (a.id == id) return a;
    }
    return null;
  }
}

/// `POST qr/validate` yanıtı (alanlar kökte; `data` sarmalı da desteklenir).
class QrValidation {
  const QrValidation({
    required this.hasAssignment,
    required this.message,
    required this.companyName,
    required this.officeName,
    required this.departmentName,
    required this.date,
    required this.startTime,
    required this.endTime,
    required this.hasEntry,
    required this.hasExit,
    required this.entryTime,
    required this.exitTime,
    required this.canCheckIn,
    required this.canCheckOut,
    required this.hasFlags,
  });

  final bool hasAssignment;
  final String message;
  final String companyName;
  final String officeName;
  final String departmentName;
  final String? date;
  final String? startTime;
  final String? endTime;
  final bool hasEntry;
  final bool hasExit;
  final String? entryTime;
  final String? exitTime;
  final bool canCheckIn;
  final bool canCheckOut;

  /// Sunucu `can_check_in` / `can_check_out` bayraklarını gönderdi mi?
  final bool hasFlags;

  bool get isCompleted => hasEntry && hasExit;

  factory QrValidation.fromResponse(Object? body) {
    final root = asMap(body);
    final inner = unwrapMap(body);
    Object? pick(String k) => inner[k] ?? root[k];

    final assignment = asMap(pick('assignment'));
    final office = asMap(pick('office'));
    final ees = asMap(pick('entry_exit_status'));
    final hasFlags = ees.containsKey('can_check_in') || ees.containsKey('can_check_out');
    return QrValidation(
      hasAssignment: asBool(pick('has_assignment'), assignment.isNotEmpty),
      message: asString(pick('message') ?? root['message']),
      companyName: asString(assignment['company_name'] ?? office['company_name']),
      officeName: asString(office['name'] ?? assignment['office_name']),
      departmentName: asString(assignment['department_name']),
      date: asStringOrNull(assignment['date']),
      startTime: asStringOrNull(assignment['start_time']),
      endTime: asStringOrNull(assignment['end_time']),
      hasEntry: asBool(ees['has_entry']),
      hasExit: asBool(ees['has_exit']),
      entryTime: asStringOrNull(ees['entry_time']),
      exitTime: asStringOrNull(ees['exit_time']),
      canCheckIn: asBool(ees['can_check_in']),
      canCheckOut: asBool(ees['can_check_out']),
      hasFlags: hasFlags,
    );
  }
}

/// Sunucunun giriş/çıkış hata kodları.
abstract final class AttendanceErrorCode {
  static const locationRequired = 'LOCATION_REQUIRED';
  static const locationTooFar = 'LOCATION_TOO_FAR';
  static const noAssignment = 'NO_ASSIGNMENT';
  static const alreadyCheckedIn = 'ALREADY_CHECKED_IN';
  static const notCheckedIn = 'NOT_CHECKED_IN';
  static const alreadyCheckedOut = 'ALREADY_CHECKED_OUT';
}

/// `POST qr/check-in` / `qr/check-out` sonucu. HTTP 400 gövdesi de bu şemayla
/// okunur: `{status, error_code, message, data}`.
class AttendanceResult {
  const AttendanceResult({
    required this.success,
    required this.errorCode,
    required this.message,
    required this.entryTime,
    required this.exitTime,
    required this.totalWorkTime,
    required this.companyName,
    required this.officeName,
    required this.distance,
    required this.allowedRadius,
    required this.unit,
    required this.requiresLocation,
  });

  final bool success;
  final String? errorCode;
  final String message;
  final String? entryTime;
  final String? exitTime;
  final String? totalWorkTime;
  final String companyName;
  final String officeName;
  final double? distance;
  final double? allowedRadius;
  final String unit;
  final bool requiresLocation;

  /// Gövde bu şemaya benziyor mu? (400 dışındaki 4xx'lerde ayrıştırma kararı için)
  static bool looksLikeResult(Object? body) {
    if (body is! Map) return false;
    return body.containsKey('error_code') || body.containsKey('status');
  }

  factory AttendanceResult.fromResponse(Object? body) {
    final root = asMap(body);
    final data = asMap(root['data']);
    final ee = data['entry_exit'] is Map ? asMap(data['entry_exit']) : (data.containsKey('entry_exit_id') ? data : <String, dynamic>{});
    final code = asStringOrNull(root['error_code'] ?? root['code'] ?? data['error_code']);
    // `status` true / 1 / "1" başarı. Alan hiç yoksa: hata kodu yoksa ve
    // giriş/çıkış kaydı döndüyse başarı say.
    // DOĞRULANMADI: status alanı olmayan başarılı yanıt gözlenmedi.
    final hasStatus = root.containsKey('status') || root.containsKey('success');
    final ok = hasStatus ? asBool(root['status'] ?? root['success']) : (code == null && ee.isNotEmpty);
    return AttendanceResult(
      success: ok && code == null,
      errorCode: code,
      message: asString(root['message']),
      entryTime: asStringOrNull(ee['entry_time']),
      exitTime: asStringOrNull(ee['exit_time']),
      totalWorkTime: asStringOrNull(ee['total_work_time']),
      companyName: asString(ee['company_name']),
      officeName: asString(ee['office_name']),
      distance: data['distance'] == null ? null : asDouble(data['distance']),
      allowedRadius: data['allowed_radius'] == null ? null : asDouble(data['allowed_radius']),
      unit: asString(data['unit'], 'metre'),
      requiresLocation: asBool(data['requires_location']),
    );
  }
}

/// Sunucudan gelen saat değerini `HH:mm` olarak gösterir. `08:30:00`,
/// `2026-11-30 08:30:00` ve ISO biçimleri desteklenir; tanınmazsa olduğu gibi.
String attendanceTime(String? v, [String empty = '-']) {
  if (v == null || v.trim().isEmpty) return empty;
  final s = v.trim();
  final m = RegExp(r'^(\d{1,2}):(\d{2})').firstMatch(s);
  if (m != null) return '${m.group(1)!.padLeft(2, '0')}:${m.group(2)}';
  final d = asDate(s);
  if (d != null && s.length > 10) return Fmt.time(d);
  return s;
}

/// Vardiya aralığı: `08:00 – 16:00`.
String shiftRange(String? start, String? end) {
  if (start == null && end == null) return '-';
  return '${attendanceTime(start)} – ${attendanceTime(end)}';
}
