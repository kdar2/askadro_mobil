import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';
import 'package:vardiya_app/core/config/app_config.dart';
import 'package:vardiya_app/core/theme/app_colors.dart';
import 'package:vardiya_app/core/theme/app_theme.dart';
import 'package:vardiya_app/core/widgets/widgets.dart';

/// Giriş / kayıt / şifre sıfırlama ekranlarının ortak iskeleti.
///
/// - Geniş ekran: solda marka paneli, sağda form.
/// - Telefon: standart [AppPage] (gradyan bant + kart içinde form).
class AuthScaffold extends StatelessWidget {
  const AuthScaffold({
    super.key,
    required this.title,
    required this.subtitle,
    required this.icon,
    required this.children,
    this.scrollController,
  });

  final String title;
  final String subtitle;
  final IconData icon;
  final List<Widget> children;
  final ScrollController? scrollController;

  @override
  Widget build(BuildContext context) {
    if (!context.isWide) {
      return AppPage(
        title: title,
        subtitle: subtitle,
        maxWidth: 560,
        scrollController: scrollController,
        children: [
          AppCard(
            padding: const EdgeInsets.all(20),
            child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: children),
          ),
        ],
      );
    }

    final canPop = GoRouter.of(context).canPop();
    return Scaffold(
      body: Row(
        children: [
          const Expanded(flex: 5, child: _BrandPanel()),
          Expanded(
            flex: 6,
            child: SafeArea(
              child: Center(
                child: SingleChildScrollView(
                  controller: scrollController,
                  padding: const EdgeInsets.symmetric(horizontal: 32, vertical: 40),
                  child: ConstrainedBox(
                    constraints: const BoxConstraints(maxWidth: 460),
                    child: Column(
                      mainAxisSize: MainAxisSize.min,
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: [
                        if (canPop)
                          Align(
                            alignment: Alignment.centerLeft,
                            child: Padding(
                              padding: const EdgeInsets.only(bottom: 16),
                              child: TextButton.icon(
                                onPressed: () => context.pop(),
                                icon: const Icon(Icons.arrow_back_rounded),
                                label: const Text('Geri'),
                              ),
                            ),
                          ),
                        Row(
                          children: [
                            IconBox(icon: icon, size: 26, padding: 12, radius: AppRadius.lg),
                            const SizedBox(width: 14),
                            Expanded(
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  Text(title, style: const TextStyle(fontSize: 26, fontWeight: FontWeight.w800)),
                                  const SizedBox(height: 2),
                                  Text(subtitle, style: TextStyle(fontSize: 14, color: context.palette.textMuted)),
                                ],
                              ),
                            ),
                          ],
                        ),
                        const SizedBox(height: 28),
                        ...children,
                      ],
                    ),
                  ),
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class _BrandPanel extends StatelessWidget {
  const _BrandPanel();

  static const _features = [
    (Icons.work_outline_rounded, 'Güncel iş ilanlarını incele, tek dokunuşla başvur'),
    (Icons.qr_code_scanner_rounded, 'Vardiyalarını ve giriş-çıkışlarını takip et'),
    (Icons.account_balance_wallet_outlined, 'Kazançlarını, belgelerini ve avans taleplerini yönet'),
  ];

  @override
  Widget build(BuildContext context) {
    return DecoratedBox(
      decoration: const BoxDecoration(gradient: AppColors.brandGradient),
      child: ClipRect(
        child: Stack(
          children: [
            Positioned(top: -80, right: -60, child: _circle(280, 0.08)),
            Positioned(bottom: -100, left: -80, child: _circle(260, 0.06)),
            SafeArea(
              child: Padding(
                padding: const EdgeInsets.all(48),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    const AppLogo(size: 52, onDark: true, showName: true),
                    const Spacer(),
                    ConstrainedBox(
                      constraints: const BoxConstraints(maxWidth: 420),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          const Text(
                            AppConfig.appTagline,
                            style: TextStyle(color: Colors.white, fontSize: 30, fontWeight: FontWeight.w800, height: 1.25),
                          ),
                          const SizedBox(height: 28),
                          for (final (icon, text) in _features)
                            Padding(
                              padding: const EdgeInsets.only(bottom: 16),
                              child: Row(
                                children: [
                                  Container(
                                    padding: const EdgeInsets.all(10),
                                    decoration: BoxDecoration(
                                      color: Colors.white.withValues(alpha: 0.15),
                                      borderRadius: BorderRadius.circular(AppRadius.md),
                                    ),
                                    child: Icon(icon, color: Colors.white, size: 22),
                                  ),
                                  const SizedBox(width: 14),
                                  Expanded(
                                    child: Text(
                                      text,
                                      style: TextStyle(color: Colors.white.withValues(alpha: 0.92), fontSize: 15, height: 1.35),
                                    ),
                                  ),
                                ],
                              ),
                            ),
                        ],
                      ),
                    ),
                    const Spacer(flex: 2),
                  ],
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }

  static Widget _circle(double size, double alpha) => Container(
        width: size,
        height: size,
        decoration: BoxDecoration(shape: BoxShape.circle, color: Colors.white.withValues(alpha: alpha)),
      );
}

/// "Daha önce firmamızda çalıştıysanız..." bilgi notu (giriş ve kayıt).
class ReturningWorkerNote extends StatelessWidget {
  const ReturningWorkerNote({super.key});

  @override
  Widget build(BuildContext context) => const Padding(
        padding: EdgeInsets.only(bottom: 16),
        child: InfoBanner(
          icon: Icons.history_rounded,
          message:
              'Daha önce firmamızda çalıştıysanız yeni kayıt oluşturmayın; telefon numaranız ve şifrenizle giriş yapın.',
        ),
      );
}

/// Formun üstündeki hata kutusu.
class FormErrorBox extends StatelessWidget {
  const FormErrorBox({super.key, required this.message});
  final String message;

  @override
  Widget build(BuildContext context) => Padding(
        padding: const EdgeInsets.only(bottom: 16),
        child: InfoBanner(color: AppColors.error, icon: Icons.error_outline_rounded, message: message),
      );
}

/// "Metin + bağlantı" satırı (ör. "Hesabın yok mu? Kayıt ol").
class AuthLinkRow extends StatelessWidget {
  const AuthLinkRow({super.key, required this.text, required this.action, required this.onPressed});
  final String text;
  final String action;
  final VoidCallback onPressed;

  @override
  Widget build(BuildContext context) => Wrap(
        alignment: WrapAlignment.center,
        crossAxisAlignment: WrapCrossAlignment.center,
        children: [
          Text(text, style: TextStyle(color: context.palette.textMuted)),
          TextButton(onPressed: onPressed, child: Text(action, style: const TextStyle(fontWeight: FontWeight.w700))),
        ],
      );
}
