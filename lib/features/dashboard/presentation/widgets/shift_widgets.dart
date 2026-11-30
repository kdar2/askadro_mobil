import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:vardiya_app/core/router/app_routes.dart';
import 'package:vardiya_app/core/theme/app_colors.dart';
import 'package:vardiya_app/core/theme/app_theme.dart';
import 'package:vardiya_app/core/utils/formatters.dart';
import 'package:vardiya_app/core/widgets/widgets.dart';
import 'package:vardiya_app/features/job_listings/presentation/status.dart';

import '../../data/dashboard_models.dart';
import '../../providers/dashboard_providers.dart';

String _hm(({int h, int m})? t) => t == null ? '' : '${t.h.toString().padLeft(2, '0')}:${t.m.toString().padLeft(2, '0')}';

/// "09:00 – 18:00" (bitiş yoksa yalnız başlangıç).
String shiftTimeRange(ShiftJob j) {
  final s = j.start == null ? '' : (j.date != null ? Fmt.time(j.at(j.start)) : _hm(j.start));
  final e = j.end == null ? '' : (j.date != null ? Fmt.time(j.at(j.end)) : _hm(j.end));
  if (s.isEmpty) return e.isEmpty ? '-' : e;
  return e.isEmpty ? s : '$s – $e';
}

String shiftDateText(ShiftJob j) {
  if (j.date == null) return j.dateRaw ?? '-';
  final day = Fmt.dayName(j.date);
  return '${Fmt.dateLong(j.date)}, ${day.isEmpty ? '' : day[0].toUpperCase() + day.substring(1)}';
}

/// QR ekranına git; dönüşte ana sayfa verisini yenile (tam ekran spinner yok).
/// Yönlendirici ve kapsayıcı baştan alınır: çağıran alt sayfa kapanmış olabilir.
Future<void> openQr(BuildContext context, ShiftJob job, {required bool checkIn, bool closeSheet = false}) async {
  final router = GoRouter.of(context);
  final container = ProviderScope.containerOf(context, listen: false);
  if (closeSheet) Navigator.pop(context);
  await router.push('${AppRoutes.qr}?job=${job.id}&mode=${checkIn ? 'in' : 'out'}');
  container.invalidate(dashboardProvider);
  container.invalidate(workerJobsProvider);
}

/// Teklif kabul/ret düğmeleri (ret onay ister). Yükleme yalnızca bu vardiyada.
class OfferActions extends ConsumerWidget {
  const OfferActions({super.key, required this.job, this.onDone});
  final ShiftJob job;
  final VoidCallback? onDone;

  Future<void> _run(BuildContext context, WidgetRef ref, int status) async {
    if (status == 0) {
      final ok = await showConfirmDialog(
        context,
        title: 'Teklifi Reddet',
        message: '${job.companyName.isEmpty ? 'Bu' : '${job.companyName} için'} vardiya teklifini reddetmek istediğinize emin misiniz?',
        confirmLabel: 'Reddet',
        destructive: true,
        icon: Icons.warning_amber_rounded,
      );
      if (!ok || !context.mounted) return;
    }
    try {
      await ref.read(shiftActionProvider.notifier).change(job.id, status);
      if (!context.mounted) return;
      showSnack(
        context,
        status == 1 ? 'Vardiya teklifi kabul edildi.' : 'Vardiya teklifi reddedildi.',
        type: status == 1 ? SnackType.success : SnackType.info,
      );
      onDone?.call();
    } catch (e) {
      if (context.mounted) showSnack(context, e, type: SnackType.error);
    }
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final busy = ref.watch(shiftActionProvider)[job.id];
    final rejecting = busy == 0;
    return Row(
      children: [
        Expanded(
          child: OutlinedButton.icon(
            style: OutlinedButton.styleFrom(
              foregroundColor: AppColors.error,
              side: BorderSide(color: AppColors.error.withValues(alpha: 0.5)),
            ),
            onPressed: busy != null ? null : () => _run(context, ref, 0),
            icon: rejecting
                ? const SizedBox(width: 18, height: 18, child: CircularProgressIndicator(strokeWidth: 2, color: AppColors.error))
                : const Icon(Icons.close_rounded, size: 20),
            label: const Text('Reddet'),
          ),
        ),
        const SizedBox(width: 12),
        Expanded(
          flex: 2,
          child: PrimaryButton(
            label: 'Kabul Et',
            icon: Icons.check_rounded,
            color: AppColors.success,
            loading: busy == 1,
            onPressed: busy != null ? null : () => _run(context, ref, 1),
          ),
        ),
      ],
    );
  }
}

