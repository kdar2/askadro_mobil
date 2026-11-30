import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../core/config/app_config.dart';
import '../../../core/network/api_exception.dart';
import '../../../core/providers.dart';
import '../../../core/router/app_routes.dart';
import '../../../core/theme/app_colors.dart';
import '../../../core/theme/app_theme.dart';
import '../../../core/widgets/widgets.dart';

class SettingsScreen extends ConsumerWidget {
  const SettingsScreen({super.key});

  Future<void> _logout(BuildContext context, WidgetRef ref) async {
    final ok = await showConfirmDialog(
      context,
      title: 'Çıkış Yap',
      message: 'Hesabınızdan çıkış yapmak istediğinize emin misiniz?',
      confirmLabel: 'Çıkış Yap',
      destructive: true,
      icon: Icons.logout_rounded,
    );
    if (!ok) return;
    await ref.read(sessionProvider.notifier).logout();
  }

  Future<void> _deleteAccount(BuildContext context) async {
    final ok = await showConfirmDialog(
      context,
      title: 'Hesabı Sil',
      message: 'Hesabınız ve ilişkili bilgileriniz kalıcı olarak silinecek. Bu işlem geri alınamaz. Devam etmek istiyor musunuz?',
      confirmLabel: 'Devam Et',
      destructive: true,
      icon: Icons.warning_amber_rounded,
    );
    if (!ok || !context.mounted) return;
    final messenger = ScaffoldMessenger.of(context);
    final deleted = await showDialog<bool>(
      context: context,
      barrierDismissible: false,
      builder: (_) => const _DeleteAccountDialog(),
    );
    if (deleted == true) {
      messenger.hideCurrentSnackBar();
      messenger.showSnackBar(const SnackBar(
        backgroundColor: AppColors.success,
        content: Row(
          children: [
            Icon(Icons.check_circle_rounded, color: Colors.white),
            SizedBox(width: 10),
            Expanded(child: Text('Hesabınız silindi.', style: TextStyle(color: Colors.white))),
          ],
        ),
      ));
    }
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final session = ref.watch(sessionProvider);
    final mode = ref.watch(themeModeProvider);
    final version = ref.watch(appVersionProvider).value ?? '';
    final loggedIn = session.isAuthenticated;

    return AppPage(
      title: 'Ayarlar',
      subtitle: 'Uygulama tercihlerinizi yönetin',
      children: [
        const SectionHeader(title: 'Görünüm', icon: Icons.palette_outlined),
        AppCard(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Text('Tema', style: TextStyle(fontWeight: FontWeight.w600, color: context.palette.text)),
              const SizedBox(height: 4),
              Text(
                'Sistem seçeneği, cihazınızın açık/koyu ayarını izler.',
                style: TextStyle(fontSize: 12, color: context.palette.textMuted),
              ),
              const SizedBox(height: 12),
              SegmentedButton<ThemeMode>(
                showSelectedIcon: false,
                segments: const [
                  ButtonSegment(value: ThemeMode.light, icon: Icon(Icons.light_mode_outlined), label: Text('Açık')),
                  ButtonSegment(value: ThemeMode.dark, icon: Icon(Icons.dark_mode_outlined), label: Text('Koyu')),
                  ButtonSegment(value: ThemeMode.system, icon: Icon(Icons.brightness_auto_outlined), label: Text('Sistem')),
                ],
                selected: {mode},
                onSelectionChanged: (s) => ref.read(themeModeProvider.notifier).set(s.first),
              ),
            ],
          ),
        ),
        const SizedBox(height: 16),
        const SectionHeader(title: 'Uygulama', icon: Icons.tune_rounded),
        _TileGroup(children: [
          if (loggedIn)
            _SettingsTile(
              icon: Icons.notifications_outlined,
              title: 'Bildirim ayarları',
              subtitle: 'Hangi bildirimleri alacağınızı seçin',
              onTap: () => context.push(AppRoutes.notificationSettings),
            ),
          if (loggedIn)
            _SettingsTile(
              icon: Icons.lock_outline_rounded,
              title: 'Şifre değiştir',
              subtitle: 'Hesap şifrenizi güncelleyin',
              color: AppColors.secondary,
              onTap: () => context.push(AppRoutes.changePassword),
            ),
          _SettingsTile(
            icon: Icons.support_agent_rounded,
            title: 'Yardım & Destek',
            subtitle: 'Sık sorulan sorular ve iletişim',
            color: AppColors.info,
            onTap: () => context.push(AppRoutes.support),
          ),
          _SettingsTile(
            icon: Icons.info_outline_rounded,
            title: 'Hakkımızda',
            subtitle: AppConfig.appName,
            color: AppColors.accent,
            onTap: () => context.push(AppRoutes.about),
          ),
          _SettingsTile(
            icon: Icons.verified_outlined,
            title: 'Uygulama sürümü',
            subtitle: version.isEmpty ? '-' : 'Sürüm $version',
            color: AppColors.neutral,
          ),
        ]),
        if (loggedIn) ...[
          const SizedBox(height: 16),
          const SectionHeader(title: 'Hesap', icon: Icons.person_outline_rounded),
          _TileGroup(children: [
            _SettingsTile(
              icon: Icons.logout_rounded,
              title: 'Çıkış Yap',
              subtitle: 'Bu cihazda oturumu kapatın',
              color: AppColors.error,
              destructive: true,
              onTap: () => _logout(context, ref),
            ),
            _SettingsTile(
              icon: Icons.delete_forever_rounded,
              title: 'Hesabı sil',
              subtitle: 'Hesabınızı kalıcı olarak silin',
              color: AppColors.error,
              destructive: true,
              onTap: () => _deleteAccount(context),
            ),
          ]),
        ],
      ],
    );
  }
}

