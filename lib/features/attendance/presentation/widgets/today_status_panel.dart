import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../../core/theme/app_colors.dart';
import '../../../../core/theme/app_theme.dart';
import '../../../../core/utils/formatters.dart';
import '../../../../core/widgets/widgets.dart';
import '../../data/attendance_models.dart';
import '../../providers/attendance_providers.dart';

/// Bugünkü atama(lar) ve giriş/çıkış durumu.
class TodayStatusPanel extends ConsumerWidget {
  const TodayStatusPanel({super.key, this.highlightJobId});

  /// Dashboard'dan gelinen vardiya (vurgulanır).
  final int? highlightJobId;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final status = ref.watch(todayStatusProvider);
    final date = status.value?.date ?? DateTime.now();
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        SectionHeader(
          title: 'Bugünkü Vardiya',
          subtitle: '${Fmt.dateLong(date)}, ${Fmt.dayName(date)}',
          icon: Icons.today_rounded,
        ),
        AsyncValueView<TodayStatus>(
          value: status,
          onRetry: () => ref.invalidate(todayStatusProvider),
          loading: const AppCard(child: LoadingView(padding: EdgeInsets.all(24))),
          data: (s) {
            if (!s.hasAssignments) return const _NoAssignmentCard();
            return Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                for (final a in s.assignments) ...[
                  _AssignmentCard(assignment: a, highlighted: a.id == highlightJobId),
                  const SizedBox(height: 12),
                ],
              ],
            );
          },
        ),
      ],
    );
  }
}

class _AssignmentCard extends StatelessWidget {
  const _AssignmentCard({required this.assignment, required this.highlighted});
  final TodayAssignment assignment;
  final bool highlighted;

  (String, Color, IconData) get _badge {
    final a = assignment;
    if (a.isCompleted) return ('Tamamlandı', AppColors.success, Icons.done_all_rounded);
    if (a.hasEntry) return ('Giriş yapıldı', AppColors.info, Icons.login_rounded);
    if (a.canCheckIn) return ('Giriş bekleniyor', AppColors.accent, Icons.schedule_rounded);
    return ('Bekliyor', AppColors.neutral, Icons.hourglass_empty_rounded);
  }

  @override
  Widget build(BuildContext context) {
    final a = assignment;
    final (label, color, icon) = _badge;
    final sub = [
      if (a.officeName.isNotEmpty && a.officeName != a.title) a.officeName,
      if (a.departmentName.isNotEmpty) a.departmentName,
    ].join(' · ');
    return AppCard(
      borderColor: highlighted ? Theme.of(context).colorScheme.primary.withValues(alpha: 0.6) : null,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              const IconBox(icon: Icons.business_rounded),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(a.title, style: const TextStyle(fontSize: 15, fontWeight: FontWeight.w700)),
                    if (sub.isNotEmpty)
                      Text(sub, style: TextStyle(fontSize: 12, color: context.palette.textMuted)),
                  ],
                ),
              ),
              const SizedBox(width: 8),
              StatusBadge(label: label, color: color, icon: icon, dense: true),
            ],
          ),
          const SizedBox(height: 12),
          InfoRow(label: 'Vardiya saatleri', value: shiftRange(a.scheduledStart, a.scheduledEnd), icon: Icons.schedule_rounded),
          const SizedBox(height: 8),
          Row(
            children: [
              Expanded(child: _TimeTile(label: 'Giriş', value: attendanceTime(a.entryTime), icon: Icons.login_rounded, color: AppColors.success)),
              const SizedBox(width: 10),
              Expanded(child: _TimeTile(label: 'Çıkış', value: attendanceTime(a.exitTime), icon: Icons.logout_rounded, color: AppColors.warning)),
            ],
          ),
          if (a.totalWorkTime != null && a.isCompleted) ...[
            const SizedBox(height: 8),
            InfoRow(label: 'Toplam süre', value: a.totalWorkTime!, icon: Icons.timelapse_rounded),
          ],
        ],
      ),
    );
  }
}

class _TimeTile extends StatelessWidget {
  const _TimeTile({required this.label, required this.value, required this.icon, required this.color});
  final String label;
  final String value;
  final IconData icon;
  final Color color;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        color: color.withValues(alpha: 0.08),
        borderRadius: BorderRadius.circular(AppRadius.md),
        border: Border.all(color: color.withValues(alpha: 0.3)),
      ),
      child: Row(
        children: [
          Icon(icon, color: color, size: 20),
          const SizedBox(width: 8),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(label, style: TextStyle(fontSize: 12, color: context.palette.textMuted)),
                Text(value, style: const TextStyle(fontSize: 16, fontWeight: FontWeight.w800)),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

class _NoAssignmentCard extends StatelessWidget {
  const _NoAssignmentCard();

  @override
  Widget build(BuildContext context) {
    Widget tip(IconData icon, String title, String sub) => Padding(
          padding: const EdgeInsets.only(top: 12),
          child: Row(
            children: [
              IconBox(icon: icon, size: 18),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(title, style: const TextStyle(fontWeight: FontWeight.w600)),
                    Text(sub, style: TextStyle(fontSize: 12, color: context.palette.textMuted)),
                  ],
                ),
              ),
            ],
          ),
        );
    return AppCard(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          const Row(
            children: [
              IconBox(icon: Icons.person_search_rounded, color: AppColors.warning),
              SizedBox(width: 12),
              Expanded(
                child: Text('Bugün için atamanız yok', style: TextStyle(fontSize: 16, fontWeight: FontWeight.w700)),
              ),
            ],
          ),
          const SizedBox(height: 10),
          Text(
            'Bugün size atanmış bir vardiya görünmüyor. Yine de QR kodu okutabilirsiniz; atama kontrolünü sunucu yapar.',
            style: TextStyle(fontSize: 13, height: 1.4, color: context.palette.textMuted),
          ),
          tip(Icons.support_agent_rounded, 'Yöneticinize danışın', 'Atama yapılması için yardım alın'),
          tip(Icons.qr_code_scanner_rounded, 'Doğru QR kodu okutun', 'Çalıştığınız iş yerinin kodunu kullanın'),
          tip(Icons.schedule_rounded, 'Vardiya saatini kontrol edin', 'Atamanız daha sonra görünebilir'),
        ],
      ),
    );
  }
}
