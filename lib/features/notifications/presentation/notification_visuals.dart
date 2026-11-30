import 'package:flutter/material.dart';

import '../../../core/theme/app_colors.dart';
import '../../../core/theme/app_theme.dart';
import '../data/notification_models.dart';

/// Bildirim türüne göre ikon, renk ve etiket.
class NotificationVisual {
  const NotificationVisual(this.icon, this.color, this.label);
  final IconData icon;
  final Color color;
  final String label;

  static NotificationVisual of(BuildContext context, AppNotification n) {
    final primary = Theme.of(context).colorScheme.primary;
    return switch (n.type) {
      'job' || 'job_offer' => NotificationVisual(Icons.work_outline_rounded, primary, 'İş teklifi'),
      'job_accepted' => const NotificationVisual(Icons.check_circle_outline_rounded, AppColors.success, 'İş kabul edildi'),
      'job_rejected' => const NotificationVisual(Icons.cancel_outlined, AppColors.error, 'İş reddedildi'),
      'job_reminder' => const NotificationVisual(Icons.alarm_rounded, AppColors.warning, 'Hatırlatma'),
      'check_in' => const NotificationVisual(Icons.login_rounded, AppColors.success, 'Giriş'),
      'check_out' => const NotificationVisual(Icons.logout_rounded, AppColors.warning, 'Çıkış'),
      'payment' => const NotificationVisual(Icons.payments_outlined, AppColors.accent, 'Ödeme'),
      'document' => const NotificationVisual(Icons.description_outlined, AppColors.secondary, 'Belge'),
      _ => switch (n.category) {
          NotificationCategory.job => NotificationVisual(Icons.work_outline_rounded, primary, 'İş'),
          NotificationCategory.document => const NotificationVisual(Icons.description_outlined, AppColors.secondary, 'Belge'),
          NotificationCategory.payment => const NotificationVisual(Icons.payments_outlined, AppColors.accent, 'Ödeme / Avans'),
          NotificationCategory.attendance => const NotificationVisual(Icons.qr_code_rounded, AppColors.info, 'Giriş/Çıkış'),
          NotificationCategory.general => NotificationVisual(Icons.notifications_outlined, context.palette.textMuted, 'Genel'),
        },
    };
  }
}