class _TileGroup extends StatelessWidget {
  const _TileGroup({required this.children});
  final List<Widget> children;

  @override
  Widget build(BuildContext context) {
    return AppCard(
      padding: const EdgeInsets.symmetric(vertical: 4),
      child: Column(
        children: [
          for (var i = 0; i < children.length; i++) ...[
            if (i > 0) const Divider(indent: 64),
            children[i],
          ],
        ],
      ),
    );
  }
}

class _SettingsTile extends StatelessWidget {
  const _SettingsTile({
    required this.icon,
    required this.title,
    this.subtitle,
    this.onTap,
    this.color,
    this.destructive = false,
  });

  final IconData icon;
  final String title;
  final String? subtitle;
  final VoidCallback? onTap;
  final Color? color;
  final bool destructive;

  @override
  Widget build(BuildContext context) {
    return ListTile(
      onTap: onTap,
      contentPadding: const EdgeInsets.symmetric(horizontal: 16, vertical: 2),
      leading: IconBox(icon: icon, color: color, size: 20),
      title: Text(
        title,
        style: TextStyle(fontWeight: FontWeight.w600, color: destructive ? AppColors.error : context.palette.text),
      ),
      subtitle: subtitle == null
          ? null
          : Text(subtitle!, style: TextStyle(fontSize: 12, color: context.palette.textMuted)),
      trailing: onTap == null ? null : Icon(Icons.chevron_right_rounded, color: context.palette.textMuted),
    );
  }
}

/// Şifre ile hesap silme. Hata olursa pencere açık kalır ve mesaj gösterilir.
class _DeleteAccountDialog extends ConsumerStatefulWidget {
  const _DeleteAccountDialog();

  @override
  ConsumerState<_DeleteAccountDialog> createState() => _DeleteAccountDialogState();
}

class _DeleteAccountDialogState extends ConsumerState<_DeleteAccountDialog> {
  final _formKey = GlobalKey<FormState>();
  final _pw = TextEditingController();
  bool _busy = false;
  String? _fieldError;
  String? _error;

  @override
  void dispose() {
    _pw.dispose();
    super.dispose();
  }

  Future<void> _submit() async {
    if (!(_formKey.currentState?.validate() ?? false)) return;
    setState(() {
      _busy = true;
      _error = null;
      _fieldError = null;
    });
    try {
      await ref.read(sessionProvider.notifier).deleteAccount(_pw.text);
      if (mounted) Navigator.of(context).pop(true);
    } on ApiException catch (e) {
      if (!mounted) return;
      setState(() {
        _fieldError = e.fieldError('password');
        _error = _fieldError == null ? e.message : null;
      });
    } catch (_) {
      if (mounted) setState(() => _error = 'Hesap silinemedi. Lütfen tekrar deneyin.');
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    return AlertDialog(
      icon: const Icon(Icons.delete_forever_rounded, color: AppColors.error, size: 32),
      title: const Text('Hesabı sil'),
      content: SizedBox(
        width: 400,
        child: Form(
          key: _formKey,
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              const Text('Güvenliğiniz için mevcut şifrenizi girin.'),
              const SizedBox(height: 14),
              AppTextField(
                label: 'Mevcut şifre',
                controller: _pw,
                obscure: true,
                icon: Icons.lock_outline_rounded,
                autofillHints: const [AutofillHints.password],
                validator: (v) => (v == null || v.isEmpty) ? 'Şifrenizi girin' : null,
                errorText: _fieldError,
                onChanged: (_) {
                  if (_fieldError != null) setState(() => _fieldError = null);
                },
                onSubmitted: (_) => _submit(),
              ),
              if (_error != null)
                InfoBanner(color: AppColors.error, icon: Icons.error_outline_rounded, message: _error!),
            ],
          ),
        ),
      ),
      actions: [
        TextButton(
          onPressed: _busy ? null : () => Navigator.of(context).pop(false),
          child: Text('Vazgeç', style: TextStyle(color: context.palette.textMuted)),
        ),
        PrimaryButton(
          label: 'Hesabımı Sil',
          color: AppColors.error,
          expanded: false,
          loading: _busy,
          onPressed: _submit,
        ),
      ],
    );
  }
}
