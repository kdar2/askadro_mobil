import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../features/completion/presentation/completion_banner.dart';
import '../../features/notifications/providers/unread_count_provider.dart';
import '../config/app_config.dart';
import '../providers.dart';
import '../router/app_routes.dart';
import '../session/session_models.dart';
import '../theme/app_colors.dart';
import '../theme/app_theme.dart';
import '../widgets/app_logo.dart';
import '../widgets/feedback.dart';
import '../widgets/responsive.dart';

class NavItem {
  const NavItem(this.path, this.label, this.icon, this.activeIcon, {this.badge = false});
  final String path;
  final String label;
  final IconData icon;
  final IconData activeIcon;
  final bool badge;
}

const _approvedPrimary = [
  NavItem(AppRoutes.dashboard, 'Ana Sayfa', Icons.space_dashboard_outlined, Icons.space_dashboard_rounded),
  NavItem(AppRoutes.qr, 'Giriş/Çıkış', Icons.qr_code_scanner_rounded, Icons.qr_code_scanner_rounded),
  NavItem(AppRoutes.notifications, 'Bildirimler', Icons.notifications_none_rounded, Icons.notifications_rounded, badge: true),
  NavItem(AppRoutes.profile, 'Profil', Icons.person_outline_rounded, Icons.person_rounded),
];

const _approvedSecondary = [
  NavItem(AppRoutes.finance, 'Kazançlarım', Icons.insights_outlined, Icons.insights_rounded),
  NavItem(AppRoutes.advance, 'Avans', Icons.account_balance_wallet_outlined, Icons.account_balance_wallet_rounded),
  NavItem(AppRoutes.documents, 'Belgelerim', Icons.folder_outlined, Icons.folder_rounded),
  NavItem(AppRoutes.jobs, 'İş İlanları', Icons.work_outline_rounded, Icons.work_rounded),
  NavItem(AppRoutes.settings, 'Ayarlar', Icons.settings_outlined, Icons.settings_rounded),
  NavItem(AppRoutes.support, 'Yardım & Destek', Icons.support_agent_outlined, Icons.support_agent_rounded),
  NavItem(AppRoutes.about, 'Hakkımızda', Icons.info_outline_rounded, Icons.info_rounded),
];

const _pendingItems = [
  NavItem(AppRoutes.jobs, 'İş İlanları', Icons.work_outline_rounded, Icons.work_rounded),
  NavItem(AppRoutes.myApplications, 'Başvurularım', Icons.assignment_outlined, Icons.assignment_rounded),
  NavItem(AppRoutes.profile, 'Profil', Icons.person_outline_rounded, Icons.person_rounded),
];

const _pendingSecondary = [
  NavItem(AppRoutes.notifications, 'Bildirimler', Icons.notifications_none_rounded, Icons.notifications_rounded, badge: true),
  NavItem(AppRoutes.settings, 'Ayarlar', Icons.settings_outlined, Icons.settings_rounded),
  NavItem(AppRoutes.support, 'Yardım & Destek', Icons.support_agent_outlined, Icons.support_agent_rounded),
  NavItem(AppRoutes.about, 'Hakkımızda', Icons.info_outline_rounded, Icons.info_rounded),
];

const _guestSecondary = [
  NavItem(AppRoutes.support, 'Yardım & Destek', Icons.support_agent_outlined, Icons.support_agent_rounded),
  NavItem(AppRoutes.about, 'Hakkımızda', Icons.info_outline_rounded, Icons.info_rounded),
];

/// Uygulama kabuğu.
///
/// - Geniş ekran (web/tablet): solda kalıcı yan menü.
/// - Telefon: altta gezinme çubuğu; onaylı kullanıcıda ek öğeler "Menü"de.
/// - Onaysız kullanıcıda altta profil tamamlama bandı.
class AppShell extends ConsumerWidget {
  const AppShell({super.key, required this.location, required this.child});
  final String location;
  final Widget child;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final session = ref.watch(sessionProvider);
    _listenExpired(context, ref);

    final primary = session.isApproved ? _approvedPrimary : _pendingItems;
    final secondary = session.isApproved
        ? _approvedSecondary
        : (session.isAuthenticated ? _pendingSecondary : _guestSecondary);
    final unread = session.isAuthenticated ? ref.watch(unreadNotificationsCountProvider) : 0;
    final banner = session.isPendingWorker ? const CompletionBanner() : const SizedBox.shrink();

