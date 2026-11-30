import '../../../core/network/json.dart';

/// Günlük döküm satırı (`daily_breakdown[]`).
class DailyEntry {
  const DailyEntry({required this.date, required this.rawDate, required this.hours, required this.earnings});

  final DateTime? date;
  final String rawDate;
  final double hours;
  final double earnings;

  factory DailyEntry.fromJson(Json j) => DailyEntry(
        date: asDate(j['date']),
        rawDate: asString(j['date']),
        hours: asDouble(j['hours']),
        earnings: asDouble(j['earnings']),
      );
}

/// `GET /api/v2/worker/monthly-summary?month&year`.
///
/// Kök ile `summary` alt nesnesi birleştirilir (`summary` içindekiler kökü ezer).
/// `view_locked` true ise ay bazlı alanlar boş gelir; işçi bazlı alanlar
/// (yıllık izin, adli sicil kalan gün, eksik bilgi) yine doludur.
class MonthlySummary {
  const MonthlySummary({
    required this.month,
    required this.year,
    required this.viewLocked,
    required this.message,
    required this.totalWorkDays,
    required this.totalWorkHours,
    required this.averageDailyHours,
    required this.totalEarnings,
    required this.totalPaid,
    required this.remainingPayment,
    required this.extraHours,
    required this.extraHoursEstimated,
    required this.daily,
    required this.annualLeave,
    required this.criminalRecordRemainingDays,
    required this.missingInfoCount,
    required this.missingFields,
  });

  final int month;
  final int year;
  final bool viewLocked;
  final String message;
  final int totalWorkDays;
  final double totalWorkHours;
  final double averageDailyHours;
  final double totalEarnings;
  final double totalPaid;
  final double remainingPayment;

  /// Fazla mesai saati. Sunucu göndermezse günlük dökümden tahmin edilir
  /// ([extraHoursEstimated] true).
  final double extraHours;
  final bool extraHoursEstimated;

  final List<DailyEntry> daily;

  /// Alan yoksa null (kart gösterilmez).
  final int? annualLeave;
  final int? criminalRecordRemainingDays;
  final int missingInfoCount;
  final List<String> missingFields;

  /// Panel muhasebesindeki normal mesai eşiği (05d notları).
  static const overtimeThreshold = 8.0;

  factory MonthlySummary.fromResponse(Object? body, {required int month, required int year}) {
    final root = unwrapMap(body);
    final j = <String, dynamic>{...root, ...asMap(root['summary'])};
    final daily = asMapList(j['daily_breakdown']).map(DailyEntry.fromJson).toList()
      ..sort((a, b) {
        final da = a.date, db = b.date;
        if (da == null || db == null) return 0;
        return da.compareTo(db);
      });

    // DOĞRULANMADI: sunucunun fazla mesai alanı adı bilinmiyor (eski uygulamada
    // yoktu). Yoksa panel kuralına göre (8 saat üstü) günlük dökümden tahmin edilir.
    final serverExtra = j['total_extra_hours'] ?? j['extra_hours'] ?? j['overtime_hours'] ?? j['total_overtime_hours'];
    final estimatedExtra = daily.fold<double>(
      0,
      (sum, d) => sum + (d.hours > overtimeThreshold ? d.hours - overtimeThreshold : 0),
    );

    final hours = asDouble(j['total_work_hours']);
    final days = asInt(j['total_work_days']);
    final avg = asDouble(j['average_daily_hours'], days > 0 ? hours / days : 0);

    final m = asInt(j['month']);
    final y = asInt(j['year']);

    return MonthlySummary(
      month: m == 0 ? month : m,
      year: y == 0 ? year : y,
      viewLocked: asBool(j['view_locked']),
      message: asString(j['message']).trim(),
      totalWorkDays: days,
      totalWorkHours: hours,
      averageDailyHours: avg,
      totalEarnings: asDouble(j['total_earnings']),
      totalPaid: asDouble(j['total_paid']),
      remainingPayment: asDouble(j['remaining_payment']),
      extraHours: serverExtra != null ? asDouble(serverExtra) : estimatedExtra,
      extraHoursEstimated: serverExtra == null,
      daily: daily,
      annualLeave: asIntOrNull(j['annual_leave']),
      criminalRecordRemainingDays: asIntOrNull(j['criminal_record_remaining_days']),
      missingInfoCount: asInt(j['missing_info_count']),
      missingFields: (j['missing_fields'] is List)
          ? (j['missing_fields'] as List).map((e) => asString(e)).where((e) => e.trim().isNotEmpty).toList()
          : const [],
    );
  }
}

/// `GET /api/v2/worker/payments?month&year` → `payments[]`.
class Payment {
  const Payment({
    required this.id,
    required this.description,
    required this.amount,
    required this.date,
    required this.status,
    required this.statusLabel,
    required this.jobTitle,
  });

  final int id;
  final String description;
  final double amount;

  /// Okunamazsa null (eski uygulama "şimdi" gösteriyordu).
  final DateTime? date;
  final String status;
  final String? statusLabel;
  final String? jobTitle;

  factory Payment.fromJson(Json j) => Payment(
        id: asInt(j['id']),
        description: asString(j['description']).trim(),
        amount: asDouble(j['amount']),
        date: asDate(j['date'] ?? j['created_at']),
        status: asString(j['status'], 'pending').trim(),
        statusLabel: asStringOrNull(j['status_label'] ?? j['status_text']),
        jobTitle: asStringOrNull(j['job_title']),
      );
}
