import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:vardiya_app/core/network/api_exception.dart';
import 'package:vardiya_app/core/providers.dart';
import 'package:vardiya_app/core/router/app_routes.dart';
import 'package:vardiya_app/core/theme/app_colors.dart';
import 'package:vardiya_app/core/theme/app_theme.dart';
import 'package:vardiya_app/core/utils/formatters.dart';
import 'package:vardiya_app/core/widgets/widgets.dart';

import '../data/job_models.dart';
import '../providers/job_listings_providers.dart';
import 'status.dart';
import 'widgets/application_widgets.dart';
import 'widgets/common.dart';

/// İlan detayı + başvuru.
class JobDetailScreen extends ConsumerStatefulWidget {
  const JobDetailScreen({super.key, required this.jobId});

  final int jobId;

  @override
  ConsumerState<JobDetailScreen> createState() => _JobDetailScreenState();
}

class _JobDetailScreenState extends ConsumerState<JobDetailScreen> {
  /// Bu oturumda başvuruldu (yanıttaki başvuru varsa o).
  bool _appliedHere = false;
  ApplicationRef? _localApp;

  Future<void> _refresh() async {
    ref.invalidate(appliedJobsProvider);
    ref.invalidate(jobDetailProvider(widget.jobId));
    try {
      await ref.read(jobDetailProvider(widget.jobId).future);
    } catch (_) {
      // Hata ekranda gösterilir.
    }
  }

  Future<void> _apply(JobListing job) async {
    final result = await showAppSheet<_ApplyResult>(
      context,
      title: 'İlana Başvur',
      builder: (ctx) => _ApplySheet(job: job),
    );
    if (result == null || !mounted) return;
    setState(() {
      _appliedHere = true;
      _localApp = result.application?.toRef();
    });
    ref.invalidate(myApplicationsProvider);
    ref.invalidate(appliedJobsProvider);
    if (result.alreadyApplied) {
      showSnack(context, result.message ?? 'Bu ilana daha önce başvurdunuz.', type: SnackType.warning);
    } else {
      showSnack(context, 'Başvurunuz alındı. Durumunu "Başvurularım" sayfasından takip edebilirsiniz.', type: SnackType.success);
      ref.invalidate(jobDetailProvider(widget.jobId));
    }
  }

