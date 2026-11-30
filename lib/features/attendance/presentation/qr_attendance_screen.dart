import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../core/network/api_exception.dart';
import '../../../core/router/app_routes.dart';
import '../../../core/theme/app_colors.dart';
import '../../../core/theme/app_theme.dart';
import '../../../core/widgets/widgets.dart';
import '../data/attendance_models.dart';
import '../data/attendance_repository.dart';
import '../data/location_service.dart';
import '../providers/attendance_providers.dart';
import 'widgets/attendance_outcome.dart';
import 'widgets/qr_scanner_panel.dart';
import 'widgets/today_status_panel.dart';

enum _Phase { scan, busy, choose, result }

enum _LocationChoice { retry, withoutLocation, cancel }

/// QR ile giriş/çıkış: tek akış.
///
/// today-status → QR okut / kodu gir → validate → konum → check-in/out → sonuç.
/// Yön: [mode] (`in` | `out`) verilmişse o; yoksa sunucunun `can_check_in` /
/// `can_check_out` bayrakları. Kabuğun dışında tam ekran açılır.
class QrAttendanceScreen extends ConsumerStatefulWidget {
  const QrAttendanceScreen({super.key, this.jobId, this.mode});

  final int? jobId;
  /// "in" | "out" | null
  final String? mode;

  @override
  ConsumerState<QrAttendanceScreen> createState() => _QrAttendanceScreenState();
}

class _QrAttendanceScreenState extends ConsumerState<QrAttendanceScreen> {
  _Phase _phase = _Phase.scan;
  String _busyTitle = '';
  IconData _busyIcon = Icons.hourglass_top_rounded;
  int _scanKey = 0;
  bool _handling = false;

  QrPayload? _qr;
  QrValidation? _validation;
  AttendanceDirection? _lastDirection;
  AttendanceOutcome? _outcome;

  AttendanceDirection? get _forced => AttendanceDirection.fromMode(widget.mode);

  // ------------------------------------------------------------------ akış

  void _setBusy(String title, IconData icon) => setState(() {
        _phase = _Phase.busy;
        _busyTitle = title;
        _busyIcon = icon;
      });

  void _show(AttendanceOutcome o) {
    if (!mounted) return;
    if (o.isSuccess) {
      HapticFeedback.heavyImpact();
    }
    setState(() {
      _phase = _Phase.result;
      _outcome = o;
      _handling = false;
    });
  }

  void _reset() => setState(() {
        _phase = _Phase.scan;
        _outcome = null;
        _validation = null;
        _qr = null;
        _handling = false;
        _scanKey++;
      });

  Future<void> _handleCode(String raw) async {
    if (_handling) return;
    _handling = true;
    HapticFeedback.mediumImpact();

    final qr = QrPayload.parse(raw);
    if (qr == null) return _show(AttendanceOutcome.invalidQr());
    _qr = qr;

    // Dashboard'dan belirli bir vardiya için gelindiyse ofis eşleşmesi.
    // DOĞRULANMADI: today-status öğesinin `id`'sinin dashboard'daki iş
    // kimliğiyle aynı olduğu varsayılıyor; eşleşen öğe yoksa kontrol atlanır.
    final today = ref.read(todayStatusProvider).value;
    if (widget.jobId != null && today != null) {
      final a = today.byId(widget.jobId!);
      if (a != null && a.officeId != null && a.officeId != qr.officeId) {
        return _show(AttendanceOutcome.jobMismatch());
      }
    }

    _setBusy('QR kod doğrulanıyor', Icons.verified_user_outlined);
    final QrValidation v;
    try {
      v = await ref.read(attendanceRepositoryProvider).validate(qr);
    } on ApiException catch (e) {
      return _show(AttendanceOutcome.error(e.message, title: 'Doğrulama başarısız'));
    }
    if (!mounted) return;
    _validation = v;

    if (!v.hasAssignment) {
      return _show(AttendanceOutcome.noAssignment(v.message, place: v.companyName.isNotEmpty ? v.companyName : v.officeName));
    }

    final forced = _forced;
    if (forced != null) return _submit(forced);

    final assignment = today?.forOffice(qr.officeId);
    final (canIn, canOut, known) = v.hasFlags
        ? (v.canCheckIn, v.canCheckOut, true)
        : assignment != null
            ? (assignment.canCheckIn, assignment.canCheckOut, true)
            : (false, false, false);

    if (known && canIn && !canOut) return _submit(AttendanceDirection.checkIn);
    if (known && canOut && !canIn) return _submit(AttendanceDirection.checkOut);
    if (v.isCompleted || (assignment?.isCompleted ?? false)) return _show(AttendanceOutcome.completed(v));
    if (known && !canIn && !canOut) return _show(AttendanceOutcome.blocked(v));
    // Bayrak yok veya ikisi de açık: kullanıcı seçsin.
    setState(() => _phase = _Phase.choose);
  }

