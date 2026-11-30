import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:url_launcher/url_launcher.dart';

import '../../../core/config/app_config.dart';
import '../../../core/providers.dart';
import '../../../core/theme/app_colors.dart';
import '../../../core/theme/app_theme.dart';
import '../../../core/widgets/widgets.dart';

/// Hakkımızda. Marka netleşmediği için firma adı geçmez; [AppConfig.appName] kullanılır.
class AboutScreen extends ConsumerWidget {
  const AboutScreen({super.key});

  static const _services = ['Garson', 'Barmen', 'Aşçı', 'Barista', 'Housekeeping', 'Host & Hostes'];

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final version = ref.watch(appVersionProvider).value ?? '';
    final website = AppConfig.companyWebsite.trim();
    final email = AppConfig.supportEmail.trim();

    final cards = <Widget>[
      const _ContentCard(
        icon: Icons.apartment_rounded,
        color: AppColors.primary,
        title: 'Biz kimiz?',
        body: 'Turizm, otelcilik, etkinlik ve karma sektörlerde profesyonel personel çözümleri sunan, '
            'operasyon gücü yüksek bir insan kaynakları ekibiyiz.',
      ),
      _ContentCard(
        icon: Icons.groups_rounded,
        color: AppColors.accent,
        title: 'Hizmetlerimiz',
        body: 'Uzun yıllara dayanan sektör deneyimimizle; garson, barmen, aşçı, barista, housekeeping, '
            'host & hostes ve genel hizmet personeli alanlarında otel ve markalara güvenilir kadrolar sağlıyoruz.',
        footer: Wrap(
          spacing: 8,
          runSpacing: 8,
          children: [
            for (final s in _services)
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
                decoration: BoxDecoration(
                  color: AppColors.accent.withValues(alpha: 0.12),
                  borderRadius: BorderRadius.circular(AppRadius.lg),
                ),
                child: Text(s, style: const TextStyle(fontSize: 13, fontWeight: FontWeight.w600)),
              ),
          ],
        ),
      ),
      const _ContentCard(
        icon: Icons.phone_android_rounded,
        color: AppColors.secondary,
        title: 'Dijital altyapı',
        body: 'Operasyon süreçlerimizi mobil uyumlu dijital altyapımız, güçlü ekip koordinasyonumuz ve hızlı '
            'iletişim modelimizle yönetiyor; iş ortaklarımıza kesintisiz hizmet, çalışanlarımıza ise '
            'sürdürülebilir kariyer fırsatları sunuyoruz.',
      ),
      _ContentCard(
        icon: Icons.handshake_rounded,
        color: AppColors.primary,
        title: 'Kurumsal yaklaşımımız',
        body: '“Doğru personelin doğru projede görev almasını sağlayan yaklaşımımız, uzun yıllardır süren '
            'iş birliklerimizin temelini oluşturur.”',
        italic: true,
        footer: const Wrap(
          spacing: 8,
          runSpacing: 8,
          children: [
            _ValueChip(icon: Icons.visibility_rounded, label: 'Şeffaflık'),
            _ValueChip(icon: Icons.star_rounded, label: 'Profesyonellik'),
            _ValueChip(icon: Icons.trending_up_rounded, label: 'Verimlilik'),
            _ValueChip(icon: Icons.sentiment_satisfied_rounded, label: 'Memnuniyet'),
          ],
        ),
      ),
    ];

    return AppPage(
      title: 'Hakkımızda',
      subtitle: AppConfig.appName,
      maxWidth: Breakpoints.list,
      header: const _Hero(),
      children: [
        const _PrinciplesRow(),
        const SizedBox(height: 16),
        LayoutBuilder(builder: (context, c) {
          if (c.maxWidth < 760) {
            return Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                for (final card in cards) ...[card, const SizedBox(height: 12)],
              ],
            );
          }
          final left = [for (var i = 0; i < cards.length; i += 2) cards[i]];
          final right = [for (var i = 1; i < cards.length; i += 2) cards[i]];
          Widget col(List<Widget> l) => Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [for (final w in l) ...[w, const SizedBox(height: 12)]],
              );
          return Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [Expanded(child: col(left)), const SizedBox(width: 12), Expanded(child: col(right))],
          );
        }),
        if (website.isNotEmpty || email.isNotEmpty) ...[
          const SizedBox(height: 4),
          const SectionHeader(title: 'İletişim', icon: Icons.contact_mail_rounded),
          AppCard(
            padding: const EdgeInsets.symmetric(vertical: 4),
            child: Column(
              children: [
                if (website.isNotEmpty)
                  _LinkTile(
                    icon: Icons.language_rounded,
                    color: AppColors.primary,
                    title: 'Web sitesi',
                    value: website.replaceFirst(RegExp(r'^https?://'), ''),
                    uri: Uri.parse(website.startsWith('http') ? website : 'https://$website'),
                  ),
                if (website.isNotEmpty && email.isNotEmpty) const Divider(indent: 64),
                if (email.isNotEmpty)
                  _LinkTile(
                    icon: Icons.email_rounded,
                    color: AppColors.accent,
                    title: 'E-posta',
                    value: email,
                    uri: Uri(scheme: 'mailto', path: email),
                  ),
              ],
            ),
          ),
        ],
        const SizedBox(height: 20),
        Center(
          child: Text(
            version.isEmpty ? AppConfig.appName : '${AppConfig.appName} · Sürüm $version',
            style: TextStyle(fontSize: 12, color: context.palette.textMuted),
          ),
        ),
      ],
    );
  }
}