  Future<void> _withdraw(int applicationId, String title) async {
    final ok = await confirmWithdrawApplication(context, ref, applicationId: applicationId, jobTitle: title);
    if (ok && mounted) {
      setState(() {
        _appliedHere = false;
        _localApp = null;
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    final async = ref.watch(jobDetailProvider(widget.jobId));
    final job = async.value;

    if (job == null) {
      return AppPage(
        title: 'İlan Detayı',
        children: [
          if (async.hasError)
            _errorView(async.error!)
          else
            const LoadingView(message: 'İlan yükleniyor...'),
        ],
      );
    }

    final session = ref.watch(sessionProvider);
    // Misafirde başvurularım listesi hiç çekilmez.
    final canList = session.isAuthenticated && session.permissions.canViewApplications;
    final appliedMap = canList ? ref.watch(appliedJobsProvider).value : null;
    final fromList = appliedMap == null ? null : appliedMap[job.id];

    final apiApp = job.application;
    final app = _localApp ?? (apiApp != null && apiApp.isActive ? apiApp : null) ?? fromList?.toRef();
    final applied = _appliedHere || app != null || (job.hasApplied && (apiApp?.isActive ?? true));

    return AppPage(
      title: job.displayTitle,
      subtitle: job.office.isEmpty ? null : job.office,
      onRefresh: _refresh,
      header: _DetailHeader(job: job),
      bottomBar: _ApplyBar(
        job: job,
        applied: applied,
        app: app,
        onApply: () => _apply(job),
        onWithdraw: app != null && app.canWithdraw ? () => _withdraw(app.id, job.displayTitle) : null,
      ),
      children: [
        if (async.isLoading) const Padding(padding: EdgeInsets.only(bottom: 12), child: LinearProgressIndicator(minHeight: 2)),
        _Section(title: 'İş Tanımı', icon: Icons.description_outlined, text: job.description ?? 'Açıklama bulunamadı.'),
        if (job.requirements != null) _Section(title: 'Aranan Nitelikler', icon: Icons.checklist_rounded, text: job.requirements!),
        if (job.benefits != null) _Section(title: 'Yan Haklar', icon: Icons.card_giftcard_rounded, text: job.benefits!),
        _InfoCard(job: job),
      ],
    );
  }

  Widget _errorView(Object error) {
    final notFound = error is ApiException && error.statusCode == 404;
    if (notFound) {
      return EmptyState(
        icon: Icons.search_off_rounded,
        title: 'İş ilanı bulunamadı',
        message: 'İlan yayından kaldırılmış veya süresi dolmuş olabilir.',
        action: SecondaryButton(
          label: 'İlanlara dön',
          icon: Icons.arrow_back_rounded,
          expanded: false,
          onPressed: () => context.go(AppRoutes.jobs),
        ),
      );
    }
    return ErrorState(error: error, onRetry: () => ref.invalidate(jobDetailProvider(widget.jobId)));
  }
}

class _DetailHeader extends StatelessWidget {
  const _DetailHeader({required this.job});
  final JobListing job;

  @override
  Widget build(BuildContext context) {
    final salary = job.visibleSalary;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Wrap(
          spacing: 6,
          runSpacing: 6,
          children: [
            if (job.isNew) const NewBadge(),
            if (job.location.isNotEmpty) TagChip(icon: Icons.location_on_outlined, label: job.location),
            if (job.jobType.isNotEmpty) TagChip(icon: Icons.schedule_outlined, label: job.jobType),
            if (job.experienceLevel.isNotEmpty) TagChip(icon: Icons.trending_up_rounded, label: job.experienceLevel),
            if (job.department != null) TagChip(icon: Icons.category_outlined, label: job.department!),
          ],
        ),
        if (salary != null || job.quantity > 1) ...[
          const SizedBox(height: 14),
          Row(
            children: [
              if (salary != null)
                Expanded(
                  child: _HighlightBox(icon: Icons.payments_outlined, label: 'Maaş aralığı', value: salary, color: AppColors.success),
                ),
              if (salary != null && job.quantity > 1) const SizedBox(width: 12),
              if (job.quantity > 1)
                Expanded(
                  child: _HighlightBox(
                    icon: Icons.groups_outlined,
                    label: 'Açık pozisyon',
                    value: '${job.quantity} kişi',
                    color: AppColors.info,
                  ),
                ),
            ],
          ),
        ],
      ],
    );
  }
}

class _HighlightBox extends StatelessWidget {
  const _HighlightBox({required this.icon, required this.label, required this.value, required this.color});
  final IconData icon;
  final String label;
  final String value;
  final Color color;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(color: color.withValues(alpha: 0.10), borderRadius: BorderRadius.circular(AppRadius.md)),
      child: Row(
        children: [
          Icon(icon, color: color),
          const SizedBox(width: 10),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(label, style: TextStyle(fontSize: 12, color: context.palette.textMuted)),
                Text(value, style: TextStyle(fontSize: 15, fontWeight: FontWeight.w700, color: color)),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

class _Section extends StatelessWidget {
  const _Section({required this.title, required this.icon, required this.text});
  final String title;
  final IconData icon;
  final String text;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 16),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          SectionHeader(title: title, icon: icon),
          AppCard(child: SelectableText(text, style: const TextStyle(fontSize: 14, height: 1.6))),
        ],
      ),
    );
  }
}

class _InfoCard extends StatelessWidget {
  const _InfoCard({required this.job});
  final JobListing job;

