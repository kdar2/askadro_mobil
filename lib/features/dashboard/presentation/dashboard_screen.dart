import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:vardiya_app/core/router/app_routes.dart';
import 'package:vardiya_app/core/session/edit_permissions.dart';
import 'package:vardiya_app/core/theme/app_colors.dart';
import 'package:vardiya_app/core/theme/app_theme.dart';
import 'package:vardiya_app/core/utils/formatters.dart';
import 'package:vardiya_app/core/widgets/widgets.dart';
import 'package:vardiya_app/features/job_listings/presentation/status.dart';
import 'package:vardiya_app/features/job_listings/presentation/widgets/common.dart';
import 'package:vardiya_app/features/notifications/providers/unread_count_provider.dart';

import '../data/dashboard_models.dart';
import '../providers/dashboard_providers.dart';
import 'widgets/shift_widgets.dart';

String _cap(String s) => s.isEmpty ? s : s[0].toUpperCase() + s.substring(1);

/// Onaylı çalışanın ana sayfası.
class DashboardScreen extends ConsumerWidget {
  const DashboardScreen({super.key});

  static String _greeting(DateTime now) {
    final h = now.hour;
    if (h >= 5 && h < 12) return 'Günaydın';
    if (h >= 12 && h < 18) return 'İyi günler';
    return 'İyi akşamlar';
  }

  Future<void> _refresh(WidgetRef ref) async {
    ref.invalidate(workerJobsProvider);
    ref.invalidate(editPermissionsProvider);
    ref.invalidate(dashboardProvider);
    try {
      await ref.read(dashboardProvider.future);
    } catch (_) {
      // Hata ekranda gösterilir.
    }
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final now = DateTime.now();
    final async = ref.watch(dashboardProvider);
    final unread = ref.watch(unreadNotificationsCountProvider);

    return AppPage(
      title: _greeting(now),
      subtitle: '${_cap(Fmt.dayName(now))}, ${Fmt.dateLong(now)}',
      maxWidth: Breakpoints.list,
      onRefresh: () => _refresh(ref),
      actions: [
        if (context.isWide) HeaderIconButton(icon: Icons.refresh_rounded, tooltip: 'Yenile', onPressed: () => _refresh(ref)),
        if (context.isWide)
          HeaderIconButton(
            icon: Icons.notifications_none_rounded,
            tooltip: 'Bildirimler',
            badge: unread,
            onPressed: () => context.go(AppRoutes.notifications),
          ),
      ],
      children: [
        if (async.isLoading && async.hasValue)
          const Padding(padding: EdgeInsets.only(bottom: 12), child: LinearProgressIndicator(minHeight: 2)),
        AsyncValueView<DashboardData>(
          value: async,
          onRetry: () => ref.invalidate(dashboardProvider),
          data: (d) => _Body(data: d, now: now),
        ),
      ],
    );
  }
}

class _Body extends StatelessWidget {
  const _Body({required this.data, required this.now});
  final DashboardData data;
  final DateTime now;

  @override
  Widget build(BuildContext context) {
    final current = _CurrentShiftCard(job: data.currentShift(now), now: now);
    final offers = _Offers(jobs: data.pending);
    final summary = _Summary(summary: data.summary, now: now);
    const history = _ShiftHistory();

    return LayoutBuilder(
      builder: (context, c) {
        if (c.maxWidth >= 840) {
          return Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Expanded(flex: 3, child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [current, offers])),
                  const SizedBox(width: 20),
                  Expanded(flex: 2, child: summary),
                ],
              ),
              const SizedBox(height: 8),
              history,
            ],
          );
        }
        return Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [current, offers, summary, history],
        );
      },
    );
  }
}

// ---------------------------------------------------- bugünkü / sıradaki vardiya

class _CurrentShiftCard extends StatelessWidget {
  const _CurrentShiftCard({required this.job, required this.now});
  final ShiftJob? job;
  final DateTime now;

