import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../core/network/api_client.dart';
import '../../../core/router/app_routes.dart';
import '../../../core/session/edit_permissions.dart';
import '../../../core/theme/app_colors.dart';
import '../../../core/theme/app_theme.dart';
import '../../../core/utils/formatters.dart';
import '../../../core/widgets/widgets.dart';
import '../../profile/providers/profile_providers.dart';
import '../data/document_models.dart';
import '../providers/documents_providers.dart';
import 'widgets/document_file_picker.dart';

/// Belgelerim: zorunlu evraklar (yükle / değiştir / görüntüle / sil) ve ek
/// dosyalar (ekle / görüntüle / sil).
///
/// İzinler: yanıttaki belge başına `can_*` alanları ile
/// `editPermissionsProvider.document(tip)` birlikte değerlendirilir; ikisi de
/// varsa ikisinin de izin vermesi gerekir.
class DocumentsScreen extends ConsumerStatefulWidget {
  const DocumentsScreen({super.key});

  @override
  ConsumerState<DocumentsScreen> createState() => _DocumentsScreenState();
}

/// Ekranda kullanılan etkin izin.
class _Perm {
  const _Perm({required this.view, required this.upload, required this.delete});
  final bool view;
  final bool upload;
  final bool delete;
}

const _additionalKey = 'additional';

class _DocumentsScreenState extends ConsumerState<DocumentsScreen> {
  /// Yükleme sürenler: anahtar (tip ya da `additional`) → ilerleme (0–1, null = belirsiz).
  final Map<String, double?> _uploading = {};

  /// Silme sürenler: tip ya da `add-<id>`.
  final Set<String> _deleting = {};

  static bool _combine(bool? fromResponse, bool fromPerms, bool hasPerms) {
    if (fromResponse != null && hasPerms) return fromResponse && fromPerms;
    if (fromResponse != null) return fromResponse;
    return hasPerms && fromPerms;
  }

  _Perm _perm(EditPermissions p, String type, {bool? view, bool? upload, bool? delete}) {
    final base = type.endsWith('_file') ? type.substring(0, type.length - 5) : type;
    final has = p.documents.containsKey(base);
    final d = p.document(type);
    return _Perm(
      view: _combine(view, d.canView, has),
      upload: _combine(upload, d.canUpload, has),
      delete: _combine(delete, d.canDelete, has),
    );
  }

  Future<void> _refresh() => ref.refresh(documentsProvider.future).then((_) {}, onError: (_) {});

  void _view(String? url, String title) {
    if (url == null || url.trim().isEmpty) {
      showSnack(context, 'Belge adresi bulunamadı.', type: SnackType.error);
      return;
    }
    context.push(Uri(path: AppRoutes.documentViewer, queryParameters: {'url': url, 'title': title}).toString());
  }

  Future<void> _upload(String key, String title, Future<void> Function(UploadFile file, void Function(int, int) onProgress) send) async {
    if (_uploading.containsKey(key)) return;
    final file = await pickDocumentFile(context, title: title);
    if (file == null || !mounted) return;
    final container = ProviderScope.containerOf(context, listen: false);
    setState(() => _uploading[key] = null);
    try {
      await send(file, (sent, total) {
        if (mounted && total > 0) setState(() => _uploading[key] = sent / total);
      });
      container.invalidate(documentsProvider);
      container.invalidate(profileCompletionProvider);
      if (mounted) showSnack(context, 'Belge başarıyla yüklendi.', type: SnackType.success);
    } catch (e) {
      if (mounted) showSnack(context, e, type: SnackType.error);
    } finally {
      if (mounted) setState(() => _uploading.remove(key));
    }
  }

  void _uploadSlot(DocumentSlot s) {
    final repo = ref.read(documentsRepositoryProvider);
    _upload(s.type, s.uploaded ? '${s.name} — Değiştir' : '${s.name} — Yükle',
        (f, onProgress) => repo.upload(s.type, f, onProgress: onProgress));
  }

