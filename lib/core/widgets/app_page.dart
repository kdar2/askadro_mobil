import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';

import '../layout/app_shell.dart';
import '../router/app_routes.dart';
import '../theme/app_colors.dart';
import '../theme/app_theme.dart';
import 'responsive.dart';

/// Standart sayfa iskeleti (eski uygulamadaki "gradyan bant + panel" kalıbı).
///
/// ```
/// AppPage(
///   title: 'Avans',
///   subtitle: 'Avans talebi oluşturun ve takip edin',
///   header: StatusCard(...),      // opsiyonel: bant üzerinde yüzen kart
///   onRefresh: () => ref.refresh(x.future),
///   children: [ ... ],             // gövde içeriği
/// )
/// ```
///
/// - Geri butonu: [showBack] (varsayılan: yığında önceki sayfa varsa).
/// - Geniş ekranda içerik [maxWidth] ile ortalanır.
/// - [slivers] verilirse [children] yerine onlar kullanılır (sonsuz listeler için).
class AppPage extends StatelessWidget {
  const AppPage({
    super.key,
    required this.title,
    this.subtitle,
    this.actions = const [],
    this.header,
    this.children = const [],
    this.slivers,
    this.onRefresh,
    this.showBack,
    this.maxWidth = Breakpoints.content,
    this.floatingActionButton,
    this.bottomBar,
    this.padding = const EdgeInsets.fromLTRB(16, 16, 16, 32),
    this.scrollController,
  });

  final String title;
  final String? subtitle;
  final List<Widget> actions;
  final Widget? header;
  final List<Widget> children;
  final List<Widget>? slivers;
  final Future<void> Function()? onRefresh;
  final bool? showBack;
  final double maxWidth;
  final Widget? floatingActionButton;
  final Widget? bottomBar;
  final EdgeInsets padding;
  final ScrollController? scrollController;

  @override
  Widget build(BuildContext context) {
    final canPop = showBack ?? GoRouter.of(context).canPop();
    final top = MediaQuery.paddingOf(context).top;
    // Kabuk içinde (telefon) üst düzey sayfalarda: bildirim + en sağda menü.
    final shell = context.isWide ? null : ShellScope.maybeOf(context);
    final headerActions = [
      ...actions,
      if (shell != null && !canPop) ...[
        if (shell.showBell)
          HeaderIconButton(
            icon: Icons.notifications_none_rounded,
            tooltip: 'Bildirimler',
            badge: shell.unread,
            onPressed: () => context.go(AppRoutes.notifications),
          ),
        HeaderIconButton(icon: Icons.menu_rounded, tooltip: 'Menü', onPressed: shell.openMenu),
      ],
    ];

    Widget scroll = CustomScrollView(
      controller: scrollController,
      physics: const AlwaysScrollableScrollPhysics(),
      slivers: [
        SliverToBoxAdapter(
          child: _Header(
            title: title,
            subtitle: subtitle,
            actions: headerActions,
            header: header,
            canPop: canPop,
            topInset: top,
            maxWidth: maxWidth,
          ),
        ),
        if (slivers != null)
          ...slivers!.map((s) => SliverPadding(
                padding: EdgeInsets.symmetric(horizontal: _sidePad(context)),
                sliver: s,
              ))
        else
          SliverToBoxAdapter(
            child: MaxWidth(
              maxWidth: maxWidth,
              child: Padding(
                padding: padding,
                child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: children),
              ),
            ),
          ),
        // Yüzen alt menünün altında içerik kalmasın.
        SliverToBoxAdapter(child: SizedBox(height: 24 + MediaQuery.paddingOf(context).bottom)),
      ],
    );

    if (onRefresh != null) {
      scroll = RefreshIndicator(onRefresh: onRefresh!, edgeOffset: top, child: scroll);
    }

    return Scaffold(
      body: scroll,
      floatingActionButton: floatingActionButton,
      bottomNavigationBar: bottomBar,
    );
  }

  double _sidePad(BuildContext context) {
    final w = MediaQuery.sizeOf(context).width;
    final extra = (w - maxWidth) / 2;
    return (extra > 16 ? extra : 0) + 16;
  }
}

