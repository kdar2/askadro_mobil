import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:url_launcher/url_launcher.dart';

import '../../../core/theme/app_colors.dart';
import '../../../core/theme/app_theme.dart';
import '../../../core/widgets/widgets.dart';

/// Belge görüntüleyici: görseller uygulama içinde yakınlaştırılabilir;
/// PDF ve diğer dosyalar dış uygulamada / yeni sekmede açılır.
///
/// Not: URL'e yetki başlığı eklenmez (eski uygulama da düz GET yapıyordu);
/// belge adreslerinin herkese açık ya da imzalı olması gerekir.
class DocumentViewerScreen extends StatelessWidget {
  const DocumentViewerScreen({super.key, required this.url, this.title});

  final String url;
  final String? title;

  static const _imageExt = ['jpg', 'jpeg', 'png', 'webp', 'gif'];

  String get _ext {
    final path = (Uri.tryParse(url.trim())?.path ?? url).toLowerCase();
    final i = path.lastIndexOf('.');
    return i < 0 ? '' : path.substring(i + 1);
  }

  bool get _isImage => _imageExt.contains(_ext);
  bool get _isPdf => _ext == 'pdf';

  Future<void> _open(BuildContext context) async {
    final uri = Uri.tryParse(url.trim());
    var ok = false;
    if (uri != null && uri.hasScheme) {
      try {
        ok = await launchUrl(uri, mode: LaunchMode.externalApplication, webOnlyWindowName: '_blank');
      } catch (_) {
        ok = false;
      }
    }
    if (!ok && context.mounted) {
      showSnack(context, 'Belge açılamadı. Lütfen daha sonra tekrar deneyin.', type: SnackType.error);
    }
  }

  @override
  Widget build(BuildContext context) {
    final name = (title ?? '').trim().isEmpty ? 'Belge' : title!.trim();
    final valid = url.trim().isNotEmpty && (Uri.tryParse(url.trim())?.hasScheme ?? false);

    if (!valid) {
      return AppPage(
        title: name,
        children: const [
          EmptyState(
            icon: Icons.link_off_rounded,
            title: 'Belge bulunamadı',
            message: 'Bu belgenin adresi bulunamadı. Belgelerim sayfasından tekrar deneyin.',
          ),
        ],
      );
    }

    final openButton = PrimaryButton(
      label: kIsWeb ? 'Yeni Sekmede Aç / İndir' : 'Aç / İndir',
      icon: Icons.open_in_new_rounded,
      onPressed: () => _open(context),
    );

    if (_isImage) {
      final h = MediaQuery.sizeOf(context).height;
      return AppPage(
        title: name,
        subtitle: 'Yakınlaştırmak için iki parmakla büyütün',
        maxWidth: Breakpoints.list,
        actions: [HeaderIconButton(icon: Icons.open_in_new_rounded, tooltip: 'Aç / İndir', onPressed: () => _open(context))],
        children: [
          ClipRRect(
            borderRadius: BorderRadius.circular(AppRadius.lg),
            child: Container(
              height: (h * 0.68).clamp(280.0, 900.0),
              color: context.isDark ? Colors.black : context.palette.border,
              child: InteractiveViewer(
                minScale: 0.5,
                maxScale: 5,
                child: Center(
                  child: Image.network(
                    url.trim(),
                    fit: BoxFit.contain,
                    loadingBuilder: (_, child, progress) {
                      if (progress == null) return child;
                      final total = progress.expectedTotalBytes;
                      return Center(
                        child: CircularProgressIndicator(
                          value: total == null ? null : progress.cumulativeBytesLoaded / total,
                        ),
                      );
                    },
                    errorBuilder: (_, _, _) => Padding(
                      padding: const EdgeInsets.all(24),
                      child: Column(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          const Icon(Icons.broken_image_rounded, size: 48, color: AppColors.neutral),
                          const SizedBox(height: 10),
                          Text(
                            'Görsel yüklenemedi. "Aç / İndir" ile tarayıcıda açmayı deneyin.',
                            textAlign: TextAlign.center,
                            style: TextStyle(color: context.palette.textMuted),
                          ),
                        ],
                      ),
                    ),
                  ),
                ),
              ),
            ),
          ),
          const SizedBox(height: 16),
          openButton,
        ],
      );
    }

    return AppPage(
      title: name,
      children: [
        AppCard(
          padding: const EdgeInsets.all(24),
          child: Column(
            children: [
              IconBox(
                icon: _isPdf ? Icons.picture_as_pdf_rounded : Icons.insert_drive_file_rounded,
                color: _isPdf ? AppColors.error : AppColors.info,
                size: 40,
                padding: 16,
                radius: AppRadius.lg,
              ),
              const SizedBox(height: 16),
              Text(name, textAlign: TextAlign.center, style: const TextStyle(fontSize: 17, fontWeight: FontWeight.w700)),
              const SizedBox(height: 6),
              Text(
                _isPdf
                    ? 'PDF belgesi cihazınızın PDF görüntüleyicisinde açılır.'
                    : 'Bu dosya biçimi uygulama içinde görüntülenemiyor. Dosyayı açabilir veya indirebilirsiniz.',
                textAlign: TextAlign.center,
                style: TextStyle(color: context.palette.textMuted, height: 1.4),
              ),
              if (_ext.isNotEmpty) ...[
                const SizedBox(height: 10),
                StatusBadge(label: _ext.toUpperCase(), color: AppColors.neutral, dense: true),
              ],
              const SizedBox(height: 20),
              openButton,
            ],
          ),
        ),
      ],
    );
  }
}