  void _uploadAdditional() {
    final repo = ref.read(documentsRepositoryProvider);
    _upload(_additionalKey, 'Ek Dosya Ekle', (f, onProgress) => repo.uploadAdditional(f, onProgress: onProgress));
  }

  Future<void> _delete(String key, String name, Future<void> Function() run) async {
    final ok = await showConfirmDialog(
      context,
      title: 'Dosyayı Sil',
      message: '"$name" dosyasını silmek istediğinize emin misiniz? Bu işlem geri alınamaz.',
      confirmLabel: 'Sil',
      destructive: true,
      icon: Icons.delete_outline_rounded,
    );
    if (!ok || !mounted) return;
    final container = ProviderScope.containerOf(context, listen: false);
    setState(() => _deleting.add(key));
    try {
      await run();
      container.invalidate(documentsProvider);
      container.invalidate(profileCompletionProvider);
      if (mounted) showSnack(context, 'Dosya silindi.', type: SnackType.success);
    } catch (e) {
      if (mounted) showSnack(context, e, type: SnackType.error);
    } finally {
      if (mounted) setState(() => _deleting.remove(key));
    }
  }

  @override
  Widget build(BuildContext context) {
    final docs = ref.watch(documentsProvider);
    final perms = ref.watch(editPermissionsProvider);
    final p = perms.value ?? EditPermissions.readOnly;
    final data = docs.value;

    final visible = <(DocumentSlot, _Perm)>[
      for (final s in data?.slots ?? const <DocumentSlot>[])
        (s, _perm(p, s.type, view: s.canView, upload: s.canUpload ?? s.canUpdate, delete: s.canDelete)),
    ].where((e) => e.$2.view || e.$2.upload).toList();
    final total = visible.length;
    final done = visible.where((e) => e.$1.uploaded).length;

    return AppPage(
      title: 'Belgelerim',
      subtitle: 'Evraklarınızı yükleyin ve takip edin',
      maxWidth: Breakpoints.list,
      onRefresh: _refresh,
      actions: [
        if (context.isWide) HeaderIconButton(icon: Icons.refresh_rounded, tooltip: 'Yenile', onPressed: _refresh),
      ],
      header: data == null || total == 0 ? null : _SummaryHeader(done: done, total: total),
      children: [
        AsyncValueView<DocumentsData>(
          value: docs,
          onRetry: () => ref.invalidate(documentsProvider),
          data: (d) => _content(d, p, visible),
        ),
      ],
    );
  }