    if (context.isWide) {
      return Scaffold(
        body: Row(
          children: [
            _Sidebar(
              items: [...primary, ...secondary.where((s) => !primary.any((p) => p.path == s.path))],
              location: location,
              unread: unread,
              session: session,
            ),
            Expanded(
              child: Column(children: [banner, Expanded(child: child)]),
            ),
          ],
        ),
      );
    }

    final index = _indexOf(primary, location);
    return Scaffold(
      body: Column(children: [Expanded(child: child), banner]),
      drawer: _MenuDrawer(items: secondary, location: location, unread: unread, session: session),
      bottomNavigationBar: Builder(
        builder: (ctx) => NavigationBar(
          selectedIndex: index < 0 ? primary.length : index,
          height: 68,
          onDestinationSelected: (i) {
            if (i == primary.length) {
              Scaffold.of(ctx).openDrawer();
            } else {
              context.go(primary[i].path);
            }
          },
          destinations: [
            for (final it in primary)
              NavigationDestination(
                icon: _badged(Icon(it.icon), it.badge ? unread : 0),
                selectedIcon: _badged(Icon(it.activeIcon), it.badge ? unread : 0),
                label: it.label,
              ),
            const NavigationDestination(icon: Icon(Icons.menu_rounded), label: 'Menü'),
          ],
        ),
      ),
    );
  }

  static int _indexOf(List<NavItem> items, String location) {
    // En uzun eşleşen yol (ör. /profile/personal → /profile).
    var best = -1;
    var bestLen = 0;
    for (var i = 0; i < items.length; i++) {
      final p = items[i].path;
      if ((location == p || location.startsWith('$p/')) && p.length > bestLen) {
        best = i;
        bestLen = p.length;
      }
    }
    return best;
  }

  static Widget _badged(Widget icon, int count) => Badge(
        isLabelVisible: count > 0,
        label: Text(count > 99 ? '99+' : '$count'),
        backgroundColor: AppColors.error,
        child: icon,
      );

  void _listenExpired(BuildContext context, WidgetRef ref) {
    ref.listen<SessionState>(sessionProvider, (prev, next) {
      final code = next.expiredCode;
      if (code == null || prev?.expiredCode == code) return;
      final msg = code == 'SESSION_EXPIRED_NEW_LOGIN'
          ? 'Hesabınız başka bir cihazda açıldı. Devam etmek için tekrar giriş yapın.'
          : code == 'DEVICE_MISMATCH'
              ? 'Oturumunuz bu cihazda geçersiz. Lütfen tekrar giriş yapın.'
              : 'Oturumunuzun süresi doldu. Lütfen tekrar giriş yapın.';
      showSnack(context, msg, type: SnackType.warning);
      ref.read(sessionProvider.notifier).clearExpiredNotice();
    });
  }
}

Future<void> _confirmLogout(BuildContext context, WidgetRef ref) async {
  final ok = await showConfirmDialog(
    context,
    title: 'Çıkış Yap',
    message: 'Hesabınızdan çıkış yapmak istediğinize emin misiniz?',
    confirmLabel: 'Çıkış Yap',
    destructive: true,
    icon: Icons.logout_rounded,
  );
  if (ok) await ref.read(sessionProvider.notifier).logout();
}

class _Sidebar extends ConsumerWidget {
  const _Sidebar({required this.items, required this.location, required this.unread, required this.session});
  final List<NavItem> items;
  final String location;
  final int unread;
  final SessionState session;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final selected = AppShell._indexOf(items, location);
    final p = context.palette;
    return Container(
      width: 260,
      decoration: BoxDecoration(color: p.card, border: Border(right: BorderSide(color: p.border))),
      child: SafeArea(
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            const Padding(
              padding: EdgeInsets.fromLTRB(20, 20, 20, 24),
              child: Align(alignment: Alignment.centerLeft, child: AppLogo(size: 40, showName: true)),
            ),
            Expanded(
              child: ListView(
                padding: const EdgeInsets.symmetric(horizontal: 12),
                children: [
                  for (var i = 0; i < items.length; i++)
                    _NavTile(item: items[i], selected: i == selected, badge: items[i].badge ? unread : 0),
                ],
              ),
            ),
            const Divider(),
            _AccountTile(session: session, onLogout: () => _confirmLogout(context, ref)),
          ],
        ),
      ),
    );
  }
}

