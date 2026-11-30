import 'package:flutter/material.dart';

import '../config/app_config.dart';
import '../theme/app_colors.dart';
import '../widgets/app_logo.dart';

/// Oturum kontrol edilirken gösterilir; yönlendirmeyi router yapar.
class SplashScreen extends StatelessWidget {
  const SplashScreen({super.key});

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      body: Container(
        width: double.infinity,
        decoration: const BoxDecoration(gradient: AppColors.brandGradient),
        child: SafeArea(
          child: Column(
            children: [
              const Spacer(),
              const AppLogo(size: 96, onDark: true),
              const SizedBox(height: 24),
              const Text(
                AppConfig.appName,
                style: TextStyle(color: Colors.white, fontSize: 32, fontWeight: FontWeight.w800, letterSpacing: 1),
              ),
              const SizedBox(height: 8),
              Text(AppConfig.appTagline, style: TextStyle(color: Colors.white.withValues(alpha: 0.85))),
              const SizedBox(height: 48),
              const SizedBox(width: 28, height: 28, child: CircularProgressIndicator(color: Colors.white, strokeWidth: 3)),
              const Spacer(),
            ],
          ),
        ),
      ),
    );
  }
}