  Future<void> _submit(AttendanceDirection dir, {bool withoutLocation = false}) async {
    final qr = _qr;
    if (qr == null) return _reset();
    _lastDirection = dir;

    double? lat;
    double? lng;
    if (!withoutLocation) {
      _setBusy('Konum alınıyor', Icons.my_location_rounded);
      final loc = await AttendanceLocation.current();
      if (!mounted) return;
      if (loc.ok) {
        lat = loc.position!.latitude;
        lng = loc.position!.longitude;
      } else {
        final choice = await _askLocation(loc.failure!);
        if (!mounted) return;
        switch (choice) {
          case _LocationChoice.retry:
            return _submit(dir);
          case _LocationChoice.withoutLocation:
            break;
          case _LocationChoice.cancel:
          case null:
            return _reset();
        }
      }
    }

    _setBusy(dir.isIn ? 'Giriş yapılıyor' : 'Çıkış yapılıyor', dir.isIn ? Icons.login_rounded : Icons.logout_rounded);
    try {
      final r = await ref.read(attendanceRepositoryProvider).submit(
            direction: dir,
            qr: qr,
            latitude: lat,
            longitude: lng,
            jobId: widget.jobId,
          );
      if (!mounted) return;
      ref.invalidate(todayStatusProvider);
      _show(AttendanceOutcome.fromResult(r, dir, _validation));
    } on ApiException catch (e) {
      _show(AttendanceOutcome.error(e.message));
    }
  }

  Future<_LocationChoice?> _askLocation(LocationFailure failure) {
    final settings = AttendanceLocation.settingsAction(failure);
    return showDialog<_LocationChoice>(
      context: context,
      barrierDismissible: false,
      builder: (ctx) => AlertDialog(
        icon: const Icon(Icons.location_off_rounded, color: AppColors.warning, size: 32),
        title: const Text('Konum alınamadı'),
        content: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 420),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(AttendanceLocation.message(failure)),
              const SizedBox(height: 12),
              Text(
                'Konum olmadan da devam edebilirsiniz. İş yeri konum doğrulaması istiyorsa işlem sunucu tarafından reddedilir.',
                style: TextStyle(fontSize: 13, color: ctx.palette.textMuted),
              ),
              if (settings != null) ...[
                const SizedBox(height: 8),
                TextButton.icon(
                  onPressed: () => settings.open(),
                  icon: const Icon(Icons.settings_rounded, size: 18),
                  label: Text(settings.label),
                ),
              ],
            ],
          ),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx, _LocationChoice.cancel),
            child: Text('İptal', style: TextStyle(color: ctx.palette.textMuted)),
          ),
          TextButton(onPressed: () => Navigator.pop(ctx, _LocationChoice.retry), child: const Text('Tekrar Dene')),
          FilledButton(
            style: FilledButton.styleFrom(minimumSize: const Size(0, 40)),
            onPressed: () => Navigator.pop(ctx, _LocationChoice.withoutLocation),
            child: const Text('Konumsuz Devam Et'),
          ),
        ],
      ),
    );
  }

  void _close() => context.go(AppRoutes.dashboard);

  // ------------------------------------------------------------- görünüm

  @override
  Widget build(BuildContext context) {
    final canPop = GoRouter.of(context).canPop();
    final twoColumns = context.screenWidth >= 900;
    final forced = _forced;

    final action = AnimatedSwitcher(
      duration: const Duration(milliseconds: 200),
      child: KeyedSubtree(key: ValueKey('$_phase-$_scanKey'), child: _actionPanel()),
    );
    final status = TodayStatusPanel(highlightJobId: widget.jobId);

    return AppPage(
      title: forced == null ? 'Giriş / Çıkış' : (forced.isIn ? 'İşe Giriş' : 'İşten Çıkış'),
      subtitle: 'İş yerindeki QR kodu okutarak giriş veya çıkış yapın',
      showBack: canPop,
      maxWidth: twoColumns ? Breakpoints.list : Breakpoints.content,
      onRefresh: () async {
        try {
          ref.invalidate(todayStatusProvider);
          await ref.read(todayStatusProvider.future);
        } catch (_) {
          // Hata durumu panelde gösterilir.
        }
      },
      actions: [
        if (context.isWide)
          HeaderIconButton(
            icon: Icons.refresh_rounded,
            tooltip: 'Yenile',
            onPressed: () => ref.invalidate(todayStatusProvider),
          ),
        if (!canPop) HeaderIconButton(icon: Icons.close_rounded, tooltip: 'Kapat', onPressed: _close),
      ],
      children: [
        if (twoColumns)
          Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Expanded(flex: 3, child: action),
              const SizedBox(width: 24),
              Expanded(flex: 2, child: status),
            ],
          )
        else ...[
          action,
          const SizedBox(height: 24),
          status,
        ],
      ],
    );
  }

  Widget _actionPanel() {
    final forced = _forced;
    switch (_phase) {
      case _Phase.scan:
        return Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            if (forced != null) ...[
              InfoBanner(
                icon: forced.isIn ? Icons.login_rounded : Icons.logout_rounded,
                color: forced.isIn ? AppColors.success : AppColors.warning,
                message: forced.isIn
                    ? 'İşe giriş için iş yerindeki QR kodu okutun.'
                    : 'İşten çıkış için iş yerindeki QR kodu okutun.',
              ),
              const SizedBox(height: 12),
            ],
            QrScannerPanel(
              accent: forced == null ? AppColors.accent : (forced.isIn ? AppColors.success : AppColors.warning),
              onCode: _handleCode,
            ),
          ],
        );
      case _Phase.busy:
        return AppCard(
          padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 40),
          child: Column(
            children: [
              IconBox(icon: _busyIcon, size: 32, padding: 14),
              const SizedBox(height: 16),
              Text(_busyTitle, style: const TextStyle(fontSize: 17, fontWeight: FontWeight.w700)),
              const SizedBox(height: 4),
              Text('Lütfen bekleyin…', style: TextStyle(color: context.palette.textMuted)),
              const SizedBox(height: 20),
              const SizedBox(width: 36, height: 36, child: CircularProgressIndicator()),
            ],
          ),
        );
      case _Phase.choose:
        return _ChooseCard(
          validation: _validation,
          onIn: () => _submit(AttendanceDirection.checkIn),
          onOut: () => _submit(AttendanceDirection.checkOut),
          onCancel: _reset,
        );
      case _Phase.result:
        final o = _outcome!;
        final last = _lastDirection;
        return AttendanceOutcomeCard(
          outcome: o,
          actions: [
            if (o.canRetry && last != null)
              PrimaryButton(label: 'Tekrar Dene', icon: Icons.my_location_rounded, onPressed: () => _submit(last)),
            if (o.switchTo != null && _qr != null)
              PrimaryButton(
                label: o.switchTo!.isIn ? 'Giriş Yap' : 'Çıkış Yap',
                icon: o.switchTo!.isIn ? Icons.login_rounded : Icons.logout_rounded,
                color: o.switchTo!.isIn ? AppColors.success : AppColors.warning,
                onPressed: () => _submit(o.switchTo!),
              ),
            if (o.isSuccess)
              PrimaryButton(label: 'Ana Sayfaya Dön', icon: Icons.home_rounded, onPressed: _close),
            SecondaryButton(label: 'Yeni QR Okut', icon: Icons.qr_code_scanner_rounded, onPressed: _reset),
          ],
        );
    }
  }
}

