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
  NavItem(AppRoutes.profile, 'Profil', Icons.person_outline_rounded, Icons.person_rounded),
];

const _qrItem = NavItem(AppRoutes.qr, 'Giriş/Çıkış', Icons.qr_code_scanner_rounded, Icons.qr_code_scanner_rounded);

const _approvedSecondary = [
  NavItem(AppRoutes.notifications, 'Bildirimler', Icons.notifications_none_rounded, Icons.notifications_rounded, badge: true),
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
/// - Telefon: sayfadan ayrık, yuvarlak köşeli alt menü; onaylı çalışanda ortada yuvarlak
///   Giriş/Çıkış (QR) düğmesi. Diğer öğeler sağ üstteki menü düğmesinde (bildirimlerin sağı).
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
              items: [
                ...primary,
                if (session.isApproved) _qrItem,
                ...secondary.where((s) => !primary.any((p) => p.path == s.path)),
              ],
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

    final scaffoldKey = _shellScaffoldKey;
    // Alt sayfalarda (ör. /jobs/12, /profile/personal) alt menü gizlenir: sayfanın kendi alt çubuğu ve geri akışı öne çıkar.
    final isTopLevel = location.split('/').where((s) => s.isNotEmpty).length <= 1;
    return ShellScope(
      openMenu: () => scaffoldKey.currentState?.openEndDrawer(),
      unread: unread,
      showBell: session.isAuthenticated && !location.startsWith(AppRoutes.notifications),
      child: Scaffold(
        key: scaffoldKey,
        extendBody: true,
        body: child,
        endDrawer: _MenuDrawer(items: secondary, location: location, unread: unread, session: session),
        bottomNavigationBar: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            banner,
            if (isTopLevel)
              _FloatingNavBar(
                items: primary.where((p) => p.path != AppRoutes.qr).toList(),
                location: location,
                unread: unread,
                showQr: session.isApproved,
              ),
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

final _shellScaffoldKey = GlobalKey<ScaffoldState>();

/// Kabuk içindeki sayfaların başlığına bildirim + menü düğmelerini taşır (bkz. AppPage).
class ShellScope extends InheritedWidget {
  const ShellScope({super.key, required this.openMenu, required this.unread, required this.showBell, required super.child});
  final VoidCallback openMenu;
  final int unread;
  final bool showBell;

  static ShellScope? maybeOf(BuildContext context) => context.dependOnInheritedWidgetOfExactType<ShellScope>();

  @override
  bool updateShouldNotify(ShellScope old) => old.unread != unread || old.showBell != showBell;
}

/// Sayfanın üstünde yüzen, kenarlardan ayrık alt menü. Ortada yuvarlak Giriş/Çıkış düğmesi.
class _FloatingNavBar extends StatelessWidget {
  const _FloatingNavBar({required this.items, required this.location, required this.unread, required this.showQr});
  final List<NavItem> items;
  final String location;
  final int unread;
  final bool showQr;

  static const _barHeight = 64.0;
  static const _qrSize = 64.0;

  @override
  Widget build(BuildContext context) {
    final p = context.palette;
    final selected = AppShell._indexOf(items, location);
    final half = showQr ? (items.length / 2).ceil() : items.length;

    Widget tab(int i) => Expanded(child: _NavBarTab(item: items[i], selected: i == selected, badge: items[i].badge ? unread : 0));

    return SafeArea(
      top: false,
      minimum: const EdgeInsets.only(bottom: 12),
      child: Padding(
        padding: const EdgeInsets.fromLTRB(16, 8, 16, 0),
        child: SizedBox(
          height: _barHeight + (showQr ? 14 : 0),
          child: Stack(
            alignment: Alignment.bottomCenter,
            clipBehavior: Clip.none,
            children: [
              Container(
                height: _barHeight,
                decoration: BoxDecoration(
                  color: p.card,
                  borderRadius: BorderRadius.circular(AppRadius.xxl),
                  border: Border.all(color: p.border),
                  boxShadow: [
                    BoxShadow(color: AppColors.primaryDark.withValues(alpha: 0.10), blurRadius: 24, offset: const Offset(0, 8)),
                    BoxShadow(color: Colors.black.withValues(alpha: 0.04), blurRadius: 4, offset: const Offset(0, 1)),
                  ],
                ),
                child: Row(
                  children: [
                    for (var i = 0; i < half; i++) tab(i),
                    if (showQr) const SizedBox(width: _qrSize + 16),
                    for (var i = half; i < items.length; i++) tab(i),
                  ],
                ),
              ),
              if (showQr)
                Positioned(
                  top: 0,
                  child: _QrButton(size: _qrSize, onTap: () => context.push(AppRoutes.qr)),
                ),
            ],
          ),
        ),
      ),
    );
  }
}

class _NavBarTab extends StatelessWidget {
  const _NavBarTab({required this.item, required this.selected, required this.badge});
  final NavItem item;
  final bool selected;
  final int badge;

  @override
  Widget build(BuildContext context) {
    final c = selected ? Theme.of(context).colorScheme.primary : context.palette.textMuted;
    return Semantics(
      button: true,
      selected: selected,
      label: item.label,
      child: InkResponse(
        onTap: () => context.go(item.path),
        radius: 36,
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            AppShell._badged(Icon(selected ? item.activeIcon : item.icon, color: c, size: 24), badge),
            const SizedBox(height: 3),
            Text(
              item.label,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: TextStyle(fontSize: 11.5, fontWeight: selected ? FontWeight.w700 : FontWeight.w500, color: c),
            ),
          ],
        ),
      ),
    );
  }
}

class _QrButton extends StatefulWidget {
  const _QrButton({required this.size, required this.onTap});
  final double size;
  final VoidCallback onTap;

  @override
  State<_QrButton> createState() => _QrButtonState();
}

class _QrButtonState extends State<_QrButton> {
  bool _down = false;

  @override
  Widget build(BuildContext context) {
    return Semantics(
      button: true,
      label: 'Giriş/Çıkış',
      child: GestureDetector(
        onTapDown: (_) => setState(() => _down = true),
        onTapCancel: () => setState(() => _down = false),
        onTapUp: (_) => setState(() => _down = false),
        onTap: widget.onTap,
        child: AnimatedScale(
          scale: _down ? 0.94 : 1,
          duration: const Duration(milliseconds: 120),
          curve: Curves.easeOut,
          child: Container(
            width: widget.size,
            height: widget.size,
            decoration: BoxDecoration(
              shape: BoxShape.circle,
              gradient: AppColors.brandGradient,
              border: Border.all(color: context.palette.card, width: 4),
              boxShadow: [
                BoxShadow(color: AppColors.primary.withValues(alpha: 0.35), blurRadius: 18, offset: const Offset(0, 6)),
              ],
            ),
            child: const Icon(Icons.qr_code_scanner_rounded, color: Colors.white, size: 28),
          ),
        ),
      ),
    );
  }
}
