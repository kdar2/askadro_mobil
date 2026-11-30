/// İlan listesi arama/filtre sorgusu.
///
/// Eski uygulamadaki hata (copyWith'te `x ?? this.x` yüzünden tek bir filtreyi
/// temizleyememe) burada yok: [copyWith] null'a çekmeyi destekler.
class JobQuery {
  const JobQuery({this.search, this.titleId, this.officeId, this.jobType, this.experienceLevel, this.city});

  final String? search;
  final int? titleId;
  final int? officeId;
  final int? jobType;
  final int? experienceLevel;
  final String? city;

  static const _unset = Object();

  JobQuery copyWith({
    Object? search = _unset,
    Object? titleId = _unset,
    Object? officeId = _unset,
    Object? jobType = _unset,
    Object? experienceLevel = _unset,
    Object? city = _unset,
  }) {
    String? normalized(Object? v) {
      final s = (v as String?)?.trim();
      return (s == null || s.isEmpty) ? null : s;
    }

    return JobQuery(
      search: identical(search, _unset) ? this.search : normalized(search),
      titleId: identical(titleId, _unset) ? this.titleId : titleId as int?,
      officeId: identical(officeId, _unset) ? this.officeId : officeId as int?,
      jobType: identical(jobType, _unset) ? this.jobType : jobType as int?,
      experienceLevel: identical(experienceLevel, _unset) ? this.experienceLevel : experienceLevel as int?,
      city: identical(city, _unset) ? this.city : normalized(city),
    );
  }

  /// Aramayı koruyarak tüm filtreleri kaldırır.
  JobQuery withoutFilters() => JobQuery(search: search);

  bool get hasSearch => search != null && search!.isNotEmpty;

  int get filterCount => [titleId, officeId, jobType, experienceLevel, city].where((e) => e != null).length;
  bool get hasFilters => filterCount > 0;
  bool get isEmpty => !hasFilters && !hasSearch;

  Map<String, dynamic> toQuery() => {
        'search': search,
        'title_id': titleId,
        'office_id': officeId,
        'job_type': jobType,
        'experience_level': experienceLevel,
        'city': city,
      };

  @override
  bool operator ==(Object other) =>
      other is JobQuery &&
      other.search == search &&
      other.titleId == titleId &&
      other.officeId == officeId &&
      other.jobType == jobType &&
      other.experienceLevel == experienceLevel &&
      other.city == city;

  @override
  int get hashCode => Object.hash(search, titleId, officeId, jobType, experienceLevel, city);
}