/// Yön belirsizken (bayrak yok veya ikisi de açık) seçim kartı.
class _ChooseCard extends StatelessWidget {
  const _ChooseCard({required this.validation, required this.onIn, required this.onOut, required this.onCancel});

  final QrValidation? validation;
  final VoidCallback onIn;
  final VoidCallback onOut;
  final VoidCallback onCancel;

  @override
  Widget build(BuildContext context) {
    final v = validation;
    final place = v == null ? '' : (v.companyName.isNotEmpty ? v.companyName : v.officeName);
    final flags = v?.hasFlags ?? false;
    return AppCard(
      padding: const EdgeInsets.all(20),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          const Row(
            children: [
              IconBox(icon: Icons.assignment_turned_in_rounded, size: 26),
              SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text('Atama bulundu', style: TextStyle(fontSize: 17, fontWeight: FontWeight.w700)),
                    Text('Yapmak istediğiniz işlemi seçin'),
                  ],
                ),
              ),
            ],
          ),
          const SizedBox(height: 12),
          if (v != null) ...[
            if (place.isNotEmpty) InfoRow(label: 'İş yeri', value: place, icon: Icons.business_rounded),
            if (v.startTime != null || v.endTime != null)
              InfoRow(label: 'Vardiya', value: shiftRange(v.startTime, v.endTime), icon: Icons.schedule_rounded),
            if (v.hasEntry) InfoRow(label: 'Giriş', value: attendanceTime(v.entryTime), icon: Icons.login_rounded),
          ],
          const SizedBox(height: 16),
          PrimaryButton(
            label: 'İşe Giriş Yap',
            icon: Icons.login_rounded,
            color: AppColors.success,
            onPressed: !flags || v!.canCheckIn ? onIn : null,
          ),
          const SizedBox(height: 10),
          PrimaryButton(
            label: 'İşten Çıkış Yap',
            icon: Icons.logout_rounded,
            color: AppColors.warning,
            onPressed: !flags || v!.canCheckOut ? onOut : null,
          ),
          const SizedBox(height: 10),
          SecondaryButton(label: 'Vazgeç', icon: Icons.close_rounded, onPressed: onCancel),
        ],
      ),
    );
  }
}
