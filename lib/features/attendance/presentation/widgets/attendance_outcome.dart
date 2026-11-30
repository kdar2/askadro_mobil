import 'package:flutter/material.dart';

import '../../../../core/theme/app_colors.dart';
import '../../../../core/theme/app_theme.dart';
import '../../../../core/utils/formatters.dart';
import '../../../../core/widgets/widgets.dart';
import '../../data/attendance_models.dart';

enum OutcomeTone {
  success(AppColors.success),
  info(AppColors.info),
  warning(AppColors.warning),
  error(AppColors.error);

  const OutcomeTone(this.color);
  final Color color;
}

/// Ekranda gösterilecek sonuç (başarı, bilgi veya hata).
class AttendanceOutcome {
  const AttendanceOutcome({
    required this.tone,
    required this.icon,
    required this.title,
    required this.message,
    this.details = const [],
    this.distance,
    this.allowedRadius,
    this.unit = 'metre',
    this.canRetry = false,
    this.switchTo,
  });

  final OutcomeTone tone;
  final IconData icon;
  final String title;
  final String message;

  /// Etiket–değer satırları (saat, şirket ...).
  final List<(String, String)> details;

  final double? distance;
  final double? allowedRadius;
  final String unit;

  /// Aynı QR ile tekrar denenebilir (konum hataları).
  final bool canRetry;

  /// Ters yönde işlem önerisi (ör. zaten giriş yapılmışsa "Çıkış yap").
  final AttendanceDirection? switchTo;

  bool get isSuccess => tone == OutcomeTone.success;

  factory AttendanceOutcome.error(String message, {String title = 'İşlem tamamlanamadı'}) => AttendanceOutcome(
        tone: OutcomeTone.error,
        icon: Icons.error_outline_rounded,
        title: title,
        message: message.isEmpty ? 'Bir hata oluştu. Lütfen tekrar deneyin.' : message,
      );

  factory AttendanceOutcome.invalidQr() => const AttendanceOutcome(
        tone: OutcomeTone.error,
        icon: Icons.qr_code_2_rounded,
        title: 'Geçersiz QR kodu',
        message: 'Okutulan kodda iş yeri bilgisi bulunamadı. İş yerindeki giriş/çıkış QR kodunu okuttuğunuzdan emin olun.',
      );

  factory AttendanceOutcome.jobMismatch() => const AttendanceOutcome(
        tone: OutcomeTone.warning,
        icon: Icons.link_off_rounded,
        title: 'QR kodu bu işle eşleşmiyor',
        message: 'Okuttuğunuz QR kod, seçtiğiniz vardiyanın iş yerine ait değil. Doğru iş yerinin QR kodunu okutun.',
      );

  factory AttendanceOutcome.noAssignment(String message, {String? place}) => AttendanceOutcome(
        tone: OutcomeTone.warning,
        icon: Icons.person_search_rounded,
        title: 'Atama bulunamadı',
        message: message.isNotEmpty ? message : 'Bu iş yeri için bugün size atanmış bir vardiya bulunmuyor.',
        details: [if (place != null && place.isNotEmpty) ('İş yeri', place)],
      );

  factory AttendanceOutcome.completed(QrValidation v) => AttendanceOutcome(
        tone: OutcomeTone.info,
        icon: Icons.done_all_rounded,
        title: 'Bugünkü vardiyanız tamamlandı',
        message: 'Giriş ve çıkışınız zaten kayıtlı. Yeni bir işlem yapılmadı.',
        details: [
          if (_place(v).isNotEmpty) ('İş yeri', _place(v)),
          ('Giriş', attendanceTime(v.entryTime)),
          ('Çıkış', attendanceTime(v.exitTime)),
        ],
      );

  factory AttendanceOutcome.blocked(QrValidation v) => AttendanceOutcome(
        tone: OutcomeTone.info,
        icon: Icons.schedule_rounded,
        title: 'Şu anda işlem yapılamıyor',
        message: v.message.isNotEmpty
            ? v.message
            : 'Bu vardiya için şu anda giriş veya çıkış açık değil. Vardiya saatini kontrol edin.',
        details: [
          if (_place(v).isNotEmpty) ('İş yeri', _place(v)),
          if (v.startTime != null || v.endTime != null) ('Vardiya', shiftRange(v.startTime, v.endTime)),
        ],
      );

