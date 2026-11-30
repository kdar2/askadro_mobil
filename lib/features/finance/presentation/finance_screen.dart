import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/session/edit_permissions.dart';
import '../../../core/theme/app_colors.dart';
import '../../../core/theme/app_theme.dart';
import '../../../core/utils/formatters.dart';
import '../../../core/widgets/widgets.dart';
import '../data/finance_models.dart';
import '../providers/finance_providers.dart';
import 'finance_widgets.dart';

/// Kazançlarım: aylık çalışma/hakediş özeti, günlük döküm ve ödemeler.
class FinanceScreen extends ConsumerWidget {
  const FinanceScreen({super.key});

  static const _kWorked = 'can_view_worked_hours';
  static const _kExtra = 'can_view_extra_hours';
  static const _kCount = 'can_view_monthly_count';
  static const _kAccounting = 'can_view_accounting';

  Future<void> _refresh(WidgetRef ref, bool accounting) async {
    try {
      await Future.wait([
        ref.refresh(monthlySummaryProvider.future),
        if (accounting) ref.refresh(paymentsProvider.future),
      ]);
    } catch (_) {
      // Hata, ekrandaki durum görünümlerinde gösterilir.
    }
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final month = ref.watch(financeMonthProvider);
    final monthCtrl = ref.read(financeMonthProvider.notifier);
    final permsAsync = ref.watch(editPermissionsProvider);
    final perms = permsAsync.value;
    final summary = ref.watch(monthlySummaryProvider);
    final accounting = perms?.stat(_kAccounting) ?? false;

    return AppPage(
      title: 'Kazançlarım',
      subtitle: 'Aylık çalışma ve hakediş özetiniz',
      maxWidth: Breakpoints.list,
      actions: [
        if (context.isWide)
          HeaderIconButton(
            icon: Icons.refresh_rounded,
            tooltip: 'Yenile',
            onPressed: () => _refresh(ref, accounting),
          ),
      ],
      header: MonthSwitcher(
        month: month,
        loading: summary.isLoading && summary.hasValue,
        onPrevious: monthCtrl.previous,
        onNext: monthCtrl.canGoNext ? monthCtrl.next : null,
        onPick: () async {
          final picked = await showMonthPicker(context, selected: month);
          if (picked != null) monthCtrl.select(picked);
        },
      ),
      onRefresh: () => _refresh(ref, accounting),
      children: [
        if (perms == null)
          const LoadingView()
        else
          AsyncValueView<MonthlySummary>(
            value: summary,
            onRetry: () => ref.invalidate(monthlySummaryProvider),
            data: (s) => _SummaryBody(summary: s, perms: perms),
          ),
      ],
    );
  }
}

class _SummaryBody extends ConsumerWidget {
  const _SummaryBody({required this.summary, required this.perms});
  final MonthlySummary summary;
  final EditPermissions perms;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final s = summary;
    final worked = perms.stat(FinanceScreen._kWorked);
    final extra = perms.stat(FinanceScreen._kExtra);
    final count = perms.stat(FinanceScreen._kCount);
    final accounting = perms.stat(FinanceScreen._kAccounting);
    final anyMonthly = worked || extra || count || accounting;
    final period = '${Fmt.months[s.month - 1]} ${s.year}';

    final workTiles = <Widget>[
      if (count)
        StatTile(icon: Icons.event_available_rounded, value: '${s.totalWorkDays}', label: 'Çalışılan gün'),
      if (worked) ...[
        StatTile(
          icon: Icons.schedule_rounded,
          value: Fmt.hours(s.totalWorkHours),
          label: 'Toplam saat',
          color: AppColors.secondary,
        ),
        StatTile(
          icon: Icons.timelapse_rounded,
          value: Fmt.hours(s.averageDailyHours),
          label: 'Ortalama günlük saat',
          color: AppColors.info,
        ),
      ],
      if (extra)
        StatTile(
          icon: Icons.more_time_rounded,
          value: Fmt.hours(s.extraHours),
          label: s.extraHoursEstimated ? 'Fazla mesai (8 sa üstü, tahmini)' : 'Fazla mesai',
          color: AppColors.accent,
        ),
    ];