class _MenuDrawer extends ConsumerWidget {
  const _MenuDrawer({required this.items, required this.location, required this.unread, required this.session});
  final List<NavItem> items;
  final String location;
  final int unread;
  final SessionState session;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final selected = AppShell._indexOf(items, location);
    return Drawer(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Container(
            decoration: const BoxDecoration(gradient: AppColors.brandGradient),
            padding: EdgeInsets.fromLTRB(20, MediaQuery.paddingOf(context).top + 20, 20, 20),
            child: const Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                AppLogo(size: 44, onDark: true),
                SizedBox(height: 14),
                Text(AppConfig.appName, style: TextStyle(color: Colors.white, fontSize: 22, fontWeight: FontWeight.w800)),
                SizedBox(height: 2),
                Text(AppConfig.appTagline, style: TextStyle(color: Colors.white70, fontSize: 13)),
              ],
            ),
          ),
          Expanded(
            child: ListView(
              padding: const EdgeInsets.all(12),
              children: [
                for (var i = 0; i < items.length; i++)
                  _NavTile(
                    item: items[i],
                    selected: i == selected,
                    badge: items[i].badge ? unread : 0,
                    onBeforeNavigate: () => Navigator.of(context).pop(),
                  ),
              ],
            ),
          ),
          const Divider(),
          SafeArea(
            top: false,
            child: _AccountTile(session: session, onLogout: () {
              Navigator.of(context).pop();
              _confirmLogout(context, ref);
            }),
          ),
        ],
      ),
    );
  }
}

class _NavTile extends StatelessWidget {
  const _NavTile({required this.item, required this.selected, this.badge = 0, this.onBeforeNavigate});
  final NavItem item;
  final bool selected;
  final int badge;
  final VoidCallback? onBeforeNavigate;

  @override
  Widget build(BuildContext context) {
    final c = Theme.of(context).colorScheme.primary;
    final p = context.palette;
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 2),
      child: Material(
        color: selected ? c.withValues(alpha: 0.10) : Colors.transparent,
        borderRadius: BorderRadius.circular(AppRadius.md),
        child: InkWell(
          borderRadius: BorderRadius.circular(AppRadius.md),
          onTap: () {
            onBeforeNavigate?.call();
            context.go(item.path);
          },
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 11),
            child: Row(
              children: [
                Icon(selected ? item.activeIcon : item.icon, color: selected ? c : p.textMuted, size: 22),
                const SizedBox(width: 12),
                Expanded(
                  child: Text(
                    item.label,
                    style: TextStyle(fontWeight: selected ? FontWeight.w700 : FontWeight.w500, color: selected ? c : p.text),
                  ),
                ),
                if (badge > 0)
                  Container(
                    padding: const EdgeInsets.symmetric(horizontal: 7, vertical: 2),
                    decoration: BoxDecoration(color: AppColors.error, borderRadius: BorderRadius.circular(10)),
                    child: Text(badge > 99 ? '99+' : '$badge', style: const TextStyle(color: Colors.white, fontSize: 11, fontWeight: FontWeight.w700)),
                  ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

class _AccountTile extends StatelessWidget {
  const _AccountTile({required this.session, required this.onLogout});
  final SessionState session;
  final VoidCallback onLogout;

  @override
  Widget build(BuildContext context) {
    if (!session.isAuthenticated) {
      return Padding(
        padding: const EdgeInsets.all(12),
        child: Row(
          children: [
            Expanded(
              child: OutlinedButton(onPressed: () => context.go(AppRoutes.register), child: const Text('Kayıt Ol')),
            ),
            const SizedBox(width: 8),
            Expanded(
              child: FilledButton(onPressed: () => context.go(AppRoutes.login), child: const Text('Giriş Yap')),
            ),
          ],
        ),
      );
    }
    final label = session.approval?.label ?? 'Onay Bekliyor';
    final color = session.isApproved
        ? AppColors.success
        : (session.approval?.isRejected ?? false)
            ? AppColors.error
            : AppColors.warning;
    return ListTile(
      leading: CircleAvatar(
        backgroundColor: color.withValues(alpha: 0.15),
        child: Icon(Icons.verified_user_rounded, color: color, size: 20),
      ),
      title: Text(session.isApproved ? 'Onaylı Çalışan' : label, style: const TextStyle(fontWeight: FontWeight.w600, fontSize: 14)),
      subtitle: Text('Hesap durumu', style: TextStyle(fontSize: 12, color: context.palette.textMuted)),
      trailing: IconButton(
        tooltip: 'Çıkış Yap',
        icon: const Icon(Icons.logout_rounded, color: AppColors.error),
        onPressed: onLogout,
      ),
    );
  }
}
