import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:vardiya_app/core/network/paginated.dart';
import 'package:vardiya_app/core/providers.dart';

import '../data/job_listings_repository.dart';
import '../data/job_models.dart';
import '../data/job_query.dart';
import 'paged_state.dart';

final jobListingsRepositoryProvider = Provider<JobListingsRepository>(
  (ref) => JobListingsRepository(ref.watch(apiClientProvider)),
);

// ------------------------------------------------------------------ ilanlar

class JobQueryController extends Notifier<JobQuery> {
  @override
  JobQuery build() => const JobQuery();

  void set(JobQuery q) {
    if (q != state) state = q;
  }

  void setSearch(String text) => set(state.copyWith(search: text));

  /// Hızlı çip: seçiliye tekrar basınca kaldırır.
  void toggleJobType(int id) => set(state.copyWith(jobType: state.jobType == id ? null : id));

  void clearFilters() => set(state.withoutFilters());
  void clearAll() => set(const JobQuery());
}

final jobQueryProvider = NotifierProvider<JobQueryController, JobQuery>(JobQueryController.new);

class JobListingsNotifier extends PagedNotifier<JobListing> {
  late JobQuery _query;

  @override
  Future<PagedState<JobListing>> build() {
    // Oturum değişince `has_applied` vb. alanlar değişebilir.
    ref.watch(sessionProvider.select((s) => s.status));
    _query = ref.watch(jobQueryProvider);
    return loadFirst();
  }

  @override
  Future<Paginated<JobListing>> fetchPage(int page) =>
      ref.read(jobListingsRepositoryProvider).listings(_query, page: page);

  @override
  Object idOf(JobListing item) => item.id;
}

final jobListingsProvider =
    AsyncNotifierProvider<JobListingsNotifier, PagedState<JobListing>>(JobListingsNotifier.new);

final jobFiltersProvider = FutureProvider<JobFilters>(
  (ref) => ref.watch(jobListingsRepositoryProvider).filters(),
);

final jobDetailProvider = FutureProvider.autoDispose.family<JobListing, int>(
  (ref, id) {
    ref.watch(sessionProvider.select((s) => s.status));
    return ref.watch(jobListingsRepositoryProvider).detail(id);
  },
);

// -------------------------------------------------------------- başvurular

/// Başvurularım durum filtresi (null = tümü).
class ApplicationFilterController extends Notifier<int?> {
  @override
  int? build() => null;

  void set(int? status) => state = status;

  /// Seçiliye tekrar basınca filtre kalkar.
  void toggle(int status) => state = state == status ? null : status;
}

final applicationFilterProvider = NotifierProvider<ApplicationFilterController, int?>(ApplicationFilterController.new);

bool _canListApplications(Ref ref) {
  final s = ref.watch(sessionProvider);
  return s.isAuthenticated && s.permissions.canViewApplications;
}

class MyApplicationsNotifier extends PagedNotifier<JobApplication> {
  int? _status;

  @override
  Future<PagedState<JobApplication>> build() async {
    _status = ref.watch(applicationFilterProvider);
    // Misafirde (veya yetki yoksa) istek atılmaz: eski uygulamadaki 401 zinciri yok.
    if (!_canListApplications(ref)) return PagedState.empty<JobApplication>();
    return loadFirst();
  }

  @override
  Future<Paginated<JobApplication>> fetchPage(int page) async {
    final p = await ref.read(jobListingsRepositoryProvider).myApplications(page: page, status: _status);
    final status = _status;
    if (status == null) return p;
    // Sunucu `status` sorgusunu yok sayarsa da doğru kalsın.
    return Paginated(
      items: p.items.where((a) => a.status == status).toList(),
      currentPage: p.currentPage,
      lastPage: p.lastPage,
      total: p.total,
    );
  }

  @override
  Object idOf(JobApplication item) => item.id;
}

final myApplicationsProvider =
    AsyncNotifierProvider<MyApplicationsNotifier, PagedState<JobApplication>>(MyApplicationsNotifier.new);

/// İlan kimliği → etkin (geri çekilmemiş) başvuru. İlan detayında "zaten
/// başvurdunuz" tespiti için. Misafirde istek atılmaz; hata durumunda boş.
final appliedJobsProvider = FutureProvider<Map<int, JobApplication>>((ref) async {
  if (!_canListApplications(ref)) return const {};
  try {
    // DOĞRULANMADI: per_page=100 sınırı; daha fazla başvurusu olan kullanıcıda
    // eski ilanlar için yalnızca sunucunun `has_applied` / 422 yanıtına güvenilir.
    final p = await ref.read(jobListingsRepositoryProvider).myApplications(perPage: 100);
    return {
      for (final a in p.items)
        if (a.isActive && a.jobId != 0) a.jobId: a,
    };
  } catch (_) {
    return const {};
  }
});

final applicationDetailProvider = FutureProvider.autoDispose.family<JobApplication, int>(
  (ref, id) => ref.watch(jobListingsRepositoryProvider).application(id),
);

/// Geri çekme işlemi: işlemdeki başvuru kimlikleri (yükleme yalnızca ilgili kartta).
class ApplicationActionsController extends Notifier<Set<int>> {
  @override
  Set<int> build() => const {};

  Future<void> withdraw(int applicationId) async {
    if (state.contains(applicationId)) return;
    state = {...state, applicationId};
    try {
      await ref.read(jobListingsRepositoryProvider).withdraw(applicationId);
      ref.invalidate(myApplicationsProvider);
      ref.invalidate(appliedJobsProvider);
      ref.invalidate(jobDetailProvider);
      ref.invalidate(applicationDetailProvider);
    } finally {
      if (ref.mounted) state = {...state}..remove(applicationId);
    }
  }
}

final applicationActionsProvider =
    NotifierProvider<ApplicationActionsController, Set<int>>(ApplicationActionsController.new);