  @override
  Widget build(BuildContext context) {
    final j = job;
    final p = context.palette;
    if (j == null) {
      return Padding(
        padding: const EdgeInsets.only(bottom: 20),
        child: AppCard(
          child: Row(
            children: [
              IconBox(icon: Icons.event_available_rounded, color: p.textMuted),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    const Text('Yaklaşan vardiyanız yok', style: TextStyle(fontWeight: FontWeight.w700)),
                    Text('Size yeni bir vardiya atandığında burada görünecek.', style: TextStyle(fontSize: 13, color: p.textMuted)),
                  ],
                ),
              ),
            ],
          ),
        ),
      );
    }

    final st = ShiftStatus.style(j.phase);
    final today = j.date == null || j.isToday(now);
    final sub = [j.department, j.position].whereType<String>().where((e) => e.isNotEmpty).join(' · ');

    Widget? action;
    if (j.canCheckOut) {
      action = GradientButton(
        label: 'Çıkış Yap',
        icon: Icons.logout_rounded,
        gradient: AppColors.accentGradient,
        onPressed: () => openQr(context, j, checkIn: false),
      );
    } else if (j.canCheckIn && today) {
      action = GradientButton(
        label: 'İşe Giriş Yap',
        icon: Icons.login_rounded,
        onPressed: () => openQr(context, j, checkIn: true),
      );
    } else if (j.canCheckIn) {
      action = const InfoBanner(message: 'Giriş, vardiya gününde QR kod okutularak yapılabilir.', icon: Icons.schedule_rounded);
    } else if (j.phase == ShiftPhase.awaitingApproval) {
      action = const InfoBanner(
        message: 'Giriş ve çıkışınız kaydedildi. Vardiya, yetkili onayladığında puantajınıza yansıyacak.',
        color: AppColors.warning,
        icon: Icons.hourglass_top_rounded,
      );
    }

    return Padding(
      padding: const EdgeInsets.only(bottom: 20),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          SectionHeader(
            title: today ? 'Bugünkü Vardiyanız' : 'Sıradaki Vardiyanız',
            icon: Icons.work_history_rounded,
          ),
          AppCard(
            borderColor: st.color.withValues(alpha: 0.35),
            onTap: () => showShiftSheet(context, j),
            padding: const EdgeInsets.all(18),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Row(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    IconBox(icon: Icons.business_rounded, color: st.color, size: 26, padding: 12),
                    const SizedBox(width: 14),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(j.companyName.isEmpty ? 'Vardiya' : j.companyName,
                              style: const TextStyle(fontSize: 18, fontWeight: FontWeight.w800)),
                          if (sub.isNotEmpty) Text(sub, style: TextStyle(fontSize: 13, color: p.textMuted)),
                        ],
                      ),
                    ),
                    StatusBadge(label: st.label, color: st.color, icon: st.icon, dense: true),
                  ],
                ),
                const SizedBox(height: 16),
                Row(
                  children: [
                    Expanded(child: _InfoTile(icon: Icons.calendar_today_rounded, label: 'Tarih', value: shiftDateText(j))),
                    const SizedBox(width: 12),
                    Expanded(child: _InfoTile(icon: Icons.schedule_rounded, label: 'Saat', value: shiftTimeRange(j))),
                  ],
                ),
                if (j.entry != null) ...[
                  const SizedBox(height: 12),
                  Row(
                    children: [
                      Expanded(
                        child: _InfoTile(
                          icon: Icons.login_rounded,
                          label: 'Giriş',
                          value: Fmt.time(DateTime(0, 1, 1, j.entry!.h, j.entry!.m)),
                          color: AppColors.success,
                        ),
                      ),
                      const SizedBox(width: 12),
                      Expanded(
                        child: _InfoTile(
                          icon: Icons.logout_rounded,
                          label: 'Çıkış',
                          value: j.exit == null ? '-' : Fmt.time(DateTime(0, 1, 1, j.exit!.h, j.exit!.m)),
                          color: AppColors.warning,
                        ),
                      ),
                    ],
                  ),
                ],
                if (action != null) ...[const SizedBox(height: 16), action],
              ],
            ),
          ),
        ],
      ),
    );
  }
}

