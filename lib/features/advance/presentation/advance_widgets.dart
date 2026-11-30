import 'package:flutter/material.dart';

import '../../../core/theme/app_colors.dart';
import '../../../core/theme/app_theme.dart';
import '../../../core/utils/formatters.dart';
import '../../../core/widgets/widgets.dart';
import '../data/advance_models.dart';

/// Durum rengi: eski uygulamadaki sırayla (küçük harfli ham `status` üzerinde).
Color advanceStatusColor(String raw) {
  final s = raw.toLowerCase();
  if (s.contains('rejected')) return AppColors.error;
  if (s.contains('approved') || s == 'paid') return AppColors.success;
  if (s.contains('cancelled')) return AppColors.neutral;
  if (AdvanceRequest.isPendingWorkerStatus(s)) return AppColors.accent;
  return AppColors.warning;
}

/// Akış adımları (panel notları 05d §7): Talep → Proje müdürü onayı →
/// Yönetici onayı → Ödeme.
const advanceFlowSteps = ['Talep', 'Proje müdürü onayı', 'Yönetici onayı', 'Ödeme'];

/// Durumdan akış konumu.
///
/// [current]: şu an beklenen adımın indeksi (0–3); [done] tümü tamam;
/// [stopped] reddedildi/iptal (adım bilinmiyor, adım göstergesi gösterilmez).
typedef AdvanceFlowPosition = ({int current, bool done, bool stopped});

AdvanceFlowPosition advanceFlowPosition(String raw) {
  // DOĞRULANMADI: sunucunun ara durum adları bilinmiyor. Bilinenler:
  // pending, pending_worker, approved, paid, rejected, cancelled. PM onayı
  // sonrası ayrı bir durum (ör. `pm_approved`) olup olmadığı doğrulanmadı.
  final s = raw.toLowerCase();
  if (s.contains('rejected') || s.contains('cancel')) return (current: 0, done: false, stopped: true);
  if (s == 'paid' || s == 'completed') return (current: 3, done: true, stopped: false);
  if (AdvanceRequest.isPendingWorkerStatus(s)) return (current: 0, done: false, stopped: false);
  if (s.contains('pm_approved') || s.contains('manager_approved') || s.contains('admin')) {
    return (current: 2, done: false, stopped: false);
  }
  if (s.contains('approved')) return (current: 3, done: false, stopped: false);
  return (current: 1, done: false, stopped: false);
}

/// Yatay adım göstergesi.
class AdvanceFlowIndicator extends StatelessWidget {
  const AdvanceFlowIndicator({super.key, this.status});

  /// null → yalnızca akışı tanıtır (hiçbir adım işaretli değil).
  final String? status;

  @override
  Widget build(BuildContext context) {
    final pos = status == null ? null : advanceFlowPosition(status!);
    final muted = context.palette.textMuted;
    final border = context.palette.border;

    Color colorFor(int i) {
      if (pos == null) return Theme.of(context).colorScheme.primary;
      if (pos.done || i < pos.current) return AppColors.success;
      if (i == pos.current) return AppColors.accent;
      return muted;
    }

    IconData iconFor(int i) {
      if (pos == null) return const [Icons.edit_note_rounded, Icons.person_outline_rounded, Icons.verified_user_outlined, Icons.payments_outlined][i];
      if (pos.done || i < pos.current) return Icons.check_rounded;
      if (i == pos.current) return Icons.more_horiz_rounded;
      return Icons.circle_outlined;
    }

    return Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        for (var i = 0; i < advanceFlowSteps.length; i++)
          Expanded(
            child: Column(
              children: [
                Row(
                  children: [
                    Expanded(
                      child: i == 0
                          ? const SizedBox.shrink()
                          : Container(height: 2, color: pos != null && (pos.done || i <= pos.current) ? AppColors.success.withValues(alpha: 0.5) : border),
                    ),
                    Container(
                      width: 28,
                      height: 28,
                      decoration: BoxDecoration(
                        shape: BoxShape.circle,
                        color: colorFor(i).withValues(alpha: 0.14),
                        border: Border.all(color: colorFor(i).withValues(alpha: 0.6)),
                      ),
                      child: Icon(iconFor(i), size: 16, color: colorFor(i)),
                    ),
                    Expanded(
                      child: i == advanceFlowSteps.length - 1
                          ? const SizedBox.shrink()
                          : Container(height: 2, color: pos != null && (pos.done || i < pos.current) ? AppColors.success.withValues(alpha: 0.5) : border),
                    ),
                  ],
                ),
                const SizedBox(height: 6),
                Padding(
                  padding: const EdgeInsets.symmetric(horizontal: 2),
                  child: Text(
                    advanceFlowSteps[i],
                    textAlign: TextAlign.center,
                    maxLines: 2,
                    style: TextStyle(
                      fontSize: 11,
                      height: 1.2,
                      fontWeight: pos != null && i == pos.current && !pos.done ? FontWeight.w700 : FontWeight.w500,
                      color: pos != null && i > pos.current && !pos.done ? muted : context.palette.text,
                    ),
                  ),
                ),
              ],
            ),
          ),
      ],
    );
  }
}

