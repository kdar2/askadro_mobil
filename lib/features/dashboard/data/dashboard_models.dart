import 'package:flutter/material.dart' show DateUtils;
import 'package:vardiya_app/core/network/json.dart';
import 'package:vardiya_app/features/job_listings/presentation/status.dart';

// ----------------------------------------------------------------- ayrıştırma

const _trMonths = ['oca', 'sub', 'mar', 'nis', 'may', 'haz', 'tem', 'agu', 'eyl', 'eki', 'kas', 'ara'];

String _fold(String s) => s
    .toLowerCase()
    .replaceAll('ı', 'i')
    .replaceAll('i̇', 'i')
    .replaceAll('ş', 's')
    .replaceAll('ğ', 'g')
    .replaceAll('ü', 'u')
    .replaceAll('ö', 'o')
    .replaceAll('ç', 'c');

/// `asDate` + backend'in "28 Kasım 2025" / "28 Kasim 2025" biçimi.
DateTime? parseShiftDate(Object? v) {
  final d = asDate(v);
  if (d != null) return d;
  final s = asStringOrNull(v);
  if (s == null) return null;
  final m = RegExp(r'^(\d{1,2})\s+([^\s\d]+)\s+(\d{4})').firstMatch(_fold(s.trim()));
  if (m == null) return null;
  final word = m.group(2)!;
  final idx = _trMonths.indexWhere(word.startsWith);
  if (idx < 0) return null;
  return DateTime(int.parse(m.group(3)!), idx + 1, int.parse(m.group(1)!));
}

/// `09:00`, `09:00:00`, `2025-11-27 08:55:00` → (saat, dakika).
({int h, int m})? parseHm(Object? v) {
  final s = asStringOrNull(v);
  if (s == null) return null;
  final m = RegExp(r'(\d{1,2}):(\d{2})').firstMatch(s);
  if (m == null) return null;
  final h = int.parse(m.group(1)!);
  final min = int.parse(m.group(2)!);
  if (h > 23 || min > 59) return null;
  return (h: h, m: min);
}

/// "123.45 Saat", "15 Gün", 7.5 → sayı ('.' ondalık kabul edilir).
double? parseLooseNumber(Object? v) {
  if (v == null) return null;
  if (v is num) return v.toDouble();
  final m = RegExp(r'-?\d+(?:[.,]\d+)?').firstMatch(v.toString());
  if (m == null) return null;
  return double.tryParse(m.group(0)!.replaceAll(',', '.'));
}

/// "₺5.234,56" / "850,00" / 850 → sayı (Türkçe biçim: '.' binlik, ',' ondalık).
double? parseMoney(Object? v) {
  if (v == null) return null;
  if (v is num) return v.toDouble();
  var s = v.toString().replaceAll(RegExp(r'[^\d.,-]'), '');
  if (s.isEmpty) return null;
  if (s.contains(',')) {
    s = s.replaceAll('.', '').replaceAll(',', '.');
  } else if (RegExp(r'^\d{1,3}(\.\d{3})+$').hasMatch(s)) {
    s = s.replaceAll('.', '');
  }
  return double.tryParse(s);
}

// --------------------------------------------------------------------- vardiya

/// Dashboard ve `/api/v2/worker/jobs` vardiya kaydı.
class ShiftJob {
  const ShiftJob({
    required this.id,
    required this.status,
    this.companyName = '',
    this.companyLogo,
    this.officeName,
    this.department,
    this.position = '',
    this.date,
    this.dateRaw,
    this.start,
    this.end,
    this.entry,
    this.exit,
    this.statusText,
    this.officeId,
    this.price,
    this.totalPayment,
    this.address,
    this.notes,
  });

  final int id;

  /// 0 = teklif, 1 = kabul/aktif, 2 = puantaja yansıdı.
  final int status;
  final String companyName;
  final String? companyLogo;
  final String? officeName;
  final String? department;

