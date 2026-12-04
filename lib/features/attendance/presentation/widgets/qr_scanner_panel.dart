import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:mobile_scanner/mobile_scanner.dart';

import '../../../../core/theme/app_colors.dart';
import '../../../../core/theme/app_theme.dart';
import '../../../../core/widgets/widgets.dart';

/// Kamera ile QR okuma paneli (yalnızca QR; elle kod girişi yok).
///
/// [onCode] QR içeriğiyle bir kez çağrılır; panel ağaçtan kalkınca kamera durur.
class QrScannerPanel extends StatefulWidget {
  const QrScannerPanel({super.key, required this.onCode, this.accent = AppColors.primary});

  final ValueChanged<String> onCode;

  /// Çerçeve rengi (giriş yeşil / çıkış turuncu / belirsiz marka).
  final Color accent;

  @override
  State<QrScannerPanel> createState() => _QrScannerPanelState();
}

class _QrScannerPanelState extends State<QrScannerPanel> {
  int _cameraKey = 0;

  @override
  Widget build(BuildContext context) {
    return AppCard(
      padding: const EdgeInsets.all(16),
      child: _CameraView(
        key: ValueKey(_cameraKey),
        accent: widget.accent,
        onCode: widget.onCode,
        onRetry: () => setState(() => _cameraKey++),
      ),
    );
  }
}

class _CameraView extends StatefulWidget {
  const _CameraView({super.key, required this.accent, required this.onCode, required this.onRetry});

  final Color accent;
  final ValueChanged<String> onCode;
  final VoidCallback onRetry;

  @override
  State<_CameraView> createState() => _CameraViewState();
}

class _CameraViewState extends State<_CameraView> {
  final _controller = MobileScannerController(
    detectionSpeed: DetectionSpeed.noDuplicates,
    formats: const [BarcodeFormat.qrCode],
    facing: CameraFacing.back,
  );
  bool _fired = false;

  void _onDetect(BarcodeCapture capture) {
    if (_fired) return;
    for (final b in capture.barcodes) {
      final raw = b.rawValue;
      if (raw != null && raw.trim().isNotEmpty) {
        _fired = true;
        widget.onCode(raw);
        return;
      }
    }
  }

  @override
  void dispose() {
    unawaited(_controller.dispose());
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Center(
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 420),
            child: AspectRatio(
              aspectRatio: 1,
              child: ClipRRect(
                borderRadius: BorderRadius.circular(AppRadius.xl),
                child: ColoredBox(
                  color: Colors.black,
                  child: MobileScanner(
                    controller: _controller,
                    onDetect: _onDetect,
                    placeholderBuilder: (_) => const Center(child: CircularProgressIndicator(color: Colors.white)),
                    errorBuilder: (ctx, error) => _CameraError(error: error, onRetry: widget.onRetry),
                    overlayBuilder: (ctx, constraints) => _ScanOverlay(accent: widget.accent, controller: _controller),
                  ),
                ),
              ),
            ),
          ),
        ),
        const SizedBox(height: 12),
        Text(
          'İş yerindeki QR kodu çerçevenin içine hizalayın; kod otomatik okunur.',
          textAlign: TextAlign.center,
          style: TextStyle(fontSize: 13, color: context.palette.textMuted),
        ),
      ],
    );
  }
}

/// Çerçeve köşeleri + fener butonu.
class _ScanOverlay extends StatelessWidget {
  const _ScanOverlay({required this.accent, required this.controller});
  final Color accent;
  final MobileScannerController controller;

