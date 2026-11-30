import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:vardiya_app/core/router/app_routes.dart';
import 'package:vardiya_app/core/theme/app_colors.dart';
import 'package:vardiya_app/core/theme/app_theme.dart';
import 'package:vardiya_app/core/utils/formatters.dart';
import 'package:vardiya_app/core/widgets/widgets.dart';

import '../../data/job_models.dart';
import '../../providers/job_listings_providers.dart';
import '../status.dart';

/// Onay dialogu + DELETE. Başarıda true.
Future<bool> confirmWithdrawApplication(
  BuildContext context,
  WidgetRef ref, {
  required int applicationId,
  String? jobTitle,
}) async {
  final title = jobTitle?.trim();
  final ok = await showConfirmDialog(
    context,
    title: 'Başvuruyu Geri Çek',
    message: '${title == null || title.isEmpty ? 'Bu ilana' : '"$title" ilanına'} yaptığınız başvuruyu geri çekmek '
        'istediğinize emin misiniz?\n\nGeri çektikten sonra aynı ilana yeniden başvurabilirsiniz.',
    confirmLabel: 'Geri Çek',
    destructive: true,
    icon: Icons.undo_rounded,
  );
  if (!ok || !context.mounted) return false;
  try {
    await ref.read(applicationActionsProvider.notifier).withdraw(applicationId);
    if (context.mounted) showSnack(context, 'Başvurunuz geri çekildi.', type: SnackType.success);
    return true;
  } catch (e) {
    if (context.mounted) showSnack(context, e, type: SnackType.error);
    return false;
  }
}

/// Başvurularım listesindeki kart.
class ApplicationCard extends ConsumerWidget {
  const ApplicationCard({super.key, required this.app, required this.onTap});
  final JobApplication app;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final p = context.palette;
    final st = ApplicationStatus.style(app.status, apiLabel: app.statusLabel);
    final busy = ref.watch(applicationActionsProvider).contains(app.id);
    final job = app.job;
    final location = job?.location ?? '';
    return AppCard(
      onTap: onTap,
      padding: EdgeInsets.zero,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        mainAxisAlignment: MainAxisAlignment.spaceBetween,
        children: [
          Padding(
            padding: const EdgeInsets.all(16),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    IconBox(icon: Icons.business_rounded, color: st.color, size: 22, padding: 12),
                    const SizedBox(width: 12),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(app.title,
                              maxLines: 2,
                              overflow: TextOverflow.ellipsis,
                              style: const TextStyle(fontSize: 15, fontWeight: FontWeight.w700)),
                          const SizedBox(height: 2),
                          Text((job?.office.isNotEmpty ?? false) ? job!.office : 'Şirket belirtilmemiş',
                              maxLines: 1, overflow: TextOverflow.ellipsis, style: TextStyle(fontSize: 13, color: p.textMuted)),
                        ],
                      ),
                    ),
                    const SizedBox(width: 8),
                    StatusBadge(label: st.label, color: st.color, icon: st.icon, dense: true),
                  ],
                ),
                const SizedBox(height: 12),
                Row(
                  children: [
                    Icon(Icons.location_on_outlined, size: 15, color: p.textMuted),
                    const SizedBox(width: 4),
                    Expanded(
                      child: Text(location.isEmpty ? 'Konum belirtilmemiş' : location,
                          maxLines: 1, overflow: TextOverflow.ellipsis, style: TextStyle(fontSize: 12, color: p.textMuted)),
                    ),
                    Icon(Icons.calendar_today_outlined, size: 14, color: p.textMuted),
                    const SizedBox(width: 4),
                    Text(Fmt.date(app.appliedAt), style: TextStyle(fontSize: 12, color: p.textMuted)),
                  ],
                ),
              ],
            ),
          ),
          if (app.canWithdraw)
            DecoratedBox(
              decoration: BoxDecoration(border: Border(top: BorderSide(color: p.border))),
              child: TextButton.icon(
                style: TextButton.styleFrom(
                  foregroundColor: AppColors.warning,
                  minimumSize: const Size.fromHeight(44),
                  shape: const RoundedRectangleBorder(
                    borderRadius: BorderRadius.vertical(bottom: Radius.circular(AppRadius.lg)),
                  ),
                ),
                onPressed: busy
                    ? null
                    : () => confirmWithdrawApplication(context, ref, applicationId: app.id, jobTitle: app.title),
                icon: busy
                    ? const SizedBox(width: 16, height: 16, child: CircularProgressIndicator(strokeWidth: 2))
                    : const Icon(Icons.undo_rounded, size: 18),
                label: Text(busy ? 'Geri çekiliyor...' : 'Başvuruyu Geri Çek'),
              ),
            ),
        ],
      ),
    );
  }
}

