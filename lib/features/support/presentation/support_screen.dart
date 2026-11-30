import 'package:flutter/material.dart';
import 'package:url_launcher/url_launcher.dart';

import '../../../core/config/app_config.dart';
import '../../../core/theme/app_colors.dart';
import '../../../core/theme/app_theme.dart';
import '../../../core/utils/formatters.dart';
import '../../../core/widgets/widgets.dart';

/// Yardım & Destek: iletişim kanalları (yalnızca tanımlı olanlar), SSS,
/// çalışma saatleri. API yok.
class SupportScreen extends StatelessWidget {
  const SupportScreen({super.key});

  static const _faq = <(String, String)>[
    (
      'Nasıl iş başvurusu yapabilirim?',
      'İş İlanları sayfasından uygun pozisyonları görüntüleyebilir, ilan ayrıntısından başvurunuzu yapabilirsiniz. '
          'Başvurularınızın durumunu Başvurularım sayfasından takip edebilirsiniz.'
    ),
    (
      'Profilimi nasıl güncellerim?',
      'Profil sayfasından kişisel, iletişim ve eğitim bilgilerinizi düzenleyebilirsiniz. '
          'Bazı alanlar yöneticiniz tarafından düzenlemeye kapatılmış olabilir.'
    ),
    (
      'Belgelerimi nasıl yüklerim?',
      'Belgelerim sayfasından gerekli evraklarınızı (kimlik, sağlık raporu, adli sicil kaydı vb.) '
          'fotoğraf veya dosya olarak yükleyebilir ve durumlarını takip edebilirsiniz.'
    ),
    (
      'QR kod ile giriş nasıl yapılır?',
      'Hesabınız onaylandıktan sonra Giriş/Çıkış sekmesinden iş yerindeki QR kodu okutarak vardiya girişi ve çıkışı '
          'yapabilirsiniz. İşlem sırasında konum izni gerekir; iş yerine yakın olmanız beklenir.'
    ),
    (
      'Avans talebini nasıl oluştururum?',
      'Avans sayfasında "Yeni Talep Oluştur" butonuna dokunun; tutarı ve sebebi girin, ekrandaki dilekçe metnini '
          'kâğıda yazıp imzalayın ve fotoğrafını ekleyin. Talebiniz proje müdürü ve yönetici onayından sonra ödenir.'
    ),
    (
      'Çalışma saatlerimi ve hakedişimi nereden görürüm?',
      'Kazançlarım sayfasında ay seçerek çalıştığınız gün ve saatleri, hakediş ve ödemelerinizi görebilirsiniz. '
          'Bilgiler puantaj kesinleştikten sonra görünür; bazı bilgiler yöneticinizin izin ayarlarına bağlıdır.'
    ),
    (
      'Hesabım neden onay bekliyor?',
      'Kayıt ve başvuru formunuz yönetici tarafından incelenir. Onaylandığınızda vardiya, QR giriş, avans ve '
          'kazanç ekranları açılır. Başvuru durumunuzu ekranın altındaki bilgi şeridinden takip edebilirsiniz.'
    ),
  ];

  @override
  Widget build(BuildContext context) {
    final channels = <Widget>[
      if (AppConfig.supportPhone.trim().isNotEmpty)
        _ChannelTile(
          icon: Icons.phone_rounded,
          color: AppColors.primary,
          title: 'Telefon',
          value: _displayPhone(AppConfig.supportPhone),
          uri: Uri(scheme: 'tel', path: _dialable(AppConfig.supportPhone)),
          failMessage: 'Arama başlatılamadı.',
        ),
      if (AppConfig.supportEmail.trim().isNotEmpty)
        _ChannelTile(
          icon: Icons.email_rounded,
          color: AppColors.accent,
          title: 'E-posta',
          value: AppConfig.supportEmail.trim(),
          uri: Uri(
            scheme: 'mailto',
            path: AppConfig.supportEmail.trim(),
            query: 'subject=${Uri.encodeComponent('${AppConfig.appName} - Destek Talebi')}',
          ),
          failMessage: 'E-posta uygulaması açılamadı.',
        ),
      if (AppConfig.supportWhatsapp.trim().isNotEmpty)
        _ChannelTile(
          icon: Icons.chat_rounded,
          color: AppColors.success,
          title: 'WhatsApp',
          value: _displayPhone(AppConfig.supportWhatsapp),
          uri: Uri.parse('https://wa.me/${_waNumber(AppConfig.supportWhatsapp)}'),
          failMessage: 'WhatsApp açılamadı.',
        ),
    ];

    return AppPage(
      title: 'Yardım & Destek',
      subtitle: 'Sorularınız için buradayız',
      maxWidth: Breakpoints.list,
      children: [
        LayoutBuilder(builder: (context, c) {
          final contact = _ContactSection(channels: channels);
          const hours = _WorkingHoursCard();
          final faq = _FaqSection(items: _faq);
          if (c.maxWidth >= 860) {
            return Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Expanded(flex: 3, child: faq),
                const SizedBox(width: 20),
                Expanded(
                  flex: 2,
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [contact, const SizedBox(height: 16), hours],
                  ),
                ),
              ],
            );
          }
          return Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [contact, const SizedBox(height: 16), faq, const SizedBox(height: 16), hours],
          );
        }),
      ],
    );
  }

  static String _digits(String s) => s.replaceAll(RegExp(r'\D'), '');

  /// `tel:` için: `+` korunur, diğer işaretler atılır.
  static String _dialable(String s) => (s.trim().startsWith('+') ? '+' : '') + _digits(s);

  /// wa.me ülke kodlu numara ister: 0 ile başlıyorsa veya 10 haneyse 90 eklenir.
  static String _waNumber(String s) {
    var d = _digits(s);
    if (d.startsWith('0')) d = d.substring(1);
    if (d.length == 10) d = '90$d';
    return d;
  }

  static String _displayPhone(String s) {
    final d = _digits(s);
    // Türkiye numarası ise biçimlendir; değilse olduğu gibi göster.
    if (d.length == 10 || (d.length == 11 && d.startsWith('0')) || (d.length == 12 && d.startsWith('90'))) {
      return Fmt.phone(d);
    }
    return s.trim();
  }
}

