import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../network/api_exception.dart';
import '../theme/app_colors.dart';
import '../theme/app_theme.dart';
import 'buttons.dart';

class LoadingView extends StatelessWidget {
  const LoadingView({super.key, this.message, this.padding = const EdgeInsets.all(48)});
  final String? message;
  final EdgeInsets padding;

  @override
  Widget build(BuildContext context) => Padding(
        padding: padding,
        child: Center(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              const CircularProgressIndicator(),
              if (message != null) ...[
                const SizedBox(height: 12),
                Text(message!, style: TextStyle(color: context.palette.textMuted)),
              ],
            ],
          ),
        ),
      );
}

class EmptyState extends StatelessWidget {
  const EmptyState({super.key, required this.icon, required this.title, this.message, this.action});
  final IconData icon;
  final String title;
  final String? message;
  final Widget? action;

  @override
  Widget build(BuildContext context) {
    final c = Theme.of(context).colorScheme.primary;
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 40, horizontal: 24),
      child: Center(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Container(
              padding: const EdgeInsets.all(20),
              decoration: BoxDecoration(color: c.withValues(alpha: 0.08), shape: BoxShape.circle),
              child: Icon(icon, size: 44, color: c),
            ),
            const SizedBox(height: 16),
            Text(title, textAlign: TextAlign.center, style: const TextStyle(fontSize: 17, fontWeight: FontWeight.w700)),
            if (message != null) ...[
              const SizedBox(height: 6),
              Text(message!, textAlign: TextAlign.center, style: TextStyle(color: context.palette.textMuted, height: 1.4)),
            ],
            if (action != null) ...[const SizedBox(height: 16), action!],
          ],
        ),
      ),
    );
  }
}

class ErrorState extends StatelessWidget {
  const ErrorState({super.key, required this.error, this.onRetry});

  /// [ApiException] ise mesajı, değilse genel metin gösterilir.
  final Object error;
  final VoidCallback? onRetry;

  static String messageOf(Object error) =>
      error is ApiException ? error.message : 'Bir hata oluştu. Lütfen tekrar deneyin.';

  @override
  Widget build(BuildContext context) {
    final isNetwork = error is ApiException && (error as ApiException).isNetwork;
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 40, horizontal: 24),
      child: Center(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Container(
              padding: const EdgeInsets.all(20),
              decoration: BoxDecoration(color: AppColors.error.withValues(alpha: 0.08), shape: BoxShape.circle),
              child: Icon(isNetwork ? Icons.cloud_off_rounded : Icons.error_outline_rounded, size: 44, color: AppColors.error),
            ),
            const SizedBox(height: 16),
            Text(isNetwork ? 'Bağlantı hatası' : 'Bir sorun oluştu',
                style: const TextStyle(fontSize: 17, fontWeight: FontWeight.w700)),
            const SizedBox(height: 6),
            Text(messageOf(error), textAlign: TextAlign.center, style: TextStyle(color: context.palette.textMuted)),
            if (onRetry != null) ...[
              const SizedBox(height: 16),
              PrimaryButton(label: 'Tekrar Dene', icon: Icons.refresh_rounded, onPressed: onRetry, expanded: false),
            ],
          ],
        ),
      ),
    );
  }
}

/// Riverpod [AsyncValue] için yükleniyor/hata/veri görünümü.
///
/// Yenileme sırasında (veri varken) tam ekran spinner'a dönmez; mevcut
/// veriyi göstermeye devam eder.
class AsyncValueView<T> extends StatelessWidget {
  const AsyncValueView({super.key, required this.value, required this.data, this.onRetry, this.loading});
  final AsyncValue<T> value;
  final Widget Function(T data) data;
  final VoidCallback? onRetry;
  final Widget? loading;

  @override
  Widget build(BuildContext context) {
    if (value.hasValue) return data(value.requireValue);
    if (value.hasError) return ErrorState(error: value.error!, onRetry: onRetry);
    return loading ?? const LoadingView();
  }
}
