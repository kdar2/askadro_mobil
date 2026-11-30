import 'package:vardiya_app/core/network/api_client.dart';
import 'package:vardiya_app/core/network/api_endpoints.dart';
import 'package:vardiya_app/core/network/json.dart';
import 'package:vardiya_app/core/network/paginated.dart';

import 'job_models.dart';
import 'job_query.dart';

class JobListingsRepository {
  const JobListingsRepository(this._api);
  final ApiClient _api;

  static const listingsPerPage = 15;
  static const applicationsPerPage = 20;

  Future<Paginated<JobListing>> listings(JobQuery q, {int page = 1}) async {
    final body = await _api.get(Api.jobListings, query: {
      'page': page,
      'per_page': listingsPerPage,
      ...q.toQuery(),
    });
    return Paginated.fromResponse(body, JobListing.fromJson, listKeys: const ['jobs', 'items', 'data']);
  }

  Future<JobFilters> filters() async => JobFilters.fromResponse(await _api.get(Api.jobFilters));

  Future<JobListing> detail(int id) async {
    final m = unwrapMap(await _api.get(Api.jobDetail(id)));
    final job = m['job'] is Map ? asMap(m['job']) : m;
    return JobListing.fromJson(job);
  }

  /// Ön yazı boşsa gövdesiz gönderilir (eski uygulamayla aynı).
  /// DOĞRULANMADI: alan adı `cover_letter` eski datasource'tan; arayüz hiç göndermiyordu.
  Future<JobApplication?> apply(int jobId, {String? coverLetter}) async {
    final text = coverLetter?.trim() ?? '';
    final body = await _api.post(Api.applyToJob(jobId), body: text.isEmpty ? null : {'cover_letter': text});
    final m = unwrapMap(body);
    final app = m['application'] is Map ? asMap(m['application']) : m;
    if (app['id'] == null && app['application_id'] == null) return null;
    return JobApplication.fromJson({'job_id': jobId, ...app});
  }

  /// DOĞRULANMADI: `status` ve `page`/`per_page` sorguları (eski arayüz hiç göndermiyordu;
  /// sunucu yok sayarsa istemci tarafında da süzülür).
  Future<Paginated<JobApplication>> myApplications({int page = 1, int? status, int perPage = applicationsPerPage}) async {
    final body = await _api.get(Api.myJobApplications, query: {
      'page': page,
      'per_page': perPage,
      'status': status,
    });
    return Paginated.fromResponse(body, JobApplication.fromJson, listKeys: const ['applications', 'items', 'data']);
  }

  Future<JobApplication> application(int id) async {
    final m = unwrapMap(await _api.get(Api.jobApplication(id)));
    final app = m['application'] is Map ? asMap(m['application']) : m;
    return JobApplication.fromJson(app);
  }

  Future<void> withdraw(int applicationId) => _api.delete(Api.jobApplication(applicationId));
}
