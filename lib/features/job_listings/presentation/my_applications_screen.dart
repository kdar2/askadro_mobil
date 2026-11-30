import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:vardiya_app/core/providers.dart';
import 'package:vardiya_app/core/router/app_routes.dart';
import 'package:vardiya_app/core/widgets/widgets.dart';

import '../data/job_models.dart';
import '../providers/job_listings_providers.dart';
import '../providers/paged_state.dart';
import 'status.dart';
import 'widgets/application_widgets.dart';
import 'widgets/common.dart';

/// İlan başvurularım (giriş gerekli).
class MyApplicationsScreen extends ConsumerStatefulWidget {
  const MyApplicationsScreen({super.key});

  @override
  ConsumerState<MyApplicationsScreen> createState() => _MyApplicationsScreenState();
}

class _MyApplicationsScreenState extends ConsumerState<MyApplicationsScreen> {
  final _scroll = ScrollController();

  @override
  void initState() {
    super.initState();
    _scroll.addListener(() {
      if (_scroll.hasClients && _scroll.position.extentAfter < 400) {
        ref.read(myApplicationsProvider.notifier).loadMore();
      }
    });
  }

  @override
  void dispose() {
    _scroll.dispose();
    super.dispose();
  }

  Future<void> _refresh() async {
    ref.invalidate(appliedJobsProvider);
    ref.invalidate(myApplicationsProvider);
    try {
      await ref.read(myApplicationsProvider.future);
    } catch (_) {
      // Hata ekranda gösterilir.
    }
  }

  @override
  Widget build(BuildContext context) {
    final session = ref.watch(sessionProvider);
    const title = 'Başvurularım';
    const subtitle = 'İlan başvurularınızı buradan takip edin';

    if (!session.isAuthenticated) {
      return AppPage(
        title: title,
        subtitle: subtitle,
        children: [
          EmptyState(
            icon: Icons.lock_outline_rounded,
            title: 'Giriş yapmanız gerekiyor',
            message: 'Başvurularınızı görüntülemek ve takip etmek için giriş yapın.',
            action: Column(
              children: [
                PrimaryButton(
                  label: 'Giriş Yap',
                  icon: Icons.login_rounded,
                  expanded: false,
                  onPressed: () => context.push('${AppRoutes.login}?from=${Uri.encodeComponent(AppRoutes.myApplications)}'),
                ),
                const SizedBox(height: 8),
                TextButton(onPressed: () => context.push(AppRoutes.register), child: const Text('Hesabınız yok mu? Kayıt olun')),
              ],
            ),
          ),
        ],
      );
    }

    if (!session.permissions.canViewApplications) {
      return AppPage(
        title: title,
        subtitle: subtitle,
        children: [
          const InfoBanner(
            title: 'Başvurular henüz görüntülenemiyor',
            message: 'Hesabınız için başvuru takibi şu anda açık değil. Hesabınız onaylandığında '
                'ilan başvurularınızı buradan takip edebilirsiniz.',
          ),
          const SizedBox(height: 16),
          SecondaryButton(label: 'İlanlara göz at', icon: Icons.work_outline_rounded, onPressed: () => context.go(AppRoutes.jobs)),
        ],
      );
    }

    final filter = ref.watch(applicationFilterProvider);
    final async = ref.watch(myApplicationsProvider);
    final data = async.value;

    return AppPage(
      title: title,
      subtitle: data == null || filter != null ? subtitle : 'Toplam ${data.total} başvuru',
      maxWidth: Breakpoints.list,
      scrollController: _scroll,
      onRefresh: _refresh,
      actions: [
        if (context.isWide) HeaderIconButton(icon: Icons.refresh_rounded, tooltip: 'Yenile', onPressed: _refresh),
      ],
      slivers: [
        const SliverToBoxAdapter(child: SizedBox(height: 16)),
        SliverToBoxAdapter(child: _StatusChips(selected: filter)),
        if (async.isLoading && data != null)
          const SliverToBoxAdapter(
            child: Padding(padding: EdgeInsets.only(bottom: 8), child: LinearProgressIndicator(minHeight: 2)),
          ),
        ..._content(async, filter),
      ],
    );
  }

  List<Widget> _content(AsyncValue<PagedState<JobApplication>> async, int? filter) {
    final data = async.value;
    if (data == null) {
      if (async.hasError) {
        return [
          SliverToBoxAdapter(child: ErrorState(error: async.error!, onRetry: () => ref.invalidate(myApplicationsProvider))),
        ];
      }
      return const [SliverToBoxAdapter(child: LoadingView(message: 'Başvurular yükleniyor...'))];
    }
    if (data.isEmpty && !data.hasMore) {
      return [
        SliverToBoxAdapter(
          child: filter == null
              ? EmptyState(
                  icon: Icons.inbox_rounded,
                  title: 'Henüz başvurunuz yok',
                  message: 'İş ilanlarından size uygun pozisyonlara başvurabilirsiniz.',
                  action: PrimaryButton(
                    label: 'İlanlara göz at',
                    icon: Icons.work_outline_rounded,
                    expanded: false,
                    onPressed: () => context.go(AppRoutes.jobs),
                  ),
                )
              : EmptyState(
                  icon: Icons.filter_list_off_rounded,
                  title: 'Sonuç bulunamadı',
                  message: '"${ApplicationStatus.chipLabel(filter)}" durumunda başvurunuz yok.',
                  action: SecondaryButton(
                    label: 'Filtreyi temizle',
                    icon: Icons.filter_alt_off_rounded,
                    expanded: false,
                    onPressed: () => ref.read(applicationFilterProvider.notifier).set(null),
                  ),
                ),
        ),
      ];
    }
    final cols = context.gridColumns(max: 2);
    final rows = (data.items.length / cols).ceil();
    return [
      SliverList.builder(
        itemCount: rows,
        itemBuilder: (ctx, i) {
          final slice = data.items
              .skip(i * cols)
              .take(cols)
              .map((a) => ApplicationCard(app: a, onTap: () => showApplicationDetailSheet(context, a)))
              .toList();
          return Padding(padding: const EdgeInsets.only(bottom: 12), child: GridRows(columns: cols, children: slice));
        },
      ),
      SliverToBoxAdapter(
        child: PagedFooter(state: data, onLoadMore: () => ref.read(myApplicationsProvider.notifier).loadMore()),
      ),
    ];
  }
}

class _StatusChips extends ConsumerWidget {
  const _StatusChips({required this.selected});
  final int? selected;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final ctrl = ref.read(applicationFilterProvider.notifier);
    return Padding(
      padding: const EdgeInsets.only(bottom: 14),
      child: SingleChildScrollView(
        scrollDirection: Axis.horizontal,
        child: Row(
          children: [
            ToggleChip(label: 'Tümü', icon: Icons.all_inclusive_rounded, selected: selected == null, onTap: () => ctrl.set(null)),
            for (final s in ApplicationStatus.filterValues) ...[
              const SizedBox(width: 8),
              ToggleChip(
                label: ApplicationStatus.chipLabel(s),
                icon: ApplicationStatus.style(s).icon,
                selected: selected == s,
                onTap: () => ctrl.toggle(s),
              ),
            ],
          ],
        ),
      ),
    );
  }
}