  @override
  Widget build(BuildContext context) {
    return Stack(
      fit: StackFit.expand,
      children: [
        IgnorePointer(
          child: Center(
            child: FractionallySizedBox(
              widthFactor: 0.7,
              heightFactor: 0.7,
              child: CustomPaint(painter: _CornerPainter(accent)),
            ),
          ),
        ),
        Positioned(
          right: 8,
          bottom: 8,
          child: ValueListenableBuilder<MobileScannerState>(
            valueListenable: controller,
            builder: (context, state, _) {
              if (!state.isRunning || state.torchState == TorchState.unavailable) return const SizedBox.shrink();
              final on = state.torchState == TorchState.on;
              return IconButton.filled(
                tooltip: on ? 'Feneri kapat' : 'Feneri aç',
                style: IconButton.styleFrom(
                  backgroundColor: Colors.black.withValues(alpha: 0.5),
                  foregroundColor: on ? AppColors.accent : Colors.white,
                ),
                onPressed: () => controller.toggleTorch(),
                icon: Icon(on ? Icons.flashlight_on_rounded : Icons.flashlight_off_rounded),
              );
            },
          ),
        ),
      ],
    );
  }
}

class _CornerPainter extends CustomPainter {
  _CornerPainter(this.color);
  final Color color;

  @override
  void paint(Canvas canvas, Size size) {
    final p = Paint()
      ..color = color
      ..strokeWidth = 4
      ..style = PaintingStyle.stroke
      ..strokeCap = StrokeCap.round;
    final len = size.shortestSide * 0.18;
    const r = 14.0;
    final w = size.width, h = size.height;
    // Sol üst
    canvas.drawPath(
        Path()
          ..moveTo(0, len)
          ..lineTo(0, r)
          ..arcToPoint(const Offset(r, 0), radius: const Radius.circular(r))
          ..lineTo(len, 0),
        p);
    // Sağ üst
    canvas.drawPath(
        Path()
          ..moveTo(w - len, 0)
          ..lineTo(w - r, 0)
          ..arcToPoint(Offset(w, r), radius: const Radius.circular(r))
          ..lineTo(w, len),
        p);
    // Sağ alt
    canvas.drawPath(
        Path()
          ..moveTo(w, h - len)
          ..lineTo(w, h - r)
          ..arcToPoint(Offset(w - r, h), radius: const Radius.circular(r))
          ..lineTo(w - len, h),
        p);
    // Sol alt
    canvas.drawPath(
        Path()
          ..moveTo(len, h)
          ..lineTo(r, h)
          ..arcToPoint(Offset(0, h - r), radius: const Radius.circular(r))
          ..lineTo(0, h - len),
        p);
  }

  @override
  bool shouldRepaint(_CornerPainter old) => old.color != color;
}

class _CameraError extends StatelessWidget {
  const _CameraError({required this.error, required this.onRetry});
  final MobileScannerException error;
  final VoidCallback onRetry;

  String get _message => switch (error.errorCode) {
        MobileScannerErrorCode.permissionDenied => kIsWeb
            ? 'Tarayıcı kamera iznini engelledi. Adres çubuğundan bu site için kameraya izin verip tekrar deneyin.'
            : 'Kamera izni verilmedi. Giriş/çıkış için Ayarlar > AsKadro > Kamera iznini açıp tekrar deneyin.',
        MobileScannerErrorCode.unsupported =>
          'Bu cihazda kamera kullanılamıyor. Giriş/çıkış için kameralı bir telefon kullanın.',
        _ => kIsWeb
            ? 'Kamera başlatılamadı. Kamera yalnızca güvenli (HTTPS) bağlantıda çalışır.'
            : 'Kamera başlatılamadı. Lütfen tekrar deneyin.',
      };

  @override
  Widget build(BuildContext context) {
    return ColoredBox(
      color: context.palette.card,
      child: Center(
        child: SingleChildScrollView(
          padding: const EdgeInsets.all(20),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              const IconBox(icon: Icons.no_photography_outlined, color: AppColors.warning, size: 32, padding: 14),
              const SizedBox(height: 12),
              const Text('Kamera kullanılamıyor', style: TextStyle(fontSize: 16, fontWeight: FontWeight.w700)),
              const SizedBox(height: 6),
              Text(_message, textAlign: TextAlign.center, style: TextStyle(fontSize: 13, color: context.palette.textMuted)),
              const SizedBox(height: 16),
              PrimaryButton(label: 'Tekrar Dene', icon: Icons.refresh_rounded, onPressed: onRetry, expanded: false),
            ],
          ),
        ),
      ),
    );
  }
}