  /// Ünvan / pozisyon.
  final String position;
  final DateTime? date;
  final String? dateRaw;
  final ({int h, int m})? start;

  /// Planlanan bitiş.
  final ({int h, int m})? end;

  /// Gerçekleşen giriş / çıkış.
  final ({int h, int m})? entry;
  final ({int h, int m})? exit;
  final String? statusText;
  final int? officeId;
  final double? price;
  final double? totalPayment;
  final String? address;
  final String? notes;

  bool get checkedIn => entry != null;
  bool get checkedOut => exit != null;

  ShiftPhase get phase => switch (status) {
        0 => ShiftPhase.offer,
        2 => ShiftPhase.completed,
        1 when checkedOut => ShiftPhase.awaitingApproval,
        1 when checkedIn => ShiftPhase.inProgress,
        1 => ShiftPhase.accepted,
        _ => ShiftPhase.other,
      };

  bool get canCheckIn => status == 1 && !checkedIn;
  bool get canCheckOut => status == 1 && checkedIn && !checkedOut;

  DateTime? at(({int h, int m})? t) =>
      date == null ? null : DateTime(date!.year, date!.month, date!.day, t?.h ?? 0, t?.m ?? 0);

  DateTime? get startAt => at(start);

  /// Bugünden ileri mi (gün bazında)?
  bool isAfterToday(DateTime now) => date != null && DateUtils.dateOnly(date!).isAfter(DateUtils.dateOnly(now));
  bool isToday(DateTime now) => date != null && DateUtils.isSameDay(date, now);

  factory ShiftJob.fromJson(Json j) {
    final ee = asMap(j['entry_exit']);
    final status = asInt(j['status']);
    final pos = j['position'] ?? j['title'] ?? j['title_name'];
    String nameOf(Object? v) => v is Map ? asString(v['name']).trim() : asString(v).trim();
    // DOĞRULANMADI: kök `exit_time` dokümana göre yalnızca gerçekleşen çıkış
    // (bekleyen/kabul edilende null). Bitiş saati için önce `end_time` okunur.
    final rootExit = parseHm(j['exit_time']);
    return ShiftJob(
      id: asInt(j['id']),
      status: status,
      companyName: asString(j['company_name'] ?? nameOf(j['company'])).trim(),
      companyLogo: asStringOrNull(j['company_logo']),
      officeName: asStringOrNull(j['office_name']),
      department: asStringOrNull(j['department_name'] ?? nameOf(j['department'])),
      position: nameOf(pos),
      date: parseShiftDate(j['date'] ?? j['working_date']),
      dateRaw: asStringOrNull(j['date'] ?? j['working_date']),
      start: parseHm(j['start_time'] ?? j['entry_time_planned']),
      end: parseHm(j['end_time']) ?? rootExit,
      entry: parseHm(ee['entry_time']),
      exit: parseHm(ee['exit_time']) ?? (status == 1 ? rootExit : null),
      statusText: asStringOrNull(j['status_text']),
      officeId: asIntOrNull(j['office_id']),
      price: parseMoney(j['price']),
      totalPayment: parseMoney(j['total_payment']),
      address: asStringOrNull(j['office_address']),
      notes: asStringOrNull(j['notes']),
    );
  }
}

// ---------------------------------------------------------------------- özet

class DashboardSummary {
  const DashboardSummary({
    this.workDays,
    this.workHours,
    this.extraHours,
    this.totalPayment,
    this.annualLeave,
    this.criminalRecordDays,
    this.missingInfoCount,
    this.viewLocked = false,
    this.lockedMessage,
  });

  final double? workDays;
  final double? workHours;
  final double? extraHours;
  final double? totalPayment;
  final int? annualLeave;
  final int? criminalRecordDays;
  final int? missingInfoCount;