// ------------------------------------------------------------- zaman çizelgesi

enum _StepState { done, current, pending, failed, skipped }

class _Step {
  const _Step(this.label, this.state, [this.date]);
  final String label;
  final _StepState state;
  final DateTime? date;
}

List<_Step> _buildSteps(JobApplication a) {
  final s = a.status;
  const rejected = ApplicationStatus.rejected;
  const withdrawn = ApplicationStatus.withdrawn;

  if (a.timeline.isNotEmpty) {
    // API zaman çizelgesi. Reddedilen başvuruda tarihsiz adımlar tamamlanmış sayılmaz.
    final steps = <_Step>[
      for (final t in a.timeline)
        _Step(
          t.label.isEmpty ? 'Adım' : t.label,
          t.completed && !(s == rejected && t.date == null) ? _StepState.done : (s == rejected ? _StepState.skipped : _StepState.pending),
          t.date,
        ),
    ];
    if (s == rejected) steps.add(_Step('Reddedildi', _StepState.failed, a.decidedAt));
    if (s == withdrawn) steps.add(const _Step('Geri Çekildi', _StepState.failed));
    return _markCurrent(steps, s);
  }

  final steps = <_Step>[_Step('Başvuru Yapıldı', _StepState.done, a.appliedAt)];
  if (s == withdrawn) {
    steps.add(const _Step('Geri Çekildi', _StepState.failed));
    return steps;
  }
  if (s == rejected) {
    // Reddedilmişse yalnızca gerçekten yaşanan (tarihi olan) adımlar tamamlanmış görünür.
    steps
      ..add(_Step('İnceleniyor', a.reviewedAt != null ? _StepState.done : _StepState.skipped, a.reviewedAt))
      ..add(_Step('Mülakat', a.interviewAt != null ? _StepState.done : _StepState.skipped, a.interviewAt))
      ..add(_Step('Reddedildi', _StepState.failed, a.decidedAt));
    return steps;
  }
  steps
    ..add(_Step('İnceleniyor', s >= 2 && s <= 4 ? _StepState.done : _StepState.pending, a.reviewedAt))
    ..add(_Step('Mülakat', s >= 3 && s <= 4 ? _StepState.done : _StepState.pending, a.interviewAt))
    ..add(_Step(s == 4 ? 'Kabul Edildi' : 'Sonuç', s == 4 ? _StepState.done : _StepState.pending, a.decidedAt));
  return _markCurrent(steps, s);
}

/// Süreç sürüyorsa ilk bekleyen adım "şu an" olarak vurgulanır.
List<_Step> _markCurrent(List<_Step> steps, int status) {
  if (status == ApplicationStatus.rejected || status == ApplicationStatus.withdrawn || status == ApplicationStatus.accepted) {
    return steps;
  }
  final i = steps.indexWhere((e) => e.state == _StepState.pending);
  if (i < 0) return steps;
  return [
    for (var k = 0; k < steps.length; k++)
      k == i ? _Step(steps[k].label, _StepState.current, steps[k].date) : steps[k],
  ];
}

class ApplicationTimeline extends StatelessWidget {
  const ApplicationTimeline({super.key, required this.app});
  final JobApplication app;