    final moneyTiles = <Widget>[
      if (accounting) ...[
        StatTile(icon: Icons.account_balance_wallet_rounded, value: Fmt.money(s.totalEarnings), label: 'Toplam hakediş'),
        StatTile(
          icon: Icons.check_circle_outline_rounded,
          value: Fmt.money(s.totalPaid),
          label: 'Ödenen',
          color: AppColors.success,
        ),
        StatTile(
          icon: Icons.hourglass_bottom_rounded,
          value: Fmt.money(s.remainingPayment),
          label: 'Kalan',
          color: s.remainingPayment > 0 ? AppColors.warning : AppColors.neutral,
        ),
      ],
    ];

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        if (s.viewLocked)
          _LockedCard(message: s.message, period: period)
        else if (!anyMonthly)
          const AppCard(
            child: EmptyState(
              icon: Icons.visibility_off_outlined,
              title: 'Aylık özet görüntülemeye kapalı',
              message: 'Hesabınız için çalışma saati, gün sayısı ve hakediş bilgilerinin görüntülenmesi '
                  'açılmamış. Bilgi almak için yöneticinizle iletişime geçebilirsiniz.',
            ),
          )
        else ...[
          if (accounting) ...[
            SectionHeader(title: 'Hakediş', subtitle: period, icon: Icons.account_balance_wallet_outlined),
            TileGrid(maxColumns: 3, children: moneyTiles),
            const SizedBox(height: 8),
          ],
          if (workTiles.isNotEmpty) ...[
            SectionHeader(title: 'Çalışma', subtitle: period, icon: Icons.work_history_outlined),
            TileGrid(children: workTiles),
            if (extra && s.extraHoursEstimated && s.extraHours > 0)
              Padding(
                padding: const EdgeInsets.only(top: 8),
                child: Text(
                  'Fazla mesai, günlük 8 saati aşan süreler toplanarak hesaplanmıştır.',
                  style: TextStyle(fontSize: 12, color: context.palette.textMuted),
                ),
              ),
            const SizedBox(height: 8),
          ],
          if (worked || accounting) ...[
            const SectionHeader(title: 'Günlük döküm', icon: Icons.calendar_view_day_outlined),
            if (s.daily.isEmpty)
              const AppCard(
                child: EmptyState(
                  icon: Icons.event_busy_outlined,
                  title: 'Kayıt yok',
                  message: 'Bu ay için puantaja yansımış çalışma kaydı bulunmuyor.',
                ),
              )
            else
              DailyBreakdownView(entries: s.daily, showHours: worked, showEarnings: accounting),
            const SizedBox(height: 8),
          ],
          if (accounting) const _PaymentsSection(),
        ],
        _WorkerInfoSection(summary: s),
      ],
    );
  }
}

class _LockedCard extends StatelessWidget {
  const _LockedCard({required this.message, required this.period});
  final String message;
  final String period;

  @override
  Widget build(BuildContext context) {
    return AppCard(
      borderColor: AppColors.accent.withValues(alpha: 0.4),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const IconBox(icon: Icons.lock_clock_outlined, color: AppColors.accent),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text('$period henüz görüntülenemiyor', style: const TextStyle(fontWeight: FontWeight.w700, fontSize: 15)),
                const SizedBox(height: 4),
                Text(
                  message.isNotEmpty
                      ? message
                      : 'Bu ayın çalışma ve hakediş bilgileri puantaj kesinleşince görüntülenebilecek.',
                  style: TextStyle(color: context.palette.textMuted, height: 1.4),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

class _PaymentsSection extends ConsumerWidget {
  const _PaymentsSection();

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final payments = ref.watch(paymentsProvider);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        const SectionHeader(title: 'Ödemeler', icon: Icons.receipt_long_outlined),
        AsyncValueView<List<Payment>>(
          value: payments,
          onRetry: () => ref.invalidate(paymentsProvider),
          loading: const LoadingView(padding: EdgeInsets.all(24)),
          data: (list) => list.isEmpty
              ? const AppCard(
                  child: EmptyState(
                    icon: Icons.receipt_long_outlined,
                    title: 'Ödeme kaydı yok',
                    message: 'Bu ay için kayıtlı bir ödeme bulunmuyor.',
                  ),
                )
              : AppCard(
                  padding: const EdgeInsets.symmetric(vertical: 4),
                  child: Column(
                    children: [
                      for (var i = 0; i < list.length; i++) ...[
                        if (i > 0) const Divider(indent: 16, endIndent: 16),
                        PaymentTile(payment: list[i]),
                      ],
                    ],
                  ),
                ),
        ),
        const SizedBox(height: 8),
      ],
    );
  }
}

/// İşçi bazlı bilgiler: ay kilitli olsa da görünür.
class _WorkerInfoSection extends StatelessWidget {
  const _WorkerInfoSection({required this.summary});
  final MonthlySummary summary;

  @override
  Widget build(BuildContext context) {
    final s = summary;
    final criminal = s.criminalRecordRemainingDays;
    final tiles = <Widget>[
      if (s.annualLeave != null)
        StatTile(
          icon: Icons.beach_access_outlined,
          value: '${s.annualLeave} gün',
          label: 'Yıllık izin',
          color: AppColors.secondary,
        ),
      if (criminal != null)
        StatTile(
          icon: Icons.gavel_rounded,
          value: criminal < 0 ? 'Süresi doldu' : '$criminal gün',
          label: 'Adli sicil belgesi kalan süre',
          color: criminal <= 30 ? AppColors.error : AppColors.info,
        ),
      StatTile(
        icon: s.missingInfoCount > 0 ? Icons.report_gmailerrorred_rounded : Icons.verified_outlined,
        value: s.missingInfoCount > 0 ? '${s.missingInfoCount}' : 'Yok',
        label: 'Eksik bilgi',
        color: s.missingInfoCount > 0 ? AppColors.warning : AppColors.success,
      ),
    ];

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        const SizedBox(height: 8),
        const SectionHeader(title: 'Genel bilgiler', icon: Icons.badge_outlined),
        TileGrid(maxColumns: 3, children: tiles),
        if (s.missingFields.isNotEmpty) ...[
          const SizedBox(height: 12),
          InfoBanner(
            color: AppColors.warning,
            icon: Icons.warning_amber_rounded,
            title: 'Tamamlanması gereken bilgiler',
            message: s.missingFields.join(', '),
          ),
        ],
      ],
    );
  }
}