/// Kısa bilgi satırı: ikon + metin.
class _Meta extends StatelessWidget {
  const _Meta(this.icon, this.text);
  final IconData icon;
  final String text;

  @override
  Widget build(BuildContext context) {
    final p = context.palette;
    return Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        Icon(icon, size: 15, color: p.textMuted),
        const SizedBox(width: 4),
        Flexible(child: Text(text, overflow: TextOverflow.ellipsis, style: TextStyle(fontSize: 13, color: p.textMuted))),
      ],
    );
  }
}

String _subtitle(ShiftJob j) => [j.department, j.position].whereType<String>().where((e) => e.isNotEmpty).join(' · ');

/// Bekleyen teklif kartı.
class OfferCard extends StatelessWidget {
  const OfferCard({super.key, required this.job});
  final ShiftJob job;

  @override
  Widget build(BuildContext context) {
    final st = ShiftStatus.style(job.phase);
    final sub = _subtitle(job);
    return AppCard(
      onTap: () => showShiftSheet(context, job),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              const IconBox(icon: Icons.business_rounded, color: AppColors.accent),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(job.companyName.isEmpty ? 'Vardiya' : job.companyName,
                        style: const TextStyle(fontSize: 15, fontWeight: FontWeight.w700)),
                    if (sub.isNotEmpty)
                      Text(sub, style: TextStyle(fontSize: 13, color: context.palette.textMuted)),
                  ],
                ),
              ),
              StatusBadge(label: st.label, color: st.color, icon: st.icon, dense: true),
            ],
          ),
          const SizedBox(height: 12),
          Wrap(
            spacing: 16,
            runSpacing: 6,
            children: [
              _Meta(Icons.calendar_today_rounded, shiftDateText(job)),
              _Meta(Icons.schedule_rounded, shiftTimeRange(job)),
            ],
          ),
          const SizedBox(height: 14),
          OfferActions(job: job),
        ],
      ),
    );
  }
}

/// Liste satırı (yaklaşan / geçmiş vardiyalar).
class ShiftRow extends StatelessWidget {
  const ShiftRow({super.key, required this.job});
  final ShiftJob job;

  @override
  Widget build(BuildContext context) {
    final p = context.palette;
    final st = ShiftStatus.style(job.phase);
    final sub = _subtitle(job);
    return AppCard(
      padding: const EdgeInsets.all(12),
      onTap: () => showShiftSheet(context, job),
      child: Row(
        children: [
          Container(
            width: 52,
            padding: const EdgeInsets.symmetric(vertical: 8),
            decoration: BoxDecoration(color: st.color.withValues(alpha: 0.10), borderRadius: BorderRadius.circular(AppRadius.md)),
            child: Column(
              children: [
                Text(job.date == null ? '-' : '${job.date!.day}',
                    style: TextStyle(fontSize: 18, fontWeight: FontWeight.w800, color: st.color)),
                Text(job.date == null ? '' : Fmt.dateShort(job.date).replaceAll(RegExp(r'^\d+\s*'), ''),
                    style: TextStyle(fontSize: 11, color: st.color)),
              ],
            ),
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(job.companyName.isEmpty ? 'Vardiya' : job.companyName,
                    maxLines: 1, overflow: TextOverflow.ellipsis, style: const TextStyle(fontWeight: FontWeight.w700)),
                if (sub.isNotEmpty)
                  Text(sub, maxLines: 1, overflow: TextOverflow.ellipsis, style: TextStyle(fontSize: 12, color: p.textMuted)),
                const SizedBox(height: 4),
                _Meta(Icons.schedule_rounded, shiftTimeRange(job)),
              ],
            ),
          ),
          const SizedBox(width: 8),
          StatusBadge(label: st.label, color: st.color, dense: true),
        ],
      ),
    );
  }
}