class _Header extends StatelessWidget {
  const _Header({
    required this.title,
    required this.subtitle,
    required this.actions,
    required this.header,
    required this.canPop,
    required this.topInset,
    required this.maxWidth,
  });

  final String title;
  final String? subtitle;
  final List<Widget> actions;
  final Widget? header;
  final bool canPop;
  final double topInset;
  final double maxWidth;

  @override
  Widget build(BuildContext context) {
    final hasHeader = header != null;
    return Stack(
      children: [
        Positioned.fill(
          bottom: hasHeader ? 48 : 0,
          child: Container(
            decoration: const BoxDecoration(gradient: AppColors.brandGradient),
            child: const _Decor(),
          ),
        ),
        Padding(
          padding: EdgeInsets.fromLTRB(0, topInset + 8, 0, hasHeader ? 0 : 20),
          child: MaxWidth(
            maxWidth: maxWidth,
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Padding(
                  padding: const EdgeInsets.symmetric(horizontal: 8),
                  child: Row(
                    children: [
                      if (canPop)
                        IconButton(
                          tooltip: 'Geri',
                          // maybePop: sayfadaki PopScope (kaydedilmemiş değişiklik uyarısı) devreye girer.
                          onPressed: () => Navigator.of(context).maybePop(),
                          icon: const Icon(Icons.arrow_back_rounded, color: Colors.white),
                        )
                      else
                        const SizedBox(width: 8),
                      Expanded(
                        child: Padding(
                          padding: const EdgeInsets.symmetric(horizontal: 4, vertical: 8),
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(
                                title,
                                style: const TextStyle(color: Colors.white, fontSize: 22, fontWeight: FontWeight.w700),
                              ),
                              if (subtitle != null) ...[
                                const SizedBox(height: 2),
                                Text(
                                  subtitle!,
                                  style: TextStyle(color: Colors.white.withValues(alpha: 0.85), fontSize: 13),
                                ),
                              ],
                            ],
                          ),
                        ),
                      ),
                      ...actions,
                    ],
                  ),
                ),
                if (hasHeader)
                  Padding(
                    padding: const EdgeInsets.fromLTRB(16, 12, 16, 0),
                    child: DecoratedBox(
                      decoration: BoxDecoration(
                        color: context.palette.card,
                        borderRadius: BorderRadius.circular(AppRadius.xl),
                        boxShadow: [
                          BoxShadow(color: AppColors.primaryDark.withValues(alpha: 0.18), blurRadius: 24, offset: const Offset(0, 8)),
                        ],
                      ),
                      child: Padding(padding: const EdgeInsets.all(20), child: header),
                    ),
                  ),
              ],
            ),
          ),
        ),
      ],
    );
  }
}

class _Decor extends StatelessWidget {
  const _Decor();

  @override
  Widget build(BuildContext context) {
    return ClipRect(
      child: Stack(
        children: [
          Positioned(
            top: -60,
            right: -40,
            child: _circle(200, 0.08),
          ),
          Positioned(
            bottom: -80,
            left: -60,
            child: _circle(180, 0.06),
          ),
        ],
      ),
    );
  }

  Widget _circle(double size, double alpha) => Container(
        width: size,
        height: size,
        decoration: BoxDecoration(shape: BoxShape.circle, color: Colors.white.withValues(alpha: alpha)),
      );
}

/// Başlık bandında kullanılacak beyaz ikon butonu.
class HeaderIconButton extends StatelessWidget {
  const HeaderIconButton({super.key, required this.icon, required this.onPressed, this.tooltip, this.badge});
  final IconData icon;
  final VoidCallback onPressed;
  final String? tooltip;
  final int? badge;

  @override
  Widget build(BuildContext context) {
    final b = badge ?? 0;
    return IconButton(
      tooltip: tooltip,
      onPressed: onPressed,
      icon: Badge(
        isLabelVisible: b > 0,
        label: Text(b > 99 ? '99+' : '$b'),
        backgroundColor: AppColors.error,
        child: Icon(icon, color: Colors.white),
      ),
    );
  }
}
