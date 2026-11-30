import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:vardiya_app/core/router/app_routes.dart';
import 'package:vardiya_app/core/theme/app_colors.dart';
import 'package:vardiya_app/core/theme/app_theme.dart';
import 'package:vardiya_app/core/widgets/widgets.dart';

import '../data/completion_status.dart';
import '../providers/completion_status_provider.dart';

/// Onaysız (giriş yapmış) kullanıcıya hangi aşamada olduğunu gösteren ince
/// şerit. Kabuk tarafından telefonda içerik ile alt menü arasına, geniş
/// ekranda içeriğin üstüne yerleştirilir.
///
/// Yüklenirken, hata durumunda, misafirde ve `worker_profile_complete`
/// adımında yer kaplamaz.
class CompletionBanner extends ConsumerWidget {
  const CompletionBanner({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final async = ref.watch(completionStatusProvider);
    final status = async.hasValue ? async.requireValue : null;
    if (status == null) return const SizedBox.shrink();
    final spec = _BannerSpec.of(status.step);
    if (spec == null) return const SizedBox.shrink();

    final wide = context.isWide;
    final roomy = context.screenWidth >= 420;
    final title = status.title ?? spec.fallbackTitle;
    final message = status.message;
    final action = spec.actionLabel;

    void onTap() {
      final route = spec.route;
      if (route == null) return;
      // Başvuru formu kabuğun dışında; geri dönülebilsin diye üstüne açılır.
      route == AppRoutes.applicationForm ? context.push(route) : context.go(route);
    }

    final content = Padding(
      padding: EdgeInsets.fromLTRB(wide ? 24 : 12, 10 + (wide ? MediaQuery.paddingOf(context).top : 0), wide ? 24 : 12, 10),
      child: Row(
        children: [
          Container(
            padding: const EdgeInsets.all(7),
            decoration: BoxDecoration(
              color: Colors.white.withValues(alpha: 0.2),
              borderRadius: BorderRadius.circular(AppRadius.sm + 2),
            ),
            child: Icon(spec.icon, color: Colors.white, size: 20),
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  title,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: const TextStyle(color: Colors.white, fontSize: 14, fontWeight: FontWeight.w700),
                ),
                if (message != null)
                  Text(
                    message,
                    maxLines: wide ? 1 : 2,
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(color: Colors.white.withValues(alpha: 0.9), fontSize: 12, height: 1.3),
                  ),
              ],
            ),
          ),
          if (action != null) ...[
            const SizedBox(width: 10),
            FilledButton.icon(
              onPressed: onTap,
              style: FilledButton.styleFrom(
                backgroundColor: Colors.white,
                foregroundColor: spec.color,
                minimumSize: const Size(0, 36),
                padding: EdgeInsets.symmetric(horizontal: roomy ? 16 : 12, vertical: 8),
                tapTargetSize: MaterialTapTargetSize.shrinkWrap,
                textStyle: const TextStyle(fontSize: 13, fontWeight: FontWeight.w700),
              ),
              // Dar telefonda yalnızca etiket (metne yer kalsın).
              icon: roomy ? Icon(spec.actionIcon, size: 16) : null,
              iconAlignment: IconAlignment.end,
              label: Text(action),
            ),
          ],
        ],
      ),
    );

    return Semantics(
      container: true,
      label: title,
      child: DecoratedBox(
        decoration: BoxDecoration(
          gradient: LinearGradient(
            begin: Alignment.centerLeft,
            end: Alignment.centerRight,
            colors: [spec.color, Color.lerp(spec.color, Colors.black, 0.15)!],
          ),
        ),
        child: Material(
          type: MaterialType.transparency,
          child: InkWell(onTap: spec.route == null ? null : onTap, child: content),
        ),
      ),
    );
  }
}

class _BannerSpec {
  const _BannerSpec({
    required this.color,
    required this.icon,
    required this.fallbackTitle,
    this.actionLabel,
    this.actionIcon = Icons.arrow_forward_rounded,
    this.route,
  });

  final Color color;
  final IconData icon;
  final String fallbackTitle;
  final String? actionLabel;
  final IconData actionIcon;
  final String? route;

  static _BannerSpec? of(CompletionStep step) => switch (step) {
        CompletionStep.registerOnly => const _BannerSpec(
            color: AppColors.primary,
            icon: Icons.assignment_outlined,
            fallbackTitle: 'Başvurunu Tamamla',
            actionLabel: 'Başvurunu Tamamla',
            route: AppRoutes.applicationForm,
          ),
        CompletionStep.applicationPending => const _BannerSpec(
            color: AppColors.warning,
            icon: Icons.hourglass_top_rounded,
            fallbackTitle: 'Başvurun Değerlendiriliyor',
          ),
        CompletionStep.applicationRejected => const _BannerSpec(
            color: AppColors.error,
            icon: Icons.cancel_outlined,
            fallbackTitle: 'Başvurun Reddedildi',
            actionLabel: 'Yeni Başvuru',
            actionIcon: Icons.refresh_rounded,
            route: AppRoutes.applicationForm,
          ),
        CompletionStep.workerProfileIncomplete => const _BannerSpec(
            color: AppColors.secondary,
            icon: Icons.account_circle_outlined,
            fallbackTitle: 'Profilini Tamamla',
            actionLabel: 'Profili Tamamla',
            route: AppRoutes.profile,
          ),
        CompletionStep.workerProfileComplete => null,
      };
}
