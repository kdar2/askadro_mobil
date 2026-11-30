import 'package:flutter/material.dart';

import '../config/app_config.dart';
import '../theme/app_colors.dart';

/// Geçici marka işareti (logo netleşince `assets/` altındaki görselle değiştirin).
class AppLogo extends StatelessWidget {
  const AppLogo({super.key, this.size = 48, this.showName = false, this.onDark = false});
  final double size;
  final bool showName;
  final bool onDark;

  @override
  Widget build(BuildContext context) {
    final mark = Container(
      width: size,
      height: size,
      decoration: BoxDecoration(
        gradient: onDark ? null : AppColors.brandGradient,
        color: onDark ? Colors.white : null,
        borderRadius: BorderRadius.circular(size * 0.28),
      ),
      child: Icon(Icons.badge_rounded, size: size * 0.56, color: onDark ? AppColors.primary : Colors.white),
    );
    if (!showName) return mark;
    return Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        mark,
        SizedBox(width: size * 0.25),
        Text(
          AppConfig.appName,
          style: TextStyle(
            fontSize: size * 0.42,
            fontWeight: FontWeight.w800,
            color: onDark ? Colors.white : AppColors.primaryDark,
            letterSpacing: 0.3,
          ),
        ),
      ],
    );
  }
}