/// Vardiya ayrıntısı alt sayfası.
Future<void> showShiftSheet(BuildContext context, ShiftJob job) {
  return showAppSheet<void>(context, title: 'Vardiya Detayı', builder: (ctx) => _ShiftDetail(job: job));
}

class _ShiftDetail extends ConsumerWidget {
  const _ShiftDetail({required this.job});
  final ShiftJob job;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final st = ShiftStatus.style(job.phase);
    final now = DateTime.now();
    return SingleChildScrollView(
      padding: const EdgeInsets.fromLTRB(20, 4, 20, 20),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            children: [
              IconBox(icon: Icons.business_rounded, color: st.color),
              const SizedBox(width: 12),
              Expanded(
                child: Text(job.companyName.isEmpty ? 'Vardiya' : job.companyName,
                    style: const TextStyle(fontSize: 17, fontWeight: FontWeight.w700)),
              ),
              StatusBadge(label: st.label, color: st.color, icon: st.icon, dense: true),
            ],
          ),
          const SizedBox(height: 12),
          if (job.officeName != null) InfoRow(label: 'İş yeri', value: job.officeName!, icon: Icons.apartment_rounded),
          if (job.department != null) InfoRow(label: 'Departman', value: job.department!, icon: Icons.category_outlined),
          if (job.position.isNotEmpty) InfoRow(label: 'Ünvan', value: job.position, icon: Icons.badge_outlined),
          InfoRow(label: 'Tarih', value: shiftDateText(job), icon: Icons.calendar_today_rounded),
          InfoRow(label: 'Saat', value: shiftTimeRange(job), icon: Icons.schedule_rounded),
          if (job.entry != null) InfoRow(label: 'Giriş', value: _hm(job.entry), icon: Icons.login_rounded),
          if (job.exit != null) InfoRow(label: 'Çıkış', value: _hm(job.exit), icon: Icons.logout_rounded),
          if (job.address != null) InfoRow(label: 'Adres', value: job.address!, icon: Icons.place_outlined),
          if (job.status == 2 && (job.totalPayment ?? job.price) != null)
            InfoRow(label: 'Kazanç', value: Fmt.money(job.totalPayment ?? job.price), icon: Icons.payments_outlined),
          if (job.notes != null) ...[
            const SizedBox(height: 8),
            InfoBanner(title: 'Not', message: job.notes!, color: AppColors.accent, icon: Icons.sticky_note_2_outlined),
          ],
          if (job.phase == ShiftPhase.awaitingApproval) ...[
            const SizedBox(height: 12),
            const InfoBanner(
              title: 'Onay bekliyor',
              message: 'Giriş ve çıkışınız kaydedildi. Vardiya, yetkili onayladığında puantajınıza yansıyacak.',
              color: AppColors.warning,
              icon: Icons.hourglass_top_rounded,
            ),
          ],
          const SizedBox(height: 16),
          if (job.status == 0)
            OfferActions(job: job, onDone: () => Navigator.of(context).maybePop())
          else if (job.canCheckOut)
            GradientButton(
              label: 'Çıkış Yap',
              icon: Icons.logout_rounded,
              gradient: AppColors.accentGradient,
              onPressed: () => openQr(context, job, checkIn: false, closeSheet: true),
            )
          else if (job.canCheckIn && (job.date == null || job.isToday(now)))
            GradientButton(
              label: 'İşe Giriş Yap',
              icon: Icons.login_rounded,
              onPressed: () => openQr(context, job, checkIn: true, closeSheet: true),
            ),
        ],
      ),
    );
  }
}
