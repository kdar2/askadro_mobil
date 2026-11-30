import 'package:flutter/widgets.dart';

/// Kırılım noktaları.
abstract final class Breakpoints {
  /// Bu genişlikten itibaren yan menülü (panel) düzen.
  static const double wide = 1000;

  /// Form/ayrıntı sayfalarında içerik genişliği sınırı.
  static const double content = 880;

  /// Liste sayfalarında içerik genişliği sınırı.
  static const double list = 1100;
}

extension ResponsiveContext on BuildContext {
  double get screenWidth => MediaQuery.sizeOf(this).width;
  bool get isWide => screenWidth >= Breakpoints.wide;
  bool get isTablet => screenWidth >= 640;

  /// Kart ızgaraları için sütun sayısı önerisi.
  int gridColumns({int max = 3}) {
    final w = screenWidth;
    final c = w >= 1280 ? 3 : (w >= 760 ? 2 : 1);
    return c > max ? max : c;
  }
}

/// İçeriği ortalar ve genişliğini sınırlar.
class MaxWidth extends StatelessWidget {
  const MaxWidth({super.key, required this.child, this.maxWidth = Breakpoints.content});
  final Widget child;
  final double maxWidth;

  @override
  Widget build(BuildContext context) => Align(
        alignment: Alignment.topCenter,
        child: ConstrainedBox(constraints: BoxConstraints(maxWidth: maxWidth), child: child),
      );
}