  Widget _content(DocumentsData d, EditPermissions p, List<(DocumentSlot, _Perm)> visible) {
    final addPerm = _perm(
      p,
      _additionalKey,
      view: d.additionalSlot?.canView,
      upload: d.additionalSlot?.canUpload,
      delete: d.additionalSlot?.canDelete,
    );
    final files = [
      for (final f in d.additional)
        (f, _perm(p, _additionalKey, view: f.canView ?? addPerm.view, delete: f.canDelete ?? addPerm.delete)),
    ].where((e) => e.$2.view || e.$2.delete).toList();
    final showAdditional = addPerm.upload || files.isNotEmpty;

    if (visible.isEmpty && !showAdditional) {
      return const EmptyState(
        icon: Icons.folder_off_rounded,
        title: 'Belge bulunamadı',
        message: 'Görüntüleyebileceğiniz ya da yükleyebileceğiniz bir belge yok.',
      );
    }

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        if (visible.isNotEmpty) ...[
          SectionHeader(
            title: 'Zorunlu Belgeler',
            subtitle: '${visible.where((e) => e.$1.uploaded).length} / ${visible.length} tamamlandı',
            icon: Icons.folder_special_rounded,
          ),
          const Padding(
            padding: EdgeInsets.only(bottom: 12),
            child: InfoBanner(message: 'PDF, JPG veya PNG biçiminde, en fazla 5 MB boyutunda dosya yükleyebilirsiniz.'),
          ),
          _Grid(children: [
            for (final (s, perm) in visible)
              _SlotCard(
                slot: s,
                perm: perm,
                progress: _uploading[s.type],
                uploading: _uploading.containsKey(s.type),
                deleting: _deleting.contains(s.type),
                onView: () => _view(s.url, s.name),
                onUpload: () => _uploadSlot(s),
                onDelete: () => _delete(s.type, s.name, () => ref.read(documentsRepositoryProvider).delete(s.type)),
              ),
          ]),
          const SizedBox(height: 20),
        ],
        if (showAdditional) ...[
          SectionHeader(
            title: 'Ek Dosyalar',
            subtitle: files.isEmpty ? 'Sertifika, diploma vb.' : '${files.length} dosya',
            icon: Icons.attach_file_rounded,
            trailing: addPerm.upload
                ? FilledButton.tonalIcon(
                    onPressed: _uploading.containsKey(_additionalKey) ? null : _uploadAdditional,
                    icon: const Icon(Icons.add_rounded, size: 18),
                    label: const Text('Ekle'),
                  )
                : null,
          ),
          if (_uploading.containsKey(_additionalKey))
            Padding(
              padding: const EdgeInsets.only(bottom: 12),
              child: _UploadProgress(progress: _uploading[_additionalKey]),
            ),
          if (files.isEmpty)
            AppCard(
              child: Row(
                children: [
                  Icon(Icons.inbox_outlined, color: context.palette.textMuted),
                  const SizedBox(width: 12),
                  Expanded(
                    child: Text('Henüz ek dosya yüklemediniz.', style: TextStyle(color: context.palette.textMuted)),
                  ),
                ],
              ),
            )
          else
            AppCard(
              padding: EdgeInsets.zero,
              child: Column(
                children: [
                  for (var i = 0; i < files.length; i++) ...[
                    if (i > 0) Divider(height: 1, indent: 16, endIndent: 16, color: context.palette.border),
                    _AdditionalTile(
                      file: files[i].$1,
                      perm: files[i].$2,
                      deleting: _deleting.contains('add-${files[i].$1.id}'),
                      onView: () => _view(files[i].$1.url, files[i].$1.name),
                      onDelete: () => _delete(
                        'add-${files[i].$1.id}',
                        files[i].$1.name,
                        () => ref.read(documentsRepositoryProvider).deleteAdditional(files[i].$1.id),
                      ),
                    ),
                  ],
                ],
              ),
            ),
        ],
      ],
    );
  }
}

// ---------------------------------------------------------------- bileşenler

class _SummaryHeader extends StatelessWidget {
  const _SummaryHeader({required this.done, required this.total});
  final int done;
  final int total;

  @override
  Widget build(BuildContext context) {
    final complete = done >= total;
    final color = complete ? AppColors.success : AppColors.primary;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Row(
          children: [
            IconBox(icon: complete ? Icons.verified_rounded : Icons.folder_rounded, color: color, size: 26, padding: 10),
            const SizedBox(width: 14),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(complete ? 'Tebrikler!' : 'Belge Durumu',
                      style: const TextStyle(fontSize: 17, fontWeight: FontWeight.w700)),
                  const SizedBox(height: 2),
                  Text(
                    complete ? 'Tüm belgeleriniz yüklendi.' : '${total - done} belgeniz eksik. Lütfen tamamlayın.',
                    style: TextStyle(fontSize: 13, color: context.palette.textMuted),
                  ),
                ],
              ),
            ),
            StatusBadge(label: '$done/$total', color: color),
          ],
        ),
        const SizedBox(height: 14),
        ClipRRect(
          borderRadius: BorderRadius.circular(AppRadius.sm),
          child: LinearProgressIndicator(
            value: total == 0 ? 0 : done / total,
            minHeight: 8,
            color: color,
            backgroundColor: color.withValues(alpha: 0.15),
          ),
        ),
      ],
    );
  }
}