  @override
  Widget build(BuildContext context) {
    final steps = _buildSteps(app);
    final p = context.palette;
    return Column(
      children: [
        for (var i = 0; i < steps.length; i++)
          IntrinsicHeight(
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                SizedBox(
                  width: 32,
                  child: Column(
                    children: [
                      _dot(context, steps[i].state),
                      if (i < steps.length - 1)
                        Expanded(
                          child: Container(
                            width: 2,
                            margin: const EdgeInsets.symmetric(vertical: 2),
                            color: steps[i].state == _StepState.done ? AppColors.success.withValues(alpha: 0.5) : p.border,
                          ),
                        ),
                    ],
                  ),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: Padding(
                    padding: EdgeInsets.only(top: 5, bottom: i < steps.length - 1 ? 18 : 0),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          steps[i].label,
                          style: TextStyle(
                            fontWeight: FontWeight.w600,
                            color: switch (steps[i].state) {
                              _StepState.failed => app.status == ApplicationStatus.withdrawn ? p.textMuted : AppColors.error,
                              _StepState.skipped || _StepState.pending => p.textMuted,
                              _ => p.text,
                            },
                          ),
                        ),
                        if (steps[i].date != null)
                          Text(Fmt.dateTime(steps[i].date), style: TextStyle(fontSize: 12, color: p.textMuted))
                        else if (steps[i].state == _StepState.current)
                          Text('Devam ediyor', style: TextStyle(fontSize: 12, color: Theme.of(context).colorScheme.primary))
                        else if (steps[i].state == _StepState.skipped)
                          Text('Bu aşamaya geçilmedi', style: TextStyle(fontSize: 12, color: p.textMuted)),
                      ],
                    ),
                  ),
                ),
              ],
            ),
          ),
      ],
    );
  }

  Widget _dot(BuildContext context, _StepState s) {
    final p = context.palette;
    final (Color bg, Color fg, IconData? icon) = switch (s) {
      _StepState.done => (AppColors.success, Colors.white, Icons.check_rounded),
      _StepState.failed => app.status == ApplicationStatus.withdrawn
          ? (AppColors.neutral, Colors.white, Icons.undo_rounded)
          : (AppColors.error, Colors.white, Icons.close_rounded),
      _StepState.current => (Theme.of(context).colorScheme.primary, Colors.white, Icons.more_horiz_rounded),
      _StepState.skipped => (p.border, p.textMuted, Icons.remove_rounded),
      _StepState.pending => (p.border, p.textMuted, null),
    };
    return Container(
      width: 28,
      height: 28,
      decoration: BoxDecoration(color: bg, shape: BoxShape.circle),
      child: icon == null
          ? Center(child: Container(width: 8, height: 8, decoration: BoxDecoration(color: fg, shape: BoxShape.circle)))
          : Icon(icon, size: 16, color: fg),
    );
  }
}

// ----------------------------------------------------------- detay alt sayfası

Future<void> showApplicationDetailSheet(BuildContext context, JobApplication app) {
  return showAppSheet<void>(
    context,
    title: 'Başvuru Detayı',
    builder: (ctx) => _ApplicationDetail(initial: app),
  );
}

class _ApplicationDetail extends ConsumerWidget {
  const _ApplicationDetail({required this.initial});
  final JobApplication initial;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final detail = ref.watch(applicationDetailProvider(initial.id));
    // Ayrıntı gelene kadar (veya hata olursa) listedeki veri gösterilir.
    final a = detail.value ?? initial;
    final job = a.job ?? initial.job;
    final st = ApplicationStatus.style(a.status, apiLabel: a.statusLabel);
    final busy = ref.watch(applicationActionsProvider).contains(a.id);
    final p = context.palette;