class _InfoTile extends StatelessWidget {
  const _InfoTile({required this.icon, required this.label, required this.value, this.color});
  final IconData icon;
  final String label;
  final String value;
  final Color? color;

  @override
  Widget build(BuildContext context) {
    final p = context.palette;
    final c = color ?? Theme.of(context).colorScheme.primary;
    return Container(
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(color: c.withValues(alpha: 0.07), borderRadius: BorderRadius.circular(AppRadius.md)),
      child: Row(
        children: [
          Icon(icon, size: 18, color: c),
          const SizedBox(width: 8),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(label, style: TextStyle(fontSize: 11, color: p.textMuted)),
                Text(value, style: const TextStyle(fontSize: 14, fontWeight: FontWeight.w600)),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

// ------------------------------------------------------------- bekleyen teklifler

class _Offers extends StatelessWidget {
  const _Offers({required this.jobs});
  final List<ShiftJob> jobs;

  @override
  Widget build(BuildContext context) {
    if (jobs.isEmpty) return const SizedBox.shrink();
    return Padding(
      padding: const EdgeInsets.only(bottom: 20),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          SectionHeader(
            title: 'Bekleyen Vardiya Teklifleri',
            subtitle: 'Kabul ettiğiniz vardiyalar takviminize eklenir',
            icon: Icons.pending_actions_rounded,
            trailing: StatusBadge(label: '${jobs.length}', color: AppColors.accent),
          ),
          for (var i = 0; i < jobs.length; i++) ...[
            if (i > 0) const SizedBox(height: 12),
            OfferCard(job: jobs[i]),
          ],
        ],
      ),
    );
  }
}

// ------------------------------------------------------------------ aylık özet

class _Summary extends ConsumerWidget {
  const _Summary({required this.summary, required this.now});
  final DashboardSummary summary;
  final DateTime now;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    // İzinler yüklenene kadar ay bazlı kutular gizli (güvenli varsayılan).
    final perms = ref.watch(editPermissionsProvider).value;
    bool can(String k) => perms?.stat(k) ?? false;
    final s = summary;

    final monthTiles = <Widget>[
      if (can('can_view_monthly_count') && s.workDays != null)
        StatTile(icon: Icons.calendar_month_rounded, value: Fmt.number(s.workDays), label: 'Çalışılan gün'),
      if (can('can_view_worked_hours') && s.workHours != null)
        StatTile(icon: Icons.schedule_rounded, value: Fmt.hours(s.workHours), label: 'Çalışma saati', color: AppColors.info),
      if (can('can_view_extra_hours') && s.extraHours != null)
        StatTile(icon: Icons.more_time_rounded, value: Fmt.hours(s.extraHours), label: 'Ek mesai', color: AppColors.accent),
      if (can('can_view_accounting') && s.totalPayment != null)
        StatTile(icon: Icons.payments_rounded, value: Fmt.money(s.totalPayment), label: 'Bu ayki kazanç', color: AppColors.success),
    ];
    final anyMonthPerm = EditPermissions.statKeys.any(can);

    final cr = s.criminalRecordDays;
    final crColor = cr == null
        ? AppColors.neutral
        : cr <= 30
            ? AppColors.error
            : cr <= 90
                ? AppColors.warning
                : AppColors.success;
    final missing = s.missingInfoCount;

    final workerTiles = <Widget>[
      if (s.annualLeave != null)
        StatTile(icon: Icons.beach_access_rounded, value: '${s.annualLeave} gün', label: 'Yıllık izin', color: AppColors.info),
      StatTile(
        icon: Icons.verified_user_rounded,
        value: cr == null ? '-' : '$cr gün',
        label: 'Adli sicil geçerlilik',
        color: crColor,
      ),
      if (missing != null)
        StatTile(
          icon: missing > 0 ? Icons.error_outline_rounded : Icons.check_circle_outline_rounded,
          value: missing > 0 ? '$missing' : 'Tamam',
          label: missing > 0 ? 'Eksik bilgi' : 'Bilgileriniz tam',
          color: missing > 0 ? AppColors.warning : AppColors.success,
          onTap: missing > 0 ? () => context.go(AppRoutes.profile) : null,
        ),
    ];

    return Padding(
      padding: const EdgeInsets.only(bottom: 20),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          SectionHeader(title: 'Aylık Özet', subtitle: _cap(Fmt.monthYear(now)), icon: Icons.insights_rounded),
          if (s.viewLocked && anyMonthPerm) ...[
            InfoBanner(
              title: 'Bu ayın özeti henüz kesinleşmedi',
              message: s.lockedMessage ?? 'Aylık çalışma bilgileriniz puantaj onaylandığında görüntülenecek.',
              color: AppColors.warning,
              icon: Icons.lock_clock_rounded,
            ),
            const SizedBox(height: 12),
          ] else if (monthTiles.isNotEmpty) ...[
            GridRows(columns: 2, children: monthTiles),
            const SizedBox(height: 12),
          ],
          GridRows(columns: 2, children: workerTiles),
        ],
      ),
    );
  }
}