class _ContactSection extends StatelessWidget {
  const _ContactSection({required this.channels});
  final List<Widget> channels;

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        const SectionHeader(title: 'Bize ulaşın', icon: Icons.support_agent_rounded),
        if (channels.isEmpty)
          const InfoBanner(
            icon: Icons.schedule_rounded,
            title: 'İletişim bilgileri yakında',
            message: 'Destek kanallarımız kısa süre içinde burada yer alacak. '
                'Bu sırada sorularınızı çalıştığınız birimin yöneticisine iletebilirsiniz.',
          )
        else
          AppCard(
            padding: const EdgeInsets.symmetric(vertical: 4),
            child: Column(
              children: [
                for (var i = 0; i < channels.length; i++) ...[
                  if (i > 0) const Divider(indent: 64),
                  channels[i],
                ],
              ],
            ),
          ),
      ],
    );
  }
}

class _ChannelTile extends StatelessWidget {
  const _ChannelTile({
    required this.icon,
    required this.color,
    required this.title,
    required this.value,
    required this.uri,
    required this.failMessage,
  });

  final IconData icon;
  final Color color;
  final String title;
  final String value;
  final Uri uri;
  final String failMessage;

  Future<void> _open(BuildContext context) async {
    var ok = false;
    try {
      ok = await launchUrl(uri, mode: LaunchMode.externalApplication);
    } catch (_) {
      ok = false;
    }
    if (!ok && context.mounted) showSnack(context, failMessage, type: SnackType.error);
  }

  @override
  Widget build(BuildContext context) {
    return ListTile(
      onTap: () => _open(context),
      contentPadding: const EdgeInsets.symmetric(horizontal: 16, vertical: 4),
      leading: IconBox(icon: icon, color: color, size: 20),
      title: Text(title, style: const TextStyle(fontWeight: FontWeight.w600)),
      subtitle: Text(value, style: TextStyle(color: context.palette.textMuted)),
      trailing: Icon(Icons.open_in_new_rounded, size: 18, color: context.palette.textMuted),
    );
  }
}

class _FaqSection extends StatelessWidget {
  const _FaqSection({required this.items});
  final List<(String, String)> items;

  @override
  Widget build(BuildContext context) {
    final primary = Theme.of(context).colorScheme.primary;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        const SectionHeader(title: 'Sık sorulan sorular', icon: Icons.help_outline_rounded),
        AppCard(
          padding: const EdgeInsets.symmetric(vertical: 4),
          child: Theme(
            data: Theme.of(context).copyWith(dividerColor: Colors.transparent),
            child: Column(
              children: [
                for (var i = 0; i < items.length; i++) ...[
                  if (i > 0) Divider(indent: 16, endIndent: 16, color: context.palette.border),
                  ExpansionTile(
                    tilePadding: const EdgeInsets.symmetric(horizontal: 16),
                    childrenPadding: const EdgeInsets.fromLTRB(16, 0, 16, 14),
                    iconColor: primary,
                    title: Text(items[i].$1, style: const TextStyle(fontWeight: FontWeight.w600, fontSize: 14)),
                    children: [
                      Container(
                        width: double.infinity,
                        padding: const EdgeInsets.all(12),
                        decoration: BoxDecoration(
                          color: primary.withValues(alpha: 0.06),
                          borderRadius: BorderRadius.circular(AppRadius.md),
                        ),
                        child: Text(items[i].$2, style: const TextStyle(fontSize: 13, height: 1.5)),
                      ),
                    ],
                  ),
                ],
              ],
            ),
          ),
        ),
      ],
    );
  }
}

class _WorkingHoursCard extends StatelessWidget {
  const _WorkingHoursCard();

  // DOĞRULANMADI: saatler eski uygulamadaki statik metinden alındı; gerçek
  // destek saatleri ürün sahibinden teyit edilmeli.
  static const _rows = [
    ('Pazartesi – Cuma', '09:00 – 18:00'),
    ('Cumartesi', '10:00 – 14:00'),
    ('Pazar', 'Kapalı'),
  ];

  @override
  Widget build(BuildContext context) {
    final muted = context.palette.textMuted;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        const SectionHeader(title: 'Çalışma saatleri', icon: Icons.access_time_rounded),
        AppCard(
          child: Column(
            children: [
              for (var i = 0; i < _rows.length; i++) ...[
                if (i > 0) const SizedBox(height: 8),
                Row(
                  children: [
                    Expanded(child: Text(_rows[i].$1, style: TextStyle(color: muted))),
                    Text(
                      _rows[i].$2,
                      style: TextStyle(
                        fontWeight: FontWeight.w700,
                        color: _rows[i].$2 == 'Kapalı' ? AppColors.error : null,
                      ),
                    ),
                  ],
                ),
              ],
            ],
          ),
        ),
      ],
    );
  }
}