  @override
  Widget build(BuildContext context) {
    final rows = <Widget>[
      if (job.position.isNotEmpty && job.position != job.title)
        InfoRow(label: 'Pozisyon', value: job.position, icon: Icons.badge_outlined),
      if (job.workingHours != null) InfoRow(label: 'Çalışma saatleri', value: job.workingHours!, icon: Icons.access_time_rounded),
      if (job.publishedAt != null) InfoRow(label: 'Yayın tarihi', value: Fmt.date(job.publishedAt), icon: Icons.event_outlined),
      if (job.expiresAt != null) InfoRow(label: 'Son başvuru', value: Fmt.date(job.expiresAt), icon: Icons.event_busy_outlined),
    ];
    if (rows.isEmpty) return const SizedBox.shrink();
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        const SectionHeader(title: 'İlan Bilgileri', icon: Icons.info_outline_rounded),
        AppCard(child: Column(children: rows)),
      ],
    );
  }
}

/// Alt sabit çubuk: giriş çağrısı / yetki açıklaması / başvur / başvuru durumu.
class _ApplyBar extends ConsumerWidget {
  const _ApplyBar({required this.job, required this.applied, required this.app, required this.onApply, required this.onWithdraw});
  final JobListing job;
  final bool applied;
  final ApplicationRef? app;
  final VoidCallback onApply;
  final VoidCallback? onWithdraw;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final session = ref.watch(sessionProvider);
    final busy = app != null && ref.watch(applicationActionsProvider).contains(app!.id);

    Widget child;
    if (!session.isAuthenticated) {
      child = PrimaryButton(
        label: 'Başvurmak için giriş yapın',
        icon: Icons.login_rounded,
        onPressed: () => context.push('${AppRoutes.login}?from=${Uri.encodeComponent(AppRoutes.jobDetail(job.id))}'),
      );
    } else if (applied) {
      final st = app == null ? null : ApplicationStatus.style(app!.status, apiLabel: app!.statusLabel);
      child = Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Container(
            padding: const EdgeInsets.all(12),
            decoration: BoxDecoration(
              color: AppColors.success.withValues(alpha: 0.10),
              borderRadius: BorderRadius.circular(AppRadius.md),
              border: Border.all(color: AppColors.success.withValues(alpha: 0.3)),
            ),
            child: Row(
              children: [
                const Icon(Icons.check_circle_rounded, color: AppColors.success),
                const SizedBox(width: 10),
                const Expanded(
                  child: Text('Bu ilana başvurdunuz', style: TextStyle(fontWeight: FontWeight.w700, color: AppColors.success)),
                ),
                if (st != null) StatusBadge(label: st.label, color: st.color, icon: st.icon, dense: true),
              ],
            ),
          ),
          const SizedBox(height: 10),
          Row(
            children: [
              if (session.permissions.canViewApplications)
                Expanded(
                  child: SecondaryButton(
                    label: 'Başvurularım',
                    icon: Icons.assignment_outlined,
                    onPressed: () => context.go(AppRoutes.myApplications),
                  ),
                ),
              if (session.permissions.canViewApplications && onWithdraw != null) const SizedBox(width: 12),
              if (onWithdraw != null)
                Expanded(
                  child: PrimaryButton(
                    label: 'Geri Çek',
                    icon: Icons.undo_rounded,
                    color: AppColors.warning,
                    loading: busy,
                    onPressed: onWithdraw,
                  ),
                ),
            ],
          ),
        ],
      );
    } else if (!session.permissions.canApplyJobs) {
      child = InfoBanner(
        title: 'Şu anda başvuru yapamazsınız',
        message: session.isPendingWorker
            ? 'İlanlara başvurabilmek için hesabınızın onaylanması gerekiyor. Profil başvurunuz onaylandığında bu ilana başvurabilirsiniz.'
            : 'Hesabınız için ilan başvurusu kapalı. Ayrıntı için destek ekibiyle iletişime geçebilirsiniz.',
        color: AppColors.warning,
        icon: Icons.lock_outline_rounded,
      );
    } else {
      child = PrimaryButton(label: 'Hemen Başvur', icon: Icons.send_rounded, onPressed: onApply);
    }

    return Container(
      decoration: BoxDecoration(
        color: context.palette.card,
        border: Border(top: BorderSide(color: context.palette.border)),
      ),
      child: SafeArea(
        top: false,
        child: MaxWidth(
          child: Padding(padding: const EdgeInsets.fromLTRB(16, 12, 16, 12), child: child),
        ),
      ),
    );
  }
}