// ---------------------------------------------------------- vardiya geçmişi

class _ShiftHistory extends ConsumerWidget {
  const _ShiftHistory();

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final q = ref.watch(shiftQueryProvider);
    final ctrl = ref.read(shiftQueryProvider.notifier);
    final async = ref.watch(workerJobsProvider);
    final cols = context.gridColumns(max: 2);

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        SectionHeader(
          title: 'Vardiyalarım',
          icon: Icons.event_note_rounded,
          trailing: Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              IconButton(
                tooltip: 'Önceki ay',
                onPressed: () => ctrl.shiftMonth(-1),
                icon: const Icon(Icons.chevron_left_rounded),
              ),
              Text(_cap(Fmt.monthYear(q.month)), style: const TextStyle(fontWeight: FontWeight.w600)),
              IconButton(
                tooltip: 'Sonraki ay',
                onPressed: () => ctrl.shiftMonth(1),
                icon: const Icon(Icons.chevron_right_rounded),
              ),
            ],
          ),
        ),
        SingleChildScrollView(
          scrollDirection: Axis.horizontal,
          child: Row(
            children: [
              for (final f in ShiftFilter.values) ...[
                if (f != ShiftFilter.values.first) const SizedBox(width: 8),
                ToggleChip(label: f.label, selected: q.filter == f, onTap: () => ctrl.setFilter(f)),
              ],
            ],
          ),
        ),
        const SizedBox(height: 12),
        if (async.isLoading && async.hasValue)
          const Padding(padding: EdgeInsets.only(bottom: 8), child: LinearProgressIndicator(minHeight: 2)),
        AsyncValueView(
          value: async,
          onRetry: () => ref.invalidate(workerJobsProvider),
          loading: const LoadingView(padding: EdgeInsets.all(24)),
          data: (data) {
            if (data.isEmpty && !data.hasMore) {
              return const EmptyState(
                icon: Icons.event_busy_rounded,
                title: 'Vardiya bulunamadı',
                message: 'Seçili ay ve filtre için vardiya kaydı yok.',
              );
            }
            return Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                GridRows(columns: cols, children: [for (final j in data.items) ShiftRow(job: j)]),
                PagedFooter(state: data, onLoadMore: () => ref.read(workerJobsProvider.notifier).loadMore()),
              ],
            );
          },
        ),
      ],
    );
  }
}