  /// Ay bazlı alanlar kilitli (puantaj onaylanmamış). DOĞRULANMADI: dashboard
  /// yanıtında bu alan belgelenmemiş; monthly-summary'deki adla okunuyor.
  final bool viewLocked;
  final String? lockedMessage;

  factory DashboardSummary.fromJson(Json s, Json root) {
    final locked = asBool(s['view_locked'] ?? root['view_locked']);
    return DashboardSummary(
      workDays: parseLooseNumber(s['total_work_days'] ?? s['work_days']),
      workHours: parseLooseNumber(s['total_work_hours'] ?? s['total_work_time']),
      extraHours: parseLooseNumber(s['extra_work_hours'] ?? s['extra_time']),
      totalPayment: parseMoney(s['total_payment']),
      annualLeave: asIntOrNull(s['annual_leave']),
      criminalRecordDays: asIntOrNull(s['criminal_record_remaining_days']),
      missingInfoCount: asIntOrNull(s['missing_info_count']),
      viewLocked: locked,
      lockedMessage: locked
          ? asStringOrNull(s['locked_message'] ?? s['message'] ?? root['locked_message'])
          : null,
    );
  }
}

class DashboardData {
  const DashboardData({
    required this.summary,
    this.pending = const [],
    this.accepted = const [],
    this.completed = const [],
  });

  final DashboardSummary summary;
  final List<ShiftJob> pending;
  final List<ShiftJob> accepted;
  final List<ShiftJob> completed;

  factory DashboardData.fromResponse(Object? body) {
    final root = asMap(body);
    // Yanıt kökte; yine de `data` sarmalına toleranslı.
    final m = root['jobs'] == null && root['data'] is Map ? asMap(root['data']) : root;
    final jobs = asMap(m['jobs']);
    List<ShiftJob> list(String k) => asMapList(jobs[k]).map(ShiftJob.fromJson).toList();
    return DashboardData(
      summary: DashboardSummary.fromJson(asMap(m['summary']), m),
      pending: list('pending'),
      accepted: list('accepted'),
      completed: list('completed'),
    );
  }

  /// Bugünkü / sıradaki vardiya: önce devam eden, sonra bugünkü veya ileri
  /// tarihli en yakın vardiya; yoksa bugün çıkışı yapılmış (onay bekleyen).
  ShiftJob? currentShift(DateTime now) {
    final active = accepted.where((j) => j.status == 1).toList();
    for (final j in active) {
      if (j.canCheckOut) return j;
    }
    final today = DateUtils.dateOnly(now);
    final upcoming = active
        .where((j) => !j.checkedOut && (j.date == null || !DateUtils.dateOnly(j.date!).isBefore(today)))
        .toList()
      ..sort((a, b) {
        final x = a.startAt, y = b.startAt;
        if (x == null && y == null) return 0;
        if (x == null) return 1;
        if (y == null) return -1;
        return x.compareTo(y);
      });
    if (upcoming.isNotEmpty) return upcoming.first;
    for (final j in active) {
      if (j.checkedOut && j.isToday(now)) return j;
    }
    return null;
  }
}

/// `/api/v2/worker/jobs` filtresi (dokümandaki `status` değerleri).
enum ShiftFilter {
  all('all', 'Tümü'),
  pending('pending', 'Teklifler'),
  accepted('accepted', 'Kabul edilen'),
  completed('completed', 'Tamamlanan');

  const ShiftFilter(this.api, this.label);
  final String api;
  final String label;
}

class ShiftQuery {
  const ShiftQuery({required this.month, this.filter = ShiftFilter.all});
  final DateTime month;
  final ShiftFilter filter;

  ShiftQuery copyWith({DateTime? month, ShiftFilter? filter}) =>
      ShiftQuery(month: month ?? this.month, filter: filter ?? this.filter);

  @override
  bool operator ==(Object other) =>
      other is ShiftQuery && other.month.year == month.year && other.month.month == month.month && other.filter == filter;

  @override
  int get hashCode => Object.hash(month.year, month.month, filter);
}
