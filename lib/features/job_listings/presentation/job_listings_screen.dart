import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:vardiya_app/core/providers.dart';
import 'package:vardiya_app/core/router/app_routes.dart';
import 'package:vardiya_app/core/theme/app_colors.dart';
import 'package:vardiya_app/core/theme/app_theme.dart';
import 'package:vardiya_app/core/utils/formatters.dart';
import 'package:vardiya_app/core/widgets/widgets.dart';
import 'package:vardiya_app/features/notifications/providers/unread_count_provider.dart';

import '../data/job_models.dart';
import '../data/job_query.dart';
import '../providers/job_listings_providers.dart';
import '../providers/paged_state.dart';
import 'widgets/common.dart';
import 'widgets/filter_sheet.dart';
import 'widgets/job_card.dart';

/// Herkese açık iş ilanları: arama (300 ms gecikmeli), filtreler, sonsuz kaydırma.
class JobListingsScreen extends ConsumerStatefulWidget {
  const JobListingsScreen({super.key});

  @override
  ConsumerState<JobListingsScreen> createState() => _JobListingsScreenState();
}

class _JobListingsScreenState extends ConsumerState<JobListingsScreen> {
  final _scroll = ScrollController();
  late final TextEditingController _search;
  Timer? _debounce;

  @override
  void initState() {
    super.initState();
    _search = TextEditingController(text: ref.read(jobQueryProvider).search ?? '');
    _scroll.addListener(_onScroll);
  }

  @override
  void dispose() {
    _debounce?.cancel();
    _scroll.dispose();
    _search.dispose();
    super.dispose();
  }

  void _onScroll() {
    if (!_scroll.hasClients) return;
    if (_scroll.position.extentAfter < 400) ref.read(jobListingsProvider.notifier).loadMore();
  }

  void _onSearchChanged(String text) {
    _debounce?.cancel();
    _debounce = Timer(const Duration(milliseconds: 300), () {
      if (mounted) ref.read(jobQueryProvider.notifier).setSearch(text);
    });
  }

  void _clearSearch() {
    _debounce?.cancel();
    _search.clear();
    ref.read(jobQueryProvider.notifier).setSearch('');
  }

  Future<void> _refresh() async {
    ref.invalidate(jobFiltersProvider);
    ref.invalidate(jobListingsProvider);
    try {
      await ref.read(jobListingsProvider.future);
    } catch (_) {
      // Hata ekranda gösterilir.
    }
  }

  Future<void> _openFilters(JobFilters? filters) async {
    if (filters == null) {
      showSnack(context, 'Filtreler yüklenemedi. Lütfen tekrar deneyin.', type: SnackType.warning);
      ref.invalidate(jobFiltersProvider);
      return;
    }
    final q = await showJobFilterSheet(context, initial: ref.read(jobQueryProvider), filters: filters);
    if (q != null) ref.read(jobQueryProvider.notifier).set(q);
  }

  @override
  Widget build(BuildContext context) {
    // Arama çipinden temizlenince metin kutusunu da eşitle.
    ref.listen<JobQuery>(jobQueryProvider, (prev, next) {
      final text = next.search ?? '';
      if (_search.text.trim() != text) _search.text = text;
    });

    final session = ref.watch(sessionProvider);
    final query = ref.watch(jobQueryProvider);
    final async = ref.watch(jobListingsProvider);
    final filters = ref.watch(jobFiltersProvider).value;
    final unread = session.isAuthenticated ? ref.watch(unreadNotificationsCountProvider) : 0;
    final data = async.value;

    return AppPage(
      title: 'İş İlanları',
      subtitle: 'Size uygun iş fırsatlarını keşfedin',
      maxWidth: Breakpoints.list,
      scrollController: _scroll,
      onRefresh: _refresh,
      actions: [
        if (context.isWide) HeaderIconButton(icon: Icons.refresh_rounded, tooltip: 'Yenile', onPressed: _refresh),
        // Telefonda zil + menü AppPage tarafından eklenir.
        if (session.isAuthenticated && context.isWide)
          HeaderIconButton(
            icon: Icons.notifications_none_rounded,
            tooltip: 'Bildirimler',
            badge: unread,
            onPressed: () => context.go(AppRoutes.notifications),
          ),
      ],
      header: _SearchHeader(
        controller: _search,
        onChanged: _onSearchChanged,
        onClear: _clearSearch,
        total: data?.total,
        newCount: data?.items.where((j) => j.isNew).length,
      ),
      slivers: [
        const SliverToBoxAdapter(child: SizedBox(height: 16)),
        SliverToBoxAdapter(
          child: _FilterBar(
            query: query,
            filters: filters,
            onOpenFilters: () => _openFilters(filters),
          ),
        ),
        if (async.isLoading && data != null)
          const SliverToBoxAdapter(
            child: Padding(padding: EdgeInsets.only(bottom: 8), child: LinearProgressIndicator(minHeight: 2)),
          ),
        ..._content(async, query),
      ],
    );
  }

