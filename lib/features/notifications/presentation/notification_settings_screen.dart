import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/theme/app_colors.dart';
import '../../../core/theme/app_theme.dart';
import '../../../core/widgets/widgets.dart';
import '../providers/notification_prefs_provider.dart';

/// Bildirim tercihleri (cihazda saklanır). Anlık bildirim (push) henüz
/// yapılandırılmadığı için bu tercihler şimdilik bir şeyi tetiklemez; ekran
/// bunu açıkça söyler.
class NotificationSettingsScreen extends ConsumerWidget {
  const NotificationSettingsScreen({super.key});

  static const _items = [
    (NotificationPrefCategory.job, 'İş ve Vardiya', 'İş teklifleri, vardiya kabul/ret ve hatırlatmalar', Icons.work_outline_rounded, null),
    (NotificationPrefCategory.document, 'Belge', 'Evrak onayı, eksik ve süresi dolan belgeler', Icons.description_outlined, AppColors.secondary),
    (NotificationPrefCategory.payment, 'Ödeme ve Avans', 'Ödemeler, avans talepleri ve sonuçları', Icons.payments_outlined, AppColors.accent),
    (NotificationPrefCategory.general, 'Genel', 'Duyurular ve genel bilgilendirmeler', Icons.campaign_outlined, AppColors.info),
  ];

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final prefs = ref.watch(notificationPrefsProvider);
    final ctrl = ref.read(notificationPrefsProvider.notifier);
    final primary = Theme.of(context).colorScheme.primary;

    return AppPage(
      title: 'Bildirim Ayarları',
      subtitle: 'Hangi bildirimleri almak istediğinizi seçin',
      children: [
        const InfoBanner(
          icon: Icons.notifications_paused_outlined,
          color: AppColors.info,
          title: 'Anlık bildirimler yakında',
          message: 'Telefon ve tarayıcı bildirimleri henüz etkin değil. Tercihleriniz bu cihazda kaydedilir ve '
              'anlık bildirimler açıldığında uygulanır. Bildirimlerinizi uygulama içindeki Bildirimler sayfasından '
              'her zaman görebilirsiniz.',
        ),
        const SizedBox(height: 20),
        const SectionHeader(title: 'Genel', icon: Icons.tune_rounded),
        AppCard(
          padding: const EdgeInsets.symmetric(vertical: 4),
          child: SwitchListTile(
            value: prefs.all,
            onChanged: ctrl.setAll,
            secondary: IconBox(icon: Icons.notifications_active_rounded, color: primary),
            title: const Text('Tüm Bildirimler', style: TextStyle(fontWeight: FontWeight.w600)),
            subtitle: Text('Bildirimleri aç veya kapat', style: TextStyle(color: context.palette.textMuted)),
          ),
        ),
        const SizedBox(height: 20),
        const SectionHeader(title: 'Bildirim Kategorileri', icon: Icons.category_outlined),
        if (!prefs.all) ...[
          const InfoBanner(
            color: AppColors.warning,
            message: 'Tüm bildirimler kapalı. Kategorileri düzenlemek için bildirimleri açın.',
          ),
          const SizedBox(height: 12),
        ],
        AnimatedOpacity(
          duration: const Duration(milliseconds: 200),
          opacity: prefs.all ? 1 : 0.45,
          child: AppCard(
            padding: const EdgeInsets.symmetric(vertical: 4),
            child: Column(
              children: [
                for (var i = 0; i < _items.length; i++) ...[
                  if (i > 0) const Divider(indent: 16, endIndent: 16),
                  SwitchListTile(
                    value: prefs.isOn(_items[i].$1),
                    onChanged: prefs.all ? (v) => ctrl.setCategory(_items[i].$1, v) : null,
                    secondary: IconBox(icon: _items[i].$4, color: _items[i].$5 ?? primary),
                    title: Text(_items[i].$2, style: const TextStyle(fontWeight: FontWeight.w600)),
                    subtitle: Text(_items[i].$3, style: TextStyle(color: context.palette.textMuted)),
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