  /// Giriş/çıkış yanıtını sonuca çevirir.
  factory AttendanceOutcome.fromResult(AttendanceResult r, AttendanceDirection dir, QrValidation? v) {
    final place = r.companyName.isNotEmpty ? r.companyName : (v == null ? '' : _place(v));
    if (r.success) {
      final time = dir.isIn ? r.entryTime : r.exitTime;
      return AttendanceOutcome(
        tone: OutcomeTone.success,
        icon: dir.isIn ? Icons.login_rounded : Icons.logout_rounded,
        title: dir.isIn ? 'Giriş yapıldı' : 'Çıkış yapıldı',
        message: r.message.isNotEmpty ? r.message : (dir.isIn ? 'İyi çalışmalar!' : 'Emeğinize sağlık!'),
        details: [
          if (time != null) (dir.isIn ? 'Giriş saati' : 'Çıkış saati', attendanceTime(time)),
          if (place.isNotEmpty) ('Şirket', place),
          if (r.officeName.isNotEmpty && r.officeName != place) ('İş yeri', r.officeName),
          if (!dir.isIn && r.entryTime != null) ('Giriş saati', attendanceTime(r.entryTime)),
          if (!dir.isIn && r.totalWorkTime != null) ('Toplam süre', r.totalWorkTime!),
        ],
      );
    }
    final placeRow = [if (place.isNotEmpty) ('İş yeri', place)];
    return switch (r.errorCode) {
      AttendanceErrorCode.locationRequired => AttendanceOutcome(
          tone: OutcomeTone.warning,
          icon: Icons.location_on_rounded,
          title: 'Konum gerekli',
          message: 'Bu iş yeri için giriş/çıkış yapabilmek için konum bilgisi göndermeniz gerekiyor. '
              'Konum iznini verip tekrar deneyin.',
          details: placeRow,
          canRetry: true,
        ),
      AttendanceErrorCode.locationTooFar => AttendanceOutcome(
          tone: OutcomeTone.error,
          icon: Icons.location_off_rounded,
          title: 'İş yerine çok uzaktasınız',
          message: 'Giriş/çıkış için iş yerine daha yakın bir konumda olmanız gerekiyor.',
          details: placeRow,
          distance: r.distance,
          allowedRadius: r.allowedRadius,
          unit: r.unit,
          canRetry: true,
        ),
      AttendanceErrorCode.noAssignment => AttendanceOutcome.noAssignment(
          r.message.isNotEmpty ? r.message : 'Bugün için atanmış vardiya bulunamadı.',
          place: place,
        ),
      AttendanceErrorCode.alreadyCheckedIn => AttendanceOutcome(
          tone: OutcomeTone.info,
          icon: Icons.how_to_reg_rounded,
          title: 'Zaten giriş yapmışsınız',
          message: 'Bugünkü girişiniz daha önce kaydedilmiş. Vardiya bitiminde çıkış yapabilirsiniz.',
          details: placeRow,
          switchTo: AttendanceDirection.checkOut,
        ),
      AttendanceErrorCode.notCheckedIn => AttendanceOutcome(
          tone: OutcomeTone.warning,
          icon: Icons.login_rounded,
          title: 'Önce giriş yapmalısınız',
          message: 'Çıkış yapabilmek için önce bu vardiyaya giriş yapmanız gerekiyor.',
          details: placeRow,
          switchTo: AttendanceDirection.checkIn,
        ),
      // Eski uygulama bunu başarı gibi gösteriyordu; burada yalnızca bilgi.
      AttendanceErrorCode.alreadyCheckedOut => AttendanceOutcome(
          tone: OutcomeTone.info,
          icon: Icons.info_outline_rounded,
          title: 'Zaten çıkış yapmışsınız',
          message: 'Bugünkü çıkışınız daha önce kaydedilmiş. Yeni bir işlem yapılmadı.',
          details: placeRow,
        ),
      _ => AttendanceOutcome.error(r.message),
    };
  }

  static String _place(QrValidation v) => v.companyName.isNotEmpty ? v.companyName : v.officeName;
}

/// Sonuç kartı.
class AttendanceOutcomeCard extends StatelessWidget {
  const AttendanceOutcomeCard({super.key, required this.outcome, required this.actions});

  final AttendanceOutcome outcome;
  final List<Widget> actions;

  @override
  Widget build(BuildContext context) {
    final c = outcome.tone.color;
    return AppCard(
      borderColor: c.withValues(alpha: 0.35),
      padding: const EdgeInsets.all(20),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Center(
            child: Container(
              padding: const EdgeInsets.all(18),
              decoration: BoxDecoration(color: c.withValues(alpha: 0.12), shape: BoxShape.circle),
              child: Icon(outcome.icon, size: 44, color: c),
            ),
          ),
          const SizedBox(height: 14),
          Text(
            outcome.title,
            textAlign: TextAlign.center,
            style: const TextStyle(fontSize: 20, fontWeight: FontWeight.w800),
          ),
          const SizedBox(height: 6),
          Text(
            outcome.message,
            textAlign: TextAlign.center,
            style: TextStyle(color: context.palette.textMuted, height: 1.4),
          ),
          if (outcome.distance != null || outcome.allowedRadius != null) ...[
            const SizedBox(height: 16),
            _DistanceBox(outcome: outcome),
          ],
          if (outcome.details.isNotEmpty) ...[
            const SizedBox(height: 12),
            const Divider(),
            const SizedBox(height: 4),
            for (final (label, value) in outcome.details) InfoRow(label: label, value: value),
          ],
          if (actions.isNotEmpty) ...[
            const SizedBox(height: 16),
            for (var i = 0; i < actions.length; i++) ...[
              if (i > 0) const SizedBox(height: 10),
              actions[i],
            ],
          ],
        ],
      ),
    );
  }
}

class _DistanceBox extends StatelessWidget {
  const _DistanceBox({required this.outcome});
  final AttendanceOutcome outcome;

  String _fmt(double? v) => v == null ? '-' : '${Fmt.number(v.round())} ${outcome.unit}';

  @override
  Widget build(BuildContext context) {
    Widget cell(String label, double? v, Color color) => Expanded(
          child: Container(
            padding: const EdgeInsets.all(12),
            decoration: BoxDecoration(
              color: color.withValues(alpha: 0.08),
              borderRadius: BorderRadius.circular(AppRadius.md),
              border: Border.all(color: color.withValues(alpha: 0.3)),
            ),
            child: Column(
              children: [
                Text(label, style: TextStyle(fontSize: 12, color: context.palette.textMuted)),
                const SizedBox(height: 4),
                Text(_fmt(v), style: TextStyle(fontSize: 16, fontWeight: FontWeight.w800, color: color)),
              ],
            ),
          ),
        );
    return Row(
      children: [
        cell('Mevcut mesafe', outcome.distance, AppColors.error),
        const SizedBox(width: 10),
        cell('İzin verilen', outcome.allowedRadius, AppColors.success),
      ],
    );
  }
}