  List<Widget> _content(AsyncValue<PagedState<JobListing>> async, JobQuery query) {
    final data = async.value;
    if (data == null) {
      if (async.hasError) {
        return [
          SliverToBoxAdapter(
            child: ErrorState(error: async.error!, onRetry: () => ref.invalidate(jobListingsProvider)),
          ),
        ];
      }
      return const [SliverToBoxAdapter(child: LoadingView(message: 'İlanlar yükleniyor...'))];
    }
    if (data.isEmpty) {
      return [
        SliverToBoxAdapter(
          child: query.isEmpty
              ? const EmptyState(
                  icon: Icons.work_off_outlined,
                  title: 'Henüz iş ilanı yok',
                  message: 'Yeni ilanlar eklendikçe burada görünecek.',
                )
              : EmptyState(
                  icon: Icons.search_off_rounded,
                  title: 'Sonuç bulunamadı',
                  message: 'Aramanıza veya filtrelerinize uygun ilan yok.',
                  action: SecondaryButton(
                    label: 'Filtreleri temizle',
                    icon: Icons.filter_alt_off_rounded,
                    expanded: false,
                    onPressed: () {
                      _debounce?.cancel();
                      ref.read(jobQueryProvider.notifier).clearAll();
                    },
                  ),
                ),
        ),
      ];
    }
    final cols = context.gridColumns();
    final rows = (data.items.length / cols).ceil();
    return [
      SliverList.builder(
        itemCount: rows,
        itemBuilder: (ctx, i) {
          final slice = data.items.skip(i * cols).take(cols).map((j) => JobCard(job: j)).toList();
          return Padding(
            padding: const EdgeInsets.only(bottom: 12),
            child: GridRows(columns: cols, children: slice),
          );
        },
      ),
      SliverToBoxAdapter(
        child: PagedFooter(
          state: data,
          onLoadMore: () => ref.read(jobListingsProvider.notifier).loadMore(),
          endText: 'Tüm ilanlar gösterildi',
        ),
      ),
    ];
  }
}

class _SearchHeader extends StatelessWidget {
  const _SearchHeader({
    required this.controller,
    required this.onChanged,
    required this.onClear,
    required this.total,
    required this.newCount,
  });

  final TextEditingController controller;
  final ValueChanged<String> onChanged;
  final VoidCallback onClear;
  final int? total;
  final int? newCount;

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        ValueListenableBuilder<TextEditingValue>(
          valueListenable: controller,
          builder: (context, v, _) => TextField(
            controller: controller,
            onChanged: onChanged,
            textInputAction: TextInputAction.search,
            decoration: InputDecoration(
              hintText: 'Pozisyon veya şirket ara...',
              prefixIcon: const Icon(Icons.search_rounded),
              suffixIcon: v.text.isEmpty
                  ? null
                  : IconButton(tooltip: 'Aramayı temizle', icon: const Icon(Icons.close_rounded), onPressed: onClear),
            ),
          ),
        ),
        const SizedBox(height: 12),
        Row(
          children: [
            Expanded(
              child: _MiniStat(
                icon: Icons.business_center_rounded,
                label: 'Açık ilan',
                value: total == null ? '-' : Fmt.number(total),
                color: Theme.of(context).colorScheme.primary,
              ),
            ),
            const SizedBox(width: 12),
            Expanded(
              child: _MiniStat(
                icon: Icons.fiber_new_rounded,
                label: 'Yeni ilan',
                value: newCount == null ? '-' : Fmt.number(newCount),
                color: AppColors.success,
              ),
            ),
          ],
        ),
      ],
    );
  }
}

