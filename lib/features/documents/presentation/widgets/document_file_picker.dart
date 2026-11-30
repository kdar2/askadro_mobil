import 'package:file_picker/file_picker.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:image_picker/image_picker.dart';

import '../../../../core/network/api_client.dart';
import '../../../../core/theme/app_colors.dart';
import '../../../../core/widgets/widgets.dart';
import '../../data/documents_repository.dart';

enum _Source { camera, gallery, file }

/// Evrak için dosya seçer: mobilde kamera / galeri / dosya, web'de doğrudan
/// dosya seçici. Uzantı (pdf, jpg, jpeg, png) ve 5 MB sınırı burada denetlenir;
/// hata olursa kullanıcıya snack gösterip null döner.
Future<UploadFile?> pickDocumentFile(BuildContext context, {required String title}) async {
  final source = kIsWeb
      ? _Source.file
      : await showAppSheet<_Source>(
          context,
          title: title,
          builder: (ctx) => SafeArea(
            top: false,
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                ListTile(
                  leading: const IconBox(icon: Icons.camera_alt_rounded, size: 20),
                  title: const Text('Kamera ile Çek'),
                  onTap: () => Navigator.pop(ctx, _Source.camera),
                ),
                ListTile(
                  leading: const IconBox(icon: Icons.photo_library_rounded, size: 20, color: AppColors.secondary),
                  title: const Text('Galeriden Seç'),
                  onTap: () => Navigator.pop(ctx, _Source.gallery),
                ),
                ListTile(
                  leading: const IconBox(icon: Icons.picture_as_pdf_rounded, size: 20, color: AppColors.error),
                  title: const Text('PDF / Dosya Seç'),
                  subtitle: const Text('PDF, JPG veya PNG'),
                  onTap: () => Navigator.pop(ctx, _Source.file),
                ),
                const SizedBox(height: 12),
              ],
            ),
          ),
        );
  if (source == null || !context.mounted) return null;

  String name;
  Uint8List bytes;
  try {
    if (source == _Source.file) {
      final f = await FilePicker.pickFile(
        type: FileType.custom,
        allowedExtensions: DocumentsRepository.allowedExtensions,
      );
      if (f == null) return null;
      name = f.name;
      final len = f.lengthSync() ?? await f.length();
      if (len != null && len > DocumentsRepository.maxBytes) {
        if (context.mounted) _tooBig(context);
        return null;
      }
      bytes = await f.readAsBytes();
    } else {
      final x = await ImagePicker().pickImage(
        source: source == _Source.camera ? ImageSource.camera : ImageSource.gallery,
        maxWidth: 2048,
        maxHeight: 2048,
        imageQuality: 70,
      );
      if (x == null) return null;
      name = x.name.isEmpty ? 'belge.jpg' : x.name;
      bytes = await x.readAsBytes();
    }
  } catch (_) {
    if (context.mounted) {
      showSnack(context, 'Dosya seçilemedi. Uygulamanın kamera/dosya iznini kontrol edin.', type: SnackType.error);
    }
    return null;
  }
  if (!context.mounted) return null;

  final ext = name.contains('.') ? name.split('.').last.toLowerCase() : '';
  if (!DocumentsRepository.allowedExtensions.contains(ext)) {
    showSnack(context, 'Yalnızca PDF, JPG ve PNG dosyaları yüklenebilir.', type: SnackType.warning);
    return null;
  }
  if (bytes.length > DocumentsRepository.maxBytes) {
    _tooBig(context);
    return null;
  }
  return UploadFile(bytes: bytes, filename: name);
}

void _tooBig(BuildContext context) =>
    showSnack(context, 'Dosya boyutu 5 MB\'tan küçük olmalı.', type: SnackType.warning);