    return Column(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        if (detail.isLoading) const LinearProgressIndicator(minHeight: 2),
        Flexible(
          child: SingleChildScrollView(
            padding: const EdgeInsets.fromLTRB(20, 8, 20, 16),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Container(
                  padding: const EdgeInsets.all(16),
                  decoration: BoxDecoration(
                    color: st.color.withValues(alpha: 0.08),
                    borderRadius: BorderRadius.circular(AppRadius.lg),
                    border: Border.all(color: st.color.withValues(alpha: 0.25)),
                  ),
                  child: Row(
                    children: [
                      IconBox(icon: st.icon, color: st.color, size: 24, padding: 10),
                      const SizedBox(width: 12),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(a.title, style: const TextStyle(fontSize: 16, fontWeight: FontWeight.w700)),
                            if (job != null && job.office.isNotEmpty)
                              Text(job.office, style: TextStyle(fontSize: 13, color: p.textMuted)),
                            const SizedBox(height: 6),
                            StatusBadge(label: st.label, color: st.color, dense: true),
                          ],
                        ),
                      ),
                      if (a.id != 0) Text('#${a.id}', style: TextStyle(color: p.textMuted, fontWeight: FontWeight.w600)),
                    ],
                  ),
                ),
                const SizedBox(height: 20),
                const SectionHeader(title: 'Başvuru Süreci', icon: Icons.timeline_rounded),
                ApplicationTimeline(app: a),
                const SizedBox(height: 16),
                if (job != null) ...[
                  const SectionHeader(title: 'İş Detayları', icon: Icons.work_outline_rounded),
                  if (job.position.isNotEmpty) InfoRow(label: 'Pozisyon', value: job.position, icon: Icons.badge_outlined),
                  if (job.location.isNotEmpty) InfoRow(label: 'Konum', value: job.location, icon: Icons.location_on_outlined),
                  if (job.jobType.isNotEmpty) InfoRow(label: 'Çalışma şekli', value: job.jobType, icon: Icons.schedule_rounded),
                  if (job.experienceLevel.isNotEmpty)
                    InfoRow(label: 'Deneyim', value: job.experienceLevel, icon: Icons.trending_up_rounded),
                  if (job.department != null) InfoRow(label: 'Departman', value: job.department!, icon: Icons.category_outlined),
                  if (job.workingHours != null)
                    InfoRow(label: 'Çalışma saatleri', value: job.workingHours!, icon: Icons.access_time_rounded),
                  if (job.visibleSalary != null)
                    InfoRow(label: 'Maaş aralığı', value: job.visibleSalary!, icon: Icons.payments_outlined),
                  if (job.quantity > 1) InfoRow(label: 'Açık pozisyon', value: '${job.quantity} kişi', icon: Icons.groups_outlined),
                  const SizedBox(height: 12),
                ],
                const SectionHeader(title: 'Başvuru Bilgileri', icon: Icons.assignment_outlined),
                InfoRow(label: 'Başvuru tarihi', value: Fmt.dateTime(a.appliedAt), icon: Icons.calendar_today_outlined),
                if (a.appliedAt != null)
                  InfoRow(label: 'Geçen süre', value: Fmt.relative(a.appliedAt), icon: Icons.hourglass_bottom_rounded),
                if (a.reviewedAt != null)
                  InfoRow(label: 'İncelenme', value: Fmt.dateTime(a.reviewedAt), icon: Icons.visibility_outlined),
                if (a.interviewAt != null)
                  InfoRow(label: 'Mülakat', value: Fmt.dateTime(a.interviewAt), icon: Icons.event_outlined),
                if (a.decidedAt != null) InfoRow(label: 'Karar', value: Fmt.dateTime(a.decidedAt), icon: Icons.gavel_rounded),
                if (a.coverLetter != null) ...[
                  const SizedBox(height: 12),
                  const SectionHeader(title: 'Ön Yazı', icon: Icons.description_outlined),
                  Text(a.coverLetter!, style: const TextStyle(height: 1.5)),
                ],
                if (a.notes != null) ...[
                  const SizedBox(height: 12),
                  InfoBanner(title: 'Notlar', message: a.notes!, color: AppColors.accent, icon: Icons.sticky_note_2_outlined),
                ],
              ],
            ),
          ),
        ),
        Container(
          padding: const EdgeInsets.fromLTRB(20, 12, 20, 16),
          decoration: BoxDecoration(border: Border(top: BorderSide(color: p.border))),
          child: SafeArea(
            top: false,
            child: Row(
              children: [
                if (a.jobId != 0)
                  Expanded(
                    child: SecondaryButton(
                      label: 'İlanı Görüntüle',
                      icon: Icons.visibility_outlined,
                      onPressed: () {
                        final router = GoRouter.of(context);
                        Navigator.pop(context);
                        router.push(AppRoutes.jobDetail(a.jobId));
                      },
                    ),
                  ),
                if (a.jobId != 0 && a.canWithdraw) const SizedBox(width: 12),
                if (a.canWithdraw)
                  Expanded(
                    child: PrimaryButton(
                      label: 'Geri Çek',
                      icon: Icons.undo_rounded,
                      color: AppColors.warning,
                      loading: busy,
                      onPressed: () async {
                        final ok = await confirmWithdrawApplication(context, ref, applicationId: a.id, jobTitle: a.title);
                        if (ok && context.mounted) Navigator.pop(context);
                      },
                    ),
                  ),
              ],
            ),
          ),
        ),
      ],
    );
  }
}
