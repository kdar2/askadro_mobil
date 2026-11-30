import 'package:vardiya_app/core/network/json.dart';
import 'package:vardiya_app/core/widgets/widgets.dart';

/// `{name}` nesnesi veya düz metin.
String nameOf(Object? v) {
  if (v is Map) return asString(v['name'] ?? v['title'] ?? v['label']).trim();
  return asString(v).trim();
}

String? _textOrNull(Object? v) {
  final s = asStringOrNull(v);
  if (s == null) return null;
  // Basit HTML temizliği (backend bazen zengin metin gönderebilir).
  final cleaned = s
      .replaceAll(RegExp(r'<\s*br\s*/?>', caseSensitive: false), '\n')
      .replaceAll(RegExp(r'</\s*(p|div|li)\s*>', caseSensitive: false), '\n')
      .replaceAll(RegExp(r'<li[^>]*>', caseSensitive: false), '• ')
      .replaceAll(RegExp(r'<[^>]+>'), '')
      .replaceAll('&nbsp;', ' ')
      .replaceAll('&amp;', '&')
      .replaceAll(RegExp(r'\n{3,}'), '\n\n')
      .trim();
  return cleaned.isEmpty ? null : cleaned;
}

/// İlanın içinde gelen başvuru özeti (`application`).
class ApplicationRef {
  const ApplicationRef({required this.id, required this.status, this.statusLabel, this.appliedAt, this.canWithdraw = false});

  final int id;
  final int status;
  final String? statusLabel;
  final DateTime? appliedAt;
  final bool canWithdraw;

  bool get isActive => status != 6;

  factory ApplicationRef.fromJson(Json j) {
    final status = asInt(j['status'], asInt(j['status_id'], 1));
    return ApplicationRef(
      id: asInt(j['id'] ?? j['application_id']),
      status: status,
      statusLabel: asStringOrNull(j['status_label']),
      appliedAt: asDate(j['applied_at']),
      canWithdraw: asBool(j['can_withdraw'], asBool(j['can_cancel'], status == 1)),
    );
  }
}

/// Herkese açık iş ilanı (`/api/jobs`, `/api/jobs/{id}`).
class JobListing {
  const JobListing({
    required this.id,
    required this.title,
    this.position = '',
    this.office = '',
    this.location = '',
    this.jobType = '',
    this.experienceLevel = '',
    this.department,
    this.workingHours,
    this.salaryRange,
    this.salaryVisible = true,
    this.quantity = 1,
    this.description,
    this.requirements,
    this.benefits,
    this.publishedAt,
    this.expiresAt,
    this.createdAt,
    this.apiIsNew,
    this.hasApplied = false,
    this.application,
  });

  final int id;
  final String title;
  final String position;
  final String office;
  final String location;
  final String jobType;
  final String experienceLevel;
  final String? department;
  final String? workingHours;
  final String? salaryRange;
  final bool salaryVisible;
  final int quantity;
  final String? description;
  final String? requirements;
  final String? benefits;
  final DateTime? publishedAt;
  final DateTime? expiresAt;
  final DateTime? createdAt;

  /// API `is_new` (yoksa null → [isNew] istemcide hesaplanır).
  final bool? apiIsNew;
  final bool hasApplied;
  final ApplicationRef? application;

  String get displayTitle => title.isNotEmpty ? title : (position.isNotEmpty ? position : 'İş İlanı');

  /// Maaş yalnızca `salary_visible` true ve değer doluysa gösterilir.
  String? get visibleSalary => salaryVisible && (salaryRange?.trim().isNotEmpty ?? false) ? salaryRange!.trim() : null;

  /// "Yeni": API `is_new` varsa o; yoksa oluşturulma tarihi son 7 gün içinde.
  bool get isNew {
    if (apiIsNew != null) return apiIsNew!;
    final c = createdAt ?? publishedAt;
    if (c == null) return false;
    return DateTime.now().difference(c).inDays <= 7;
  }

  factory JobListing.fromJson(Json j) {
    final loc = j['location'];
    String location;
    if (loc is Map) {
      final city = asString(loc['city']).trim();
      final district = asString(loc['district']).trim();
      location = [district, city].where((e) => e.isNotEmpty).join(', ');
    } else {
      location = asString(loc).trim();
      if (location.isEmpty) location = asString(j['city']).trim();
    }

    final jobType = asStringOrNull(j['job_type_label']) ?? (j['job_type'] is String ? asString(j['job_type']) : '');
    final exp = asStringOrNull(j['experience_level_label']) ??
        (j['experience_level'] is String ? asString(j['experience_level']) : '');

    final app = j['application'];
    return JobListing(
      id: asInt(j['id']),
      title: asString(j['title']).trim(),
      position: nameOf(j['position']),
      office: nameOf(j['office'] ?? j['company_name']),
      location: location,
      jobType: jobType.trim(),
      experienceLevel: exp.trim(),
      department: asStringOrNull(nameOf(j['department'])),
      workingHours: asStringOrNull(j['working_hours']),
      salaryRange: asStringOrNull(j['salary_range']),
      salaryVisible: asBool(j['salary_visible'], true),
      quantity: asInt(j['quantity'], 1),
      description: _textOrNull(j['description']),
      requirements: _textOrNull(j['requirements']),
      benefits: _textOrNull(j['benefits']),
      publishedAt: asDate(j['published_at']),
      expiresAt: asDate(j['expires_at']),
      createdAt: asDate(j['created_at']),
      apiIsNew: j['is_new'] == null ? null : asBool(j['is_new']),
      hasApplied: asBool(j['has_applied']),
      application: app is Map ? ApplicationRef.fromJson(asMap(app)) : null,
    );
  }
}