class _Hero extends StatelessWidget {
  const _Hero();

  @override
  Widget build(BuildContext context) {
    return Column(
      children: [
        const AppLogo(size: 64),
        const SizedBox(height: 12),
        Text(
          AppConfig.appName,
          textAlign: TextAlign.center,
          style: const TextStyle(fontSize: 22, fontWeight: FontWeight.w800),
        ),
        const SizedBox(height: 4),
        Text(
          AppConfig.appTagline,
          textAlign: TextAlign.center,
          style: TextStyle(color: context.palette.textMuted),
        ),
        const SizedBox(height: 12),
        Container(
          padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 6),
          decoration: BoxDecoration(gradient: AppColors.brandGradient, borderRadius: BorderRadius.circular(AppRadius.xl)),
          child: const Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              Icon(Icons.workspace_premium_rounded, color: Colors.white, size: 18),
              SizedBox(width: 6),
              // DOĞRULANMADI: eski uygulamadaki "30+ Yıllık Deneyim" ifadesi firma
              // adına bağlı bir iddiaydı; marka netleşene kadar genel ifade.
              Flexible(
                child: Text(
                  'Sektörde uzun yıllara dayanan deneyim',
                  style: TextStyle(color: Colors.white, fontWeight: FontWeight.w600, fontSize: 13),
                ),
              ),
            ],
          ),
        ),
      ],
    );
  }
}

class _PrinciplesRow extends StatelessWidget {
  const _PrinciplesRow();

  @override
  Widget build(BuildContext context) {
    const items = [
      (Icons.verified_user_rounded, 'Güven', AppColors.primary),
      (Icons.lightbulb_rounded, 'Çözüm', AppColors.accent),
      (Icons.flash_on_rounded, 'Güç', AppColors.secondary),
    ];
    return Row(
      children: [
        for (var i = 0; i < items.length; i++) ...[
          if (i > 0) const SizedBox(width: 10),
          Expanded(
            child: AppCard(
              padding: const EdgeInsets.symmetric(vertical: 14, horizontal: 8),
              child: Column(
                children: [
                  IconBox(icon: items[i].$1, color: items[i].$3),
                  const SizedBox(height: 8),
                  Text(items[i].$2, style: const TextStyle(fontWeight: FontWeight.w700)),
                ],
              ),
            ),
          ),
        ],
      ],
    );
  }
}

class _ContentCard extends StatelessWidget {
  const _ContentCard({
    required this.icon,
    required this.color,
    required this.title,
    required this.body,
    this.footer,
    this.italic = false,
  });

  final IconData icon;
  final Color color;
  final String title;
  final String body;
  final Widget? footer;
  final bool italic;

  @override
  Widget build(BuildContext context) {
    return AppCard(
      padding: const EdgeInsets.all(18),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              IconBox(icon: icon, color: color, size: 20),
              const SizedBox(width: 10),
              Expanded(child: Text(title, style: const TextStyle(fontSize: 16, fontWeight: FontWeight.w700))),
            ],
          ),
          const SizedBox(height: 12),
          Text(
            body,
            style: TextStyle(
              fontSize: 14,
              height: 1.6,
              fontStyle: italic ? FontStyle.italic : FontStyle.normal,
              color: context.palette.text,
            ),
          ),
          if (footer != null) ...[const SizedBox(height: 12), footer!],
        ],
      ),
    );
  }
}

class _ValueChip extends StatelessWidget {
  const _ValueChip({required this.icon, required this.label});
  final IconData icon;
  final String label;

  @override
  Widget build(BuildContext context) {
    final primary = Theme.of(context).colorScheme.primary;
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
      decoration: BoxDecoration(
        color: primary.withValues(alpha: 0.1),
        borderRadius: BorderRadius.circular(AppRadius.lg),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(icon, size: 16, color: primary),
          const SizedBox(width: 6),
          Text(label, style: const TextStyle(fontSize: 13, fontWeight: FontWeight.w600)),
        ],
      ),
    );
  }
}

class _LinkTile extends StatelessWidget {
  const _LinkTile({required this.icon, required this.color, required this.title, required this.value, required this.uri});
  final IconData icon;
  final Color color;
  final String title;
  final String value;
  final Uri uri;

  @override
  Widget build(BuildContext context) {
    return ListTile(
      onTap: () async {
        var ok = false;
        try {
          ok = await launchUrl(uri, mode: LaunchMode.externalApplication);
        } catch (_) {
          ok = false;
        }
        if (!ok && context.mounted) showSnack(context, 'Bağlantı açılamadı.', type: SnackType.error);
      },
      contentPadding: const EdgeInsets.symmetric(horizontal: 16, vertical: 4),
      leading: IconBox(icon: icon, color: color, size: 20),
      title: Text(title, style: const TextStyle(fontWeight: FontWeight.w600)),
      subtitle: Text(value, style: TextStyle(color: context.palette.textMuted)),
      trailing: Icon(Icons.open_in_new_rounded, size: 18, color: context.palette.textMuted),
    );
  }
}
