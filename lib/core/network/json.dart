/// Tutarsız backend yanıtları için toleranslı okuma yardımcıları.
///
/// Backend aynı alanı bazen sayı, bazen string; bazen `data` sarmalı ile,
/// bazen kökte döndürüyor. Model `fromJson`'larında bu yardımcıları kullanın.
library;

typedef Json = Map<String, dynamic>;

/// Yanıt `{data: {...}}` ise içini, değilse kökü döndürür.
Json unwrapMap(Object? body) {
  if (body is Map) {
    final data = body['data'];
    if (data is Map) return Map<String, dynamic>.from(data);
    return Map<String, dynamic>.from(body);
  }
  return <String, dynamic>{};
}

/// Yanıt bir liste ise onu; `{data: [...]}` ise içini; verilen anahtarlardan
/// biri liste ise onu döndürür.
List<dynamic> unwrapList(Object? body, {List<String> keys = const []}) {
  if (body is List) return body;
  if (body is Map) {
    final data = body['data'];
    if (data is List) return data;
    if (data is Map && data['data'] is List) return data['data'] as List;
    for (final k in keys) {
      final v = body[k];
      if (v is List) return v;
      if (data is Map && data[k] is List) return data[k] as List;
    }
  }
  return const [];
}

Json asMap(Object? v) => v is Map ? Map<String, dynamic>.from(v) : <String, dynamic>{};

List<Json> asMapList(Object? v) =>
    v is List ? v.whereType<Map>().map((e) => Map<String, dynamic>.from(e)).toList() : <Json>[];

String asString(Object? v, [String fallback = '']) {
  if (v == null) return fallback;
  if (v is String) return v;
  return v.toString();
}

String? asStringOrNull(Object? v) {
  if (v == null) return null;
  final s = v is String ? v : v.toString();
  return s.trim().isEmpty ? null : s;
}

int asInt(Object? v, [int fallback = 0]) {
  if (v is int) return v;
  if (v is num) return v.toInt();
  if (v is String) return int.tryParse(v.trim()) ?? double.tryParse(v.trim())?.toInt() ?? fallback;
  if (v is bool) return v ? 1 : 0;
  return fallback;
}

int? asIntOrNull(Object? v) {
  if (v == null) return null;
  if (v is String && v.trim().isEmpty) return null;
  final r = asInt(v, -1 << 31);
  return r == -1 << 31 ? null : r;
}

double asDouble(Object? v, [double fallback = 0]) {
  if (v is num) return v.toDouble();
  if (v is String) return double.tryParse(v.trim().replaceAll(',', '.')) ?? fallback;
  return fallback;
}

bool asBool(Object? v, [bool fallback = false]) {
  if (v is bool) return v;
  if (v is num) return v != 0;
  if (v is String) {
    final s = v.trim().toLowerCase();
    if (s == 'true' || s == '1' || s == 'yes') return true;
    if (s == 'false' || s == '0' || s == 'no' || s.isEmpty) return false;
  }
  return fallback;
}

/// `2026-11-30`, `2026-11-30 14:00:00`, ISO 8601 ve `30.11.2026` biçimlerini okur.
/// Okunamazsa null döner (asla "şimdi" uydurmaz).
DateTime? asDate(Object? v) {
  if (v == null) return null;
  if (v is DateTime) return v;
  final s = v.toString().trim();
  if (s.isEmpty) return null;
  final iso = DateTime.tryParse(s.replaceFirst(' ', 'T'));
  if (iso != null) return iso;
  final m = RegExp(r'^(\d{1,2})[./-](\d{1,2})[./-](\d{4})').firstMatch(s);
  if (m != null) {
    return DateTime(int.parse(m.group(3)!), int.parse(m.group(2)!), int.parse(m.group(1)!));
  }
  return null;
}
