import 'package:flutter/material.dart';
import 'package:vardiya_app/core/theme/app_colors.dart';

/// Durum rozeti görünümü (etiket + renk + ikon).
@immutable
class StatusStyle {
  const StatusStyle(this.label, this.color, this.icon);
  final String label;
  final Color color;
  final IconData icon;
}

/// İlan başvurusu durumları (`/api/v2/worker/job-applications`).
///
/// 1 Beklemede, 2 İnceleniyor, 3 Mülakat, 4 Kabul Edildi, 5 Reddedildi,
/// 6 Geri Çekildi. Etiket: API `status_label` doluysa o, değilse yerel yedek.
abstract final class ApplicationStatus {
  static const pending = 1;
  static const reviewing = 2;
  static const interview = 3;
  static const accepted = 4;
  static const rejected = 5;
  static const withdrawn = 6;

  /// Filtre çiplerinde sırayla gösterilen değerler.
  static const filterValues = [pending, reviewing, interview, accepted, rejected, withdrawn];

  static StatusStyle style(int status, {String? apiLabel}) {
    final base = switch (status) {
      pending => const StatusStyle('Beklemede', AppColors.accent, Icons.hourglass_empty_rounded),
      reviewing => const StatusStyle('İnceleniyor', AppColors.info, Icons.manage_search_rounded),
      interview => const StatusStyle('Mülakat', AppColors.primaryLight, Icons.event_rounded),
      accepted => const StatusStyle('Kabul Edildi', AppColors.success, Icons.check_circle_rounded),
      rejected => const StatusStyle('Reddedildi', AppColors.error, Icons.cancel_rounded),
      withdrawn => const StatusStyle('Geri Çekildi', AppColors.neutral, Icons.undo_rounded),
      _ => const StatusStyle('Bilinmiyor', AppColors.neutral, Icons.help_outline_rounded),
    };
    final l = apiLabel?.trim();
    return (l == null || l.isEmpty) ? base : StatusStyle(l, base.color, base.icon);
  }

  /// Filtre çipi için kısa etiket.
  static String chipLabel(int status) => switch (status) {
        pending => 'Beklemede',
        reviewing => 'İnceleniyor',
        interview => 'Mülakat',
        accepted => 'Kabul',
        rejected => 'Red',
        withdrawn => 'Geri Çekildi',
        _ => 'Diğer',
      };
}

/// Vardiyanın kullanıcıya gösterilen aşaması.
///
/// Backend `status`: 0 = teklif, 1 = kabul/aktif, 2 = puantaja yansıdı.
/// 1 iken giriş yapılmışsa "devam ediyor", çıkış da yapılmışsa
/// "onay bekliyor" (operatör puantajı henüz onaylamadı).
/// [other]: 0/1/2 dışındaki değerler (DOĞRULANMADI: backend başka değer döndürüyor mu bilinmiyor).
enum ShiftPhase { offer, accepted, inProgress, awaitingApproval, completed, other }

abstract final class ShiftStatus {
  static StatusStyle style(ShiftPhase phase) => switch (phase) {
        ShiftPhase.offer => const StatusStyle('Teklif', AppColors.accent, Icons.hourglass_empty_rounded),
        ShiftPhase.accepted => const StatusStyle('Kabul edildi', AppColors.info, Icons.event_available_rounded),
        ShiftPhase.inProgress => const StatusStyle('Devam ediyor', AppColors.primaryLight, Icons.play_circle_rounded),
        ShiftPhase.awaitingApproval => const StatusStyle('Onay bekliyor', AppColors.warning, Icons.hourglass_top_rounded),
        ShiftPhase.completed => const StatusStyle('Puantaja yansıdı', AppColors.success, Icons.check_circle_rounded),
        ShiftPhase.other => const StatusStyle('Diğer', AppColors.neutral, Icons.help_outline_rounded),
      };
}
