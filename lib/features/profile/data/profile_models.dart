import '../../../core/network/json.dart';
import '../../../core/widgets/fields.dart' show Option;

/// Profil ana ekranı özeti (`GET /api/v2/worker/profile`).
class ProfileSummary {
  const ProfileSummary({
    required this.name,
    required this.surname,
    required this.profileImage,
    required this.titles,
    required this.email,
    required this.phone,
  });

  final String name;
  final String surname;
  final String? profileImage;
  final List<String> titles;
  final String email;
  final String phone;

  String get fullName {
    final s = '$name $surname'.trim();
    return s.isEmpty ? 'Kullanıcı' : s;
  }

  String get initials {
    final parts = [name, surname].where((e) => e.trim().isNotEmpty).toList();
    if (parts.isEmpty) return '?';
    return parts.map((e) => e.trim().substring(0, 1).toUpperCase()).join();
  }

  factory ProfileSummary.fromJson(Json j) => ProfileSummary(
        name: asString(j['name']).trim(),
        surname: asString(j['surname']).trim(),
        profileImage: asStringOrNull(j['profile_image'] ?? j['profile_photo'] ?? j['photo_url']),
        titles: _titles(j['titles'] ?? j['title']),
        email: asString(j['email']),
        phone: asString(j['phone']),
      );

  /// `titles` dizi (string ya da `{name}`) veya tek string olabilir.
  static List<String> _titles(Object? v) {
    if (v is String) return v.trim().isEmpty ? const [] : [v.trim()];
    if (v is List) {
      return v
          .map((e) => e is Map ? asString(e['name'] ?? e['title'] ?? e['label']) : asString(e))
          .map((e) => e.trim())
          .where((e) => e.isNotEmpty)
          .toList();
    }
    if (v is Map) return _titles(v['name'] ?? v['title']);
    return const [];
  }
}

/// `GET /profile` gövdesi `profile` | `data` | kök.
Json profileBody(Object? body) {
  final root = asMap(body);
  if (root['profile'] is Map) return asMap(root['profile']);
  final d = unwrapMap(body);
  if (d['profile'] is Map) return asMap(d['profile']);
  return d;
}

/// Bir eksik alan (`missing_fields` öğesi `{field, label}` ya da düz string).
class MissingField {
  const MissingField(this.field, this.label);
  final String field;
  final String label;
}

/// `GET /api/v2/worker/profile/completion`.
class ProfileCompletion {
  const ProfileCompletion({required this.percentage, required this.isComplete, required this.missing});

  final int percentage;
  final bool isComplete;
  final List<MissingField> missing;

  Set<String> get missingFields => missing.map((e) => e.field).toSet();

  factory ProfileCompletion.fromResponse(Object? body) {
    final j = unwrapMap(body);
    final pct = asInt(j['total_percentage'] ?? j['completion_percentage'] ?? j['percentage']).clamp(0, 100);
    final missing = <String, MissingField>{};

    void addAll(Object? list) {
      if (list is! List) return;
      for (final e in list) {
        if (e is Map) {
          final f = asString(e['field'] ?? e['key'] ?? e['name']).trim();
          if (f.isEmpty) continue;
          missing[f] = MissingField(f, asString(e['label'], f));
        } else {
          final f = asString(e).trim();
          if (f.isNotEmpty) missing[f] = MissingField(f, f);
        }
      }
    }

    addAll(j['missing_fields']);
    final sections = j['sections'];
    if (sections is Map) {
      for (final s in sections.values) {
        if (s is Map) addAll(s['missing_fields']);
      }
    } else if (sections is List) {
      for (final s in sections) {
        if (s is Map) addAll(s['missing_fields']);
      }
    }
    return ProfileCompletion(
      percentage: pct,
      isComplete: asBool(j['is_complete'], pct >= 100),
      missing: missing.values.toList(),
    );
  }
}

/// `GET /api/v2/worker/profile/form-options`. Değerler string tutulur; gönderirken
/// [optionValueForApi] ile sayıya çevrilir.
class ProfileFormOptions {
  const ProfileFormOptions({
    required this.genders,
    required this.maritalStatuses,
    required this.educationLevels,
    required this.bloodTypes,
    required this.languages,
    required this.cities,
    required this.banks,
  });