String advanceAmountText(double amount) => amount <= 0 ? 'Tutar girilmedi' : Fmt.money(amount);

/// Durum kartındaki bekleyen talep kutusu.
class PendingRequestBox extends StatelessWidget {
  const PendingRequestBox({super.key, required this.request});
  final AdvanceRequest request;

  @override
  Widget build(BuildContext context) {
    final pw = request.isPendingWorker;
    final color = pw ? AppColors.accent : AppColors.warning;
    return Container(
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: color.withValues(alpha: 0.08),
        borderRadius: BorderRadius.circular(AppRadius.md),
        border: Border.all(color: color.withValues(alpha: 0.3)),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            children: [
              Icon(pw ? Icons.edit_note_rounded : Icons.hourglass_empty_rounded, color: color),
              const SizedBox(width: 8),
              Expanded(
                child: Text(
                  pw ? 'Form doldurulmalı' : 'Bekleyen talep',
                  style: TextStyle(fontWeight: FontWeight.w700, color: color),
                ),
              ),
              StatusBadge(label: request.label, color: advanceStatusColor(request.status), dense: true),
            ],
          ),
          const SizedBox(height: 8),
          Text(advanceAmountText(request.amount), style: const TextStyle(fontSize: 18, fontWeight: FontWeight.w800)),
          if (request.createdAt != null)
            Text('Talep tarihi: ${Fmt.date(request.createdAt)}', style: TextStyle(fontSize: 12, color: context.palette.textMuted)),
          if (pw) ...[
            const SizedBox(height: 10),
            const InfoBanner(
              color: AppColors.accent,
              message: 'Avans talebiniz için tutar, sebep ve imzalı dilekçe görselini ekleyerek formu tamamlayın.',
            ),
          ] else ...[
            const SizedBox(height: 14),
            AdvanceFlowIndicator(status: request.status),
          ],
        ],
      ),
    );
  }
}

/// Geçmiş listesi kartı.
class AdvanceRequestCard extends StatelessWidget {
  const AdvanceRequestCard({super.key, required this.request});
  final AdvanceRequest request;

  @override
  Widget build(BuildContext context) {
    final r = request;
    final muted = context.palette.textMuted;
    final pos = advanceFlowPosition(r.status);
    final inProgress = !pos.done && !pos.stopped && !r.isPendingWorker;
    return AppCard(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            children: [
              Expanded(
                child: Text(advanceAmountText(r.amount), style: const TextStyle(fontSize: 18, fontWeight: FontWeight.w800)),
              ),
              StatusBadge(label: r.label, color: advanceStatusColor(r.status)),
            ],
          ),
          if (r.reason.isNotEmpty) ...[
            const SizedBox(height: 6),
            Text(r.reason, maxLines: 2, overflow: TextOverflow.ellipsis, style: const TextStyle(fontSize: 14)),
          ],
          const SizedBox(height: 8),
          Row(
            children: [
              Icon(Icons.calendar_today_rounded, size: 14, color: muted),
              const SizedBox(width: 6),
              Text(Fmt.dateLong(r.createdAt), style: TextStyle(fontSize: 12, color: muted)),
            ],
          ),
          if (inProgress) ...[
            const SizedBox(height: 14),
            AdvanceFlowIndicator(status: r.status),
          ],
          if (r.rejectReason != null) ...[
            const SizedBox(height: 10),
            _NoteBox(icon: Icons.cancel_outlined, color: AppColors.error, title: 'Ret sebebi', text: r.rejectReason!),
          ],
          if (r.adminNote != null) ...[
            const SizedBox(height: 10),
            _NoteBox(icon: Icons.comment_outlined, color: AppColors.neutral, title: 'Yönetici notu', text: r.adminNote!),
          ],
        ],
      ),
    );
  }
}

class _NoteBox extends StatelessWidget {
  const _NoteBox({required this.icon, required this.color, required this.title, required this.text});
  final IconData icon;
  final Color color;
  final String title;
  final String text;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.all(10),
      decoration: BoxDecoration(
        color: color.withValues(alpha: 0.08),
        borderRadius: BorderRadius.circular(AppRadius.sm),
      ),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Icon(icon, size: 16, color: color),
          const SizedBox(width: 8),
          Expanded(
            child: Text.rich(
              TextSpan(children: [
                TextSpan(text: '$title: ', style: const TextStyle(fontWeight: FontWeight.w600)),
                TextSpan(text: text),
              ]),
              style: const TextStyle(fontSize: 13, height: 1.35),
            ),
          ),
        ],
      ),
    );
  }
}