class _SlotCard extends StatelessWidget {
  const _SlotCard({
    required this.slot,
    required this.perm,
    required this.progress,
    required this.uploading,
    required this.deleting,
    required this.onView,
    required this.onUpload,
    required this.onDelete,
  });

  final DocumentSlot slot;
  final _Perm perm;
  final double? progress;
  final bool uploading;
  final bool deleting;
  final VoidCallback onView;
  final VoidCallback onUpload;
  final VoidCallback onDelete;

  @override
  Widget build(BuildContext context) {
    final s = slot;
    final busy = uploading || deleting;
    final canViewFile = s.uploaded && perm.view && (s.url ?? '').isNotEmpty;
    final statusColor = s.uploaded ? (s.expired ? AppColors.warning : AppColors.success) : AppColors.neutral;

    return AppCard(
      padding: const EdgeInsets.all(14),
      borderColor: s.expired ? AppColors.warning.withValues(alpha: 0.5) : null,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              IconBox(
                icon: s.uploaded ? Icons.check_circle_rounded : Icons.description_outlined,
                color: statusColor,
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(s.name, style: const TextStyle(fontSize: 15, fontWeight: FontWeight.w600)),
                    const SizedBox(height: 6),
                    Wrap(
                      spacing: 6,
                      runSpacing: 6,
                      crossAxisAlignment: WrapCrossAlignment.center,
                      children: [
                        s.uploaded
                            ? const StatusBadge(label: 'Yüklendi', color: AppColors.success, icon: Icons.verified_rounded, dense: true)
                            : const StatusBadge(label: 'Eksik', color: AppColors.warning, icon: Icons.pending_outlined, dense: true),
                        if (s.expired)
                          const StatusBadge(label: 'Süresi doldu', color: AppColors.error, icon: Icons.event_busy_rounded, dense: true),
                        if (s.date != null)
                          Text('Tarih: ${Fmt.date(s.date)}', style: TextStyle(fontSize: 12, color: context.palette.textMuted)),
                      ],
                    ),
                  ],
                ),
              ),
            ],
          ),
          if (s.expired) ...[
            const SizedBox(height: 10),
            const InfoBanner(
              color: AppColors.warning,
              icon: Icons.warning_amber_rounded,
              message: 'Bu belgenin süresi dolmuş. Lütfen güncel belgeyi yükleyin.',
            ),
          ],
          if (uploading) ...[
            const SizedBox(height: 12),
            _UploadProgress(progress: progress),
          ],
          const SizedBox(height: 10),
          Wrap(
            spacing: 8,
            runSpacing: 8,
            children: [
              if (canViewFile)
                _ActionChip(icon: Icons.visibility_rounded, label: 'Görüntüle', onTap: busy ? null : onView),
              if (!s.uploaded && perm.upload)
                _ActionChip(icon: Icons.cloud_upload_rounded, label: 'Yükle', onTap: busy ? null : onUpload, filled: true),
              if (s.uploaded && perm.upload)
                _ActionChip(icon: Icons.swap_horiz_rounded, label: 'Değiştir', onTap: busy ? null : onUpload),
              if (s.uploaded && perm.delete)
                deleting
                    ? const Padding(
                        padding: EdgeInsets.all(8),
                        child: SizedBox(width: 18, height: 18, child: CircularProgressIndicator(strokeWidth: 2)),
                      )
                    : _ActionChip(
                        icon: Icons.delete_outline_rounded,
                        label: 'Sil',
                        color: AppColors.error,
                        onTap: busy ? null : onDelete,
                      ),
              if (!s.uploaded && !perm.upload)
                Text('Yükleme izniniz yok', style: TextStyle(fontSize: 12, color: context.palette.textMuted)),
            ],
          ),
        ],
      ),
    );
  }
}

class _ActionChip extends StatelessWidget {
  const _ActionChip({required this.icon, required this.label, required this.onTap, this.color, this.filled = false});
  final IconData icon;
  final String label;
  final VoidCallback? onTap;
  final Color? color;
  final bool filled;