  final List<Option<String>> genders;
  final List<Option<String>> maritalStatuses;
  final List<Option<String>> educationLevels;
  final List<Option<String>> bloodTypes;
  final List<Option<String>> languages;
  final List<Option<String>> cities;

  /// Banka adları (backend `bank_name` ile ADI bekler).
  final List<String> banks;

  static const empty = ProfileFormOptions(
    genders: [],
    maritalStatuses: [],
    educationLevels: [],
    bloodTypes: [],
    languages: [],
    cities: [],
    banks: [],
  );

  factory ProfileFormOptions.fromResponse(Object? body) {
    final d = unwrapMap(body);
    return ProfileFormOptions(
      genders: parseOptions(d['gender'] ?? d['genders']),
      maritalStatuses: parseOptions(d['marital_status'] ?? d['marital_statuses']),
      educationLevels: parseOptions(d['education'] ?? d['education_levels']),
      bloodTypes: parseOptions(d['blood_type'] ?? d['blood_types']),
      languages: parseOptions(d['language'] ?? d['languages']),
      cities: parseOptions(d['cities'] ?? d['city']),
      banks: parseOptions(d['banks'] ?? d['bank']).map((e) => e.label).where((e) => e.isNotEmpty).toSet().toList(),
    );
  }
}

/// `[{id, name}]`, `[{value, label}]` veya `{değer: etiket}`.
List<Option<String>> parseOptions(Object? v) {
  final out = <Option<String>>[];
  if (v is List) {
    for (final e in v) {
      if (e is Map) {
        final value = asStringOrNull(e['value'] ?? e['id']);
        final label = asString(e['name'] ?? e['label'] ?? e['title']);
        if (value != null) out.add(Option(value, label.isEmpty ? value : label));
      } else if (e != null) {
        final s = asString(e);
        if (s.isNotEmpty) out.add(Option(s, s));
      }
    }
  } else if (v is Map) {
    v.forEach((k, val) => out.add(Option(k.toString(), asString(val))));
  }
  return out;
}

/// Seçim değerini API'ye: sayıysa int, değilse string.
Object? optionValueForApi(String? v) => v == null ? null : (int.tryParse(v) ?? v);

/// `GET /api/v2/worker/bank-info`.
class BankInfo {
  const BankInfo({
    required this.bankName,
    required this.branchCode,
    required this.accountNumber,
    required this.iban,
    required this.canEdit,
  });

  final String bankName;
  final String branchCode;
  final String accountNumber;
  final String iban;
  final bool canEdit;

  factory BankInfo.fromResponse(Object? body) {
    final root = asMap(body);
    final d = unwrapMap(body);
    final b = asMap(root['bank_info'] ?? d['bank_info']);
    final src = b.isEmpty ? d : b;
    return BankInfo(
      bankName: asString(src['bank_name'] ?? src['name']).trim(),
      branchCode: asString(src['bank_branch_code'] ?? src['branch_code']).trim(),
      accountNumber: asString(src['bank_account_number'] ?? src['account_number']).trim(),
      iban: asString(src['iban']).replaceAll(' ', '').toUpperCase(),
      canEdit: asBool(root['can_edit'] ?? d['can_edit']),
    );
  }
}

/// `GET /api/v2/worker/availability`.
class Availability {
  const Availability({required this.days, required this.canEdit});

  /// Anahtar: `monday` .. `sunday`.
  final Map<String, bool> days;
  final bool canEdit;

  static const keys = ['monday', 'tuesday', 'wednesday', 'thursday', 'friday', 'saturday', 'sunday'];
  static const shortLabels = ['Pzt', 'Sal', 'Çar', 'Per', 'Cum', 'Cmt', 'Paz'];
  static const longLabels = ['Pazartesi', 'Salı', 'Çarşamba', 'Perşembe', 'Cuma', 'Cumartesi', 'Pazar'];

  factory Availability.fromResponse(Object? body) {
    final root = asMap(body);
    final d = unwrapMap(body);
    final a = asMap(root['availability'] ?? d['availability']);
    final src = a.isEmpty ? d : a;
    return Availability(
      days: {for (final k in keys) k: asBool(src[k] ?? src['available_$k'])},
      canEdit: asBool(root['can_edit'] ?? d['can_edit']),
    );
  }
}
