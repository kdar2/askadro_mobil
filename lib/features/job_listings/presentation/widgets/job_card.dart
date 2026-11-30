import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';
import 'package:vardiya_app/core/router/app_routes.dart';
import 'package:vardiya_app/core/theme/app_colors.dart';
import 'package:vardiya_app/core/theme/app_theme.dart';
import 'package:vardiya_app/core/utils/formatters.dart';
import 'package:vardiya_app/core/widgets/widgets.dart';

import '../../data/job_models.dart';
import 'common.dart';

class JobCard extends StatelessWidget {
  const JobCard({super.key, required this.job});
  final JobListing job;

  @override
  Widget build(BuildContext context) {
    final p = context.palette;
    final salary = job.visibleSalary;
    final applied = job.hasApplied && (job.application?.isActive ?? true);
    final date = job.publishedAt ?? job.createdAt;
    return AppCard(
      onTap: () => context.push(AppRoutes.jobDetail(job.id)),
      // spaceBetween: ızgarada eşit yükseklikli kartlarda alt satır dibe yaslanır;
      // tek sütunda (sınırsız yükseklik) içerik kadar yer kaplar.
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        mainAxisAlignment: MainAxisAlignment.spaceBetween,
        children: [
          Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
          Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              const IconBox(icon: Icons.business_rounded, size: 24, padding: 12),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      children: [
                        Flexible(
                          child: Text(job.displayTitle,
                              maxLines: 2,
                              overflow: TextOverflow.ellipsis,
                              style: const TextStyle(fontSize: 16, fontWeight: FontWeight.w700)),
                        ),
                        if (job.isNew) ...[const SizedBox(width: 6), const NewBadge()],
                      ],
                    ),
                    const SizedBox(height: 2),
                    Text(job.office.isEmpty ? 'Şirket belirtilmemiş' : job.office,
                        maxLines: 1, overflow: TextOverflow.ellipsis, style: TextStyle(fontSize: 13, color: p.textMuted)),
                  ],
                ),
              ),
            ],
          ),
          const SizedBox(height: 12),
          Wrap(
            spacing: 6,
            runSpacing: 6,
            children: [
              if (job.location.isNotEmpty) TagChip(icon: Icons.location_on_outlined, label: job.location),
              if (job.jobType.isNotEmpty) TagChip(icon: Icons.work_outline_rounded, label: job.jobType),
              if (job.experienceLevel.isNotEmpty) TagChip(icon: Icons.trending_up_rounded, label: job.experienceLevel),
              if (job.quantity > 1) TagChip(icon: Icons.groups_outlined, label: '${job.quantity} kişi', color: AppColors.info),
            ],
          ),
            ],
          ),
          const SizedBox(height: 12),
          Row(
            children: [
              if (salary != null)
                Flexible(
                  child: Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      const Icon(Icons.payments_outlined, size: 16, color: AppColors.success),
                      const SizedBox(width: 4),
                      Flexible(
                        child: Text(salary,
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: const TextStyle(fontSize: 13, fontWeight: FontWeight.w600, color: AppColors.success)),
                      ),
                    ],
                  ),
                )
              else if (date != null)
                Flexible(
                  child: Text(Fmt.relative(date),
                      maxLines: 1, overflow: TextOverflow.ellipsis, style: TextStyle(fontSize: 12, color: p.textMuted)),
                ),
              const Spacer(),
              if (applied)
                const StatusBadge(label: 'Başvuruldu', color: AppColors.success, icon: Icons.check_rounded, dense: true)
              else
                Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Text('Detay',
                        style: TextStyle(fontSize: 13, fontWeight: FontWeight.w600, color: Theme.of(context).colorScheme.primary)),
                    const SizedBox(width: 2),
                    Icon(Icons.arrow_forward_rounded, size: 16, color: Theme.of(context).colorScheme.primary),
                  ],
                ),
            ],
          ),
        ],
      ),
    );
  }
}
