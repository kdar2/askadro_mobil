import 'package:flutter/material.dart';

import '../network/api_exception.dart';
import '../theme/app_colors.dart';
import '../theme/app_theme.dart';
import 'responsive.dart';

enum SnackType { success, error, info, warning }

/// Kısa bildirim. Hata için doğrudan istisna verebilirsiniz:
/// `showSnack(context, e, type: SnackType.error)`.
void showSnack(BuildContext context, Object message, {SnackType type = SnackType.info}) {
  final text = message is ApiException
      ? message.message
      : (message is String ? message : 'Bir hata oluştu. Lütfen tekrar deneyin.');
  final (color, icon) = switch (type) {
    SnackType.success => (AppColors.success, Icons.check_circle_rounded),
    SnackType.error => (AppColors.error, Icons.error_outline_rounded),
    SnackType.warning => (AppColors.warning, Icons.warning_amber_rounded),
    SnackType.info => (AppColors.secondary, Icons.info_outline_rounded),
  };
  final messenger = ScaffoldMessenger.of(context);
  messenger.hideCurrentSnackBar();
  messenger.showSnackBar(SnackBar(
    backgroundColor: color,
    duration: Duration(seconds: type == SnackType.error ? 5 : 3),
    width: context.isWide ? 480 : null,
    content: Row(
      children: [
        Icon(icon, color: Colors.white),
        const SizedBox(width: 10),
        Expanded(child: Text(text, style: const TextStyle(color: Colors.white))),
      ],
    ),
  ));
}

/// Onay penceresi. Yıkıcı eylemlerde [destructive] true.
Future<bool> showConfirmDialog(
  BuildContext context, {
  required String title,
  required String message,
  String confirmLabel = 'Onayla',
  String cancelLabel = 'Vazgeç',
  bool destructive = false,
  IconData? icon,
}) async {
  final color = destructive ? AppColors.error : Theme.of(context).colorScheme.primary;
  final r = await showDialog<bool>(
    context: context,
    builder: (ctx) => AlertDialog(
      icon: icon == null ? null : Icon(icon, color: color, size: 32),
      title: Text(title),
      content: Text(message),
      actions: [
        TextButton(onPressed: () => Navigator.pop(ctx, false), child: Text(cancelLabel, style: TextStyle(color: ctx.palette.textMuted))),
        FilledButton(
          style: FilledButton.styleFrom(backgroundColor: color, minimumSize: const Size(0, 40)),
          onPressed: () => Navigator.pop(ctx, true),
          child: Text(confirmLabel),
        ),
      ],
    ),
  );
  return r ?? false;
}

/// Duyarlı alt sayfa: telefonda bottom sheet, geniş ekranda ortada pencere.
/// İçerik kendi içinde kaydırılabilir olmalı veya kısa olmalı.
Future<T?> showAppSheet<T>(
  BuildContext context, {
  required Widget Function(BuildContext) builder,
  String? title,
  bool isDismissible = true,
}) {
  Widget body(BuildContext ctx) => Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          if (title != null)
            Padding(
              padding: const EdgeInsets.fromLTRB(20, 4, 12, 8),
              child: Row(
                children: [
                  Expanded(child: Text(title, style: const TextStyle(fontSize: 18, fontWeight: FontWeight.w700))),
                  IconButton(onPressed: () => Navigator.pop(ctx), icon: const Icon(Icons.close_rounded)),
                ],
              ),
            ),
          Flexible(child: builder(ctx)),
        ],
      );

  if (context.isWide) {
    return showDialog<T>(
      context: context,
      barrierDismissible: isDismissible,
      builder: (ctx) => Dialog(
        insetPadding: const EdgeInsets.all(24),
        child: ConstrainedBox(
          constraints: BoxConstraints(maxWidth: 560, maxHeight: MediaQuery.sizeOf(ctx).height * 0.85),
          child: Padding(padding: const EdgeInsets.only(top: 12), child: body(ctx)),
        ),
      ),
    );
  }
  return showModalBottomSheet<T>(
    context: context,
    isScrollControlled: true,
    isDismissible: isDismissible,
    useSafeArea: true,
    builder: (ctx) => Padding(
      padding: EdgeInsets.only(bottom: MediaQuery.viewInsetsOf(ctx).bottom),
      child: ConstrainedBox(
        constraints: BoxConstraints(maxHeight: MediaQuery.sizeOf(ctx).height * 0.9),
        child: body(ctx),
      ),
    ),
  );
}