// ------------------------------------------------------------ başvuru sayfası

class _ApplyResult {
  const _ApplyResult({this.application, this.alreadyApplied = false, this.message});
  final JobApplication? application;
  final bool alreadyApplied;
  final String? message;
}

/// Sunucunun "zaten başvuruldu" yanıtı: yalnızca kod/HTTP durumu (metin araması yok).
/// DOĞRULANMADI: backend'in bu durumda döndürdüğü `code` değeri bilinmiyor.
bool _isAlreadyApplied(ApiException e) {
  if (e.statusCode == 409) return true;
  final c = e.code?.toLowerCase() ?? '';
  return c.contains('already') || c.contains('duplicate') || c.contains('exists');
}

class _ApplySheet extends ConsumerStatefulWidget {
  const _ApplySheet({required this.job});
  final JobListing job;

  @override
  ConsumerState<_ApplySheet> createState() => _ApplySheetState();
}

class _ApplySheetState extends ConsumerState<_ApplySheet> {
  final _cover = TextEditingController();
  bool _sending = false;
  String? _coverError;

  @override
  void dispose() {
    _cover.dispose();
    super.dispose();
  }

  Future<void> _submit() async {
    setState(() {
      _sending = true;
      _coverError = null;
    });
    try {
      final app = await ref.read(jobListingsRepositoryProvider).apply(widget.job.id, coverLetter: _cover.text);
      if (!mounted) return;
      Navigator.pop(context, _ApplyResult(application: app));
    } on ApiException catch (e) {
      if (!mounted) return;
      if (_isAlreadyApplied(e)) {
        Navigator.pop(context, _ApplyResult(alreadyApplied: true, message: e.message));
        return;
      }
      final field = e.fieldError('cover_letter');
      if (field != null) {
        setState(() {
          _sending = false;
          _coverError = field;
        });
        return;
      }
      if (e.isValidation) {
        // 422 + kod yok: başvurularım listesinde bu ilan varsa "zaten başvurulmuş" say.
        final map = await ref.refresh(appliedJobsProvider.future).catchError((_) => <int, JobApplication>{});
        if (!mounted) return;
        if (map.containsKey(widget.job.id)) {
          Navigator.pop(context, _ApplyResult(alreadyApplied: true, message: e.message));
          return;
        }
      }
      setState(() => _sending = false);
      showSnack(context, e, type: SnackType.error);
    } catch (e) {
      if (!mounted) return;
      setState(() => _sending = false);
      showSnack(context, e, type: SnackType.error);
    }
  }

  @override
  Widget build(BuildContext context) {
    final job = widget.job;
    return SingleChildScrollView(
      padding: const EdgeInsets.fromLTRB(20, 4, 20, 20),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            children: [
              const IconBox(icon: Icons.work_outline_rounded),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(job.displayTitle, style: const TextStyle(fontWeight: FontWeight.w700, fontSize: 15)),
                    if (job.office.isNotEmpty)
                      Text(job.office, style: TextStyle(fontSize: 13, color: context.palette.textMuted)),
                  ],
                ),
              ),
            ],
          ),
          const SizedBox(height: 16),
          AppTextField(
            label: 'Ön yazı (isteğe bağlı)',
            controller: _cover,
            hint: 'Kendinizden ve bu pozisyona neden uygun olduğunuzdan kısaca bahsedin',
            maxLines: 5,
            maxLength: 1000,
            enabled: !_sending,
            errorText: _coverError,
            textCapitalization: TextCapitalization.sentences,
          ),
          PrimaryButton(label: 'Başvuruyu Gönder', icon: Icons.send_rounded, loading: _sending, onPressed: _submit),
        ],
      ),
    );
  }
}