/// `GET /api/jobs/filters`.
class JobFilters {
  const JobFilters({
    this.positions = const [],
    this.offices = const [],
    this.jobTypes = const [],
    this.experienceLevels = const [],
    this.cities = const [],
  });

  /// Ünvan/pozisyon → `title_id`.
  final List<Option<int>> positions;

  /// İş yeri → `office_id`.
  final List<Option<int>> offices;

  /// Çalışma şekli → `job_type`.
  final List<Option<int>> jobTypes;

  /// Deneyim → `experience_level`.
  final List<Option<int>> experienceLevels;

  /// Şehir adı → `city`.
  final List<String> cities;

  static List<Option<int>> _options(Object? v) => asMapList(v)
      .map((m) => Option<int>(asInt(m['id'] ?? m['value']), nameOf(m)))
      .where((o) => o.label.isNotEmpty)
      .toList();

  factory JobFilters.fromResponse(Object? body) {
    final j = unwrapMap(body);
    final rawCities = j['cities'];
    final cities = <String>[
      if (rawCities is List)
        for (final c in rawCities)
          if (nameOf(c).isNotEmpty) nameOf(c),
    ];
    return JobFilters(
      positions: _options(j['positions'] ?? j['titles']),
      offices: _options(j['offices']),
      jobTypes: _options(j['job_types']),
      experienceLevels: _options(j['experience_levels']),
      cities: cities,
    );
  }

  String? labelOf(List<Option<int>> list, int? id) {
    if (id == null) return null;
    for (final o in list) {
      if (o.value == id) return o.label;
    }
    return null;
  }
}

/// Başvuru süreci adımı (API `timeline[]`).
class TimelineItem {
  const TimelineItem({required this.label, this.date, this.completed = false});
  final String label;
  final DateTime? date;
  final bool completed;

  factory TimelineItem.fromJson(Json j) => TimelineItem(
        label: asString(j['status'] ?? j['label'] ?? j['title']),
        date: asDate(j['date']),
        completed: asBool(j['completed']),
      );
}

/// İlan başvurusu (`/api/v2/worker/job-applications`).
class JobApplication {
  const JobApplication({
    required this.id,
    required this.jobId,
    required this.status,
    this.statusLabel,
    this.job,
    this.coverLetter,
    this.notes,
    this.appliedAt,
    this.reviewedAt,
    this.interviewAt,
    this.decidedAt,
    this.timeline = const [],
    this.canWithdraw = false,
  });

  final int id;
  final int jobId;
  final int status;
  final String? statusLabel;
  final JobListing? job;
  final String? coverLetter;
  final String? notes;
  final DateTime? appliedAt;
  final DateTime? reviewedAt;
  final DateTime? interviewAt;
  final DateTime? decidedAt;
  final List<TimelineItem> timeline;
  final bool canWithdraw;

  bool get isActive => status != 6;
  String get title => job?.displayTitle ?? 'İş İlanı';

  factory JobApplication.fromJson(Json j) {
    // `status` int ise etiket `status_label`; string ise kimlik `status_id`.
    final rawStatus = j['status'];
    final statusIsNumeric = rawStatus is num || (rawStatus is String && int.tryParse(rawStatus.trim()) != null);
    final status = statusIsNumeric ? asInt(rawStatus, 1) : asInt(j['status_id'], 1);
    final label = statusIsNumeric ? asStringOrNull(j['status_label']) : asStringOrNull(rawStatus);
    final job = j['job'] is Map ? JobListing.fromJson(asMap(j['job'])) : null;
    return JobApplication(
      id: asInt(j['id'] ?? j['application_id']),
      jobId: job?.id ?? asInt(j['job_id'] ?? j['job_listing_id']),
      status: status,
      statusLabel: label,
      job: job,
      coverLetter: asStringOrNull(j['cover_letter']),
      notes: asStringOrNull(j['notes']),
      appliedAt: asDate(j['applied_at'] ?? j['created_at']),
      reviewedAt: asDate(j['reviewed_at']),
      interviewAt: asDate(j['interview_at']),
      decidedAt: asDate(j['decided_at']),
      timeline: asMapList(j['timeline']).map(TimelineItem.fromJson).toList(),
      // Eski kural: yalnızca durum 1'de geri çekilebilir; API bayrağı varsa o.
      canWithdraw: asBool(j['can_withdraw'], asBool(j['can_cancel'], status == 1)) && status != 6,
    );
  }

  ApplicationRef toRef() =>
      ApplicationRef(id: id, status: status, statusLabel: statusLabel, appliedAt: appliedAt, canWithdraw: canWithdraw);
}