class _MiniStat extends StatelessWidget {
  const _MiniStat({required this.icon, required this.label, required this.value, required this.color});
  final IconData icon;
  final String label;
  final String value;
  final Color color;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
      decoration: BoxDecoration(color: color.withValues(alpha: 0.10), borderRadius: BorderRadius.circular(AppRadius.md)),
      child: Row(
        children: [
          Icon(icon, color: color, size: 20),
          const SizedBox(width: 8),
          Text(value, style: TextStyle(fontSize: 18, fontWeight: FontWeight.w800, color: color)),
          const SizedBox(width: 6),
          Expanded(
            child: Text(label,
                maxLines: 1, overflow: TextOverflow.ellipsis, style: TextStyle(fontSize: 12, color: context.palette.textMuted)),
          ),
        ],
      ),
    );
  }
}

/// Filtre düğmesi + hızlı çalışma şekli çipleri + etkin filtrelerin tek tek
/// kaldırılabilen çipleri.
class _FilterBar extends ConsumerWidget {
  const _FilterBar({required this.query, required this.filters, required this.onOpenFilters});
  final JobQuery query;
  final JobFilters? filters;
  final VoidCallback onOpenFilters;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final ctrl = ref.read(jobQueryProvider.notifier);
    final f = filters;
    final quick = f?.jobTypes.take(4).toList() ?? const [];

    final active = <({String label, IconData icon, VoidCallback onRemove})>[
      if (query.hasSearch)
        (label: '"${query.search}"', icon: Icons.search_rounded, onRemove: () => ctrl.set(query.copyWith(search: null))),
      if (query.jobType != null && !quick.any((o) => o.value == query.jobType))
        (
          label: f?.labelOf(f.jobTypes, query.jobType) ?? 'Çalışma şekli',
          icon: Icons.work_outline_rounded,
          onRemove: () => ctrl.set(query.copyWith(jobType: null)),
        ),
      if (query.experienceLevel != null)
        (
          label: f?.labelOf(f.experienceLevels, query.experienceLevel) ?? 'Deneyim',
          icon: Icons.trending_up_rounded,
          onRemove: () => ctrl.set(query.copyWith(experienceLevel: null)),
        ),
      if (query.city != null)
        (label: query.city!, icon: Icons.location_city_rounded, onRemove: () => ctrl.set(query.copyWith(city: null))),
      if (query.titleId != null)
        (
          label: f?.labelOf(f.positions, query.titleId) ?? 'Pozisyon',
          icon: Icons.badge_outlined,
          onRemove: () => ctrl.set(query.copyWith(titleId: null)),
        ),
      if (query.officeId != null)
        (
          label: f?.labelOf(f.offices, query.officeId) ?? 'İş yeri',
          icon: Icons.apartment_rounded,
          onRemove: () => ctrl.set(query.copyWith(officeId: null)),
        ),
    ];

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        SingleChildScrollView(
          scrollDirection: Axis.horizontal,
          child: Row(
            children: [
              ToggleChip(
                label: query.filterCount > 0 ? 'Filtreler (${query.filterCount})' : 'Filtreler',
                icon: Icons.tune_rounded,
                selected: query.hasFilters,
                onTap: onOpenFilters,
              ),
              for (final o in quick) ...[
                const SizedBox(width: 8),
                ToggleChip(label: o.label, selected: query.jobType == o.value, onTap: () => ctrl.toggleJobType(o.value)),
              ],
            ],
          ),
        ),
        if (active.isNotEmpty) ...[
          const SizedBox(height: 10),
          Wrap(
            spacing: 8,
            runSpacing: 8,
            crossAxisAlignment: WrapCrossAlignment.center,
            children: [
              for (final a in active)
                InputChip(
                  avatar: Icon(a.icon, size: 16),
                  label: Text(a.label, overflow: TextOverflow.ellipsis),
                  onDeleted: a.onRemove,
                  deleteButtonTooltipMessage: 'Kaldır',
                ),
              if (active.length > 1 || query.hasFilters)
                TextButton.icon(
                  onPressed: ctrl.clearAll,
                  icon: const Icon(Icons.filter_alt_off_rounded, size: 18),
                  label: const Text('Tümünü temizle'),
                ),
            ],
          ),
        ],
        const SizedBox(height: 12),
        Text('Tüm İlanlar',
            style: TextStyle(fontSize: 14, fontWeight: FontWeight.w600, letterSpacing: 0.3, color: context.palette.textMuted)),
        const SizedBox(height: 10),
      ],
    );
  }
}