  @override
  Widget build(BuildContext context) {
    final c = color ?? Theme.of(context).colorScheme.primary;
    final style = (filled ? FilledButton.styleFrom(backgroundColor: c) : OutlinedButton.styleFrom(foregroundColor: c))
        .copyWith(
      minimumSize: const WidgetStatePropertyAll(Size(0, 38)),
      padding: const WidgetStatePropertyAll(EdgeInsets.symmetric(horizontal: 12)),
      textStyle: const WidgetStatePropertyAll(TextStyle(fontSize: 13, fontWeight: FontWeight.w600)),
    );
    final child = Row(mainAxisSize: MainAxisSize.min, children: [Icon(icon, size: 18), const SizedBox(width: 6), Text(label)]);
    return filled
        ? FilledButton(onPressed: onTap, style: style, child: child)
        : OutlinedButton(
            onPressed: onTap,
            style: style.copyWith(side: WidgetStatePropertyAll(BorderSide(color: c.withValues(alpha: 0.4)))),
            child: child,
          );
  }
}

class _UploadProgress extends StatelessWidget {
  const _UploadProgress({required this.progress});
  final double? progress;

  @override
  Widget build(BuildContext context) {
    final pct = progress == null ? null : (progress! * 100).clamp(0, 100).round();
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        ClipRRect(
          borderRadius: BorderRadius.circular(AppRadius.sm),
          child: LinearProgressIndicator(value: progress, minHeight: 6),
        ),
        const SizedBox(height: 4),
        Text(
          pct == null ? 'Yükleniyor…' : 'Yükleniyor… %$pct',
          style: TextStyle(fontSize: 12, color: context.palette.textMuted),
        ),
      ],
    );
  }
}

class _AdditionalTile extends StatelessWidget {
  const _AdditionalTile({
    required this.file,
    required this.perm,
    required this.deleting,
    required this.onView,
    required this.onDelete,
  });

  final AdditionalFile file;
  final _Perm perm;
  final bool deleting;
  final VoidCallback onView;
  final VoidCallback onDelete;

  @override
  Widget build(BuildContext context) {
    final canView = perm.view && (file.url ?? '').isNotEmpty;
    final date = file.createdAt != null ? Fmt.dateTime(file.createdAt) : file.createdAtRaw;
    return ListTile(
      onTap: canView ? onView : null,
      leading: const IconBox(icon: Icons.insert_drive_file_rounded, color: AppColors.info, size: 20),
      title: Text(file.name, maxLines: 1, overflow: TextOverflow.ellipsis, style: const TextStyle(fontWeight: FontWeight.w600)),
      subtitle: date.isEmpty
          ? null
          : Text(date, style: TextStyle(fontSize: 12, color: context.palette.textMuted)),
      trailing: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          if (canView) IconButton(tooltip: 'Görüntüle', icon: const Icon(Icons.visibility_outlined), onPressed: onView),
          if (perm.delete)
            deleting
                ? const Padding(
                    padding: EdgeInsets.all(12),
                    child: SizedBox(width: 20, height: 20, child: CircularProgressIndicator(strokeWidth: 2)),
                  )
                : IconButton(
                    tooltip: 'Sil',
                    icon: const Icon(Icons.delete_outline_rounded, color: AppColors.error),
                    onPressed: onDelete,
                  ),
        ],
      ),
    );
  }
}

/// Genişliğe göre 1–2 sütunlu kart ızgarası.
class _Grid extends StatelessWidget {
  const _Grid({required this.children});
  final List<Widget> children;

  @override
  Widget build(BuildContext context) {
    return LayoutBuilder(builder: (context, c) {
      final cols = c.maxWidth >= 700 ? 2 : 1;
      const gap = 12.0;
      final w = (c.maxWidth - gap * (cols - 1)) / cols;
      return Wrap(
        spacing: gap,
        runSpacing: gap,
        children: [for (final ch in children) SizedBox(width: w, child: ch)],
      );
    });
  }
}
