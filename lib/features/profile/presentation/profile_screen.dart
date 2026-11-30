import 'package:cached_network_image/cached_network_image.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:image_picker/image_picker.dart';

import '../../../core/network/api_client.dart';
import '../../../core/providers.dart';
import '../../../core/router/app_routes.dart';
import '../../../core/session/edit_permissions.dart';
import '../../../core/session/session_models.dart';
import '../../../core/theme/app_colors.dart';
import '../../../core/theme/app_theme.dart';
import '../../../core/widgets/widgets.dart';
import '../data/profile_models.dart';
import '../providers/profile_providers.dart';

/// Profil sekmesi: misafirde giriş çağrısı; girişlide başlık kartı (fotoğraf
/// değiştirme), tamamlama halkası, bölüm kartları, bağlantılar ve çıkış.
class ProfileScreen extends ConsumerStatefulWidget {
  const ProfileScreen({super.key});

  @override
  ConsumerState<ProfileScreen> createState() => _ProfileScreenState();
}

/// Bölüm → profil tamamlama `missing_fields` alanları.
abstract final class _Fields {
  static const personal = {
    'name', 'surname', 'id_number', 'birth_day', 'birth_place', 'gender', 'marital_status', //
    'mother_name', 'father_name', 'height', 'weight', 'blood_type', 'shoe_size', 'chronic_illness',
  };
  static const contact = {
    'phone', 'phone2', 'email', 'city', 'district', 'registered_city', 'registered_district', 'address', 'neighborhood',
  };
  static const education = {'education', 'education_level', 'language1'};
  static const work = {
    'iban', 'bank_name', 'bank_branch_code', 'bank_account_number', 'available_days', //
    'monday', 'tuesday', 'wednesday', 'thursday', 'friday', 'saturday', 'sunday',
  };

  static bool isDocument(String f) => f.endsWith('_file') || f == 'documents';
}

class _ProfileScreenState extends ConsumerState<ProfileScreen> {
  bool _uploadingPhoto = false;
  double? _photoProgress;
  int _photoVersion = 0;

  Future<void> _refresh() async {
    ref.invalidate(editPermissionsProvider);
    await Future.wait([
      ref.refresh(profileSummaryProvider.future).then((_) {}, onError: (_) {}),
      ref.refresh(profileCompletionProvider.future).then((_) {}, onError: (_) {}),
      ref.read(sessionProvider.notifier).refreshApproval().then((_) {}, onError: (_) {}),
    ]);
  }

  Future<void> _logout() async {
    final ok = await showConfirmDialog(
      context,
      title: 'Çıkış Yap',
      message: 'Hesabınızdan çıkış yapmak istediğinize emin misiniz?',
      confirmLabel: 'Çıkış Yap',
      destructive: true,
      icon: Icons.logout_rounded,
    );
    if (!ok) return;
    try {
      await ref.read(sessionProvider.notifier).logout();
    } catch (e) {
      if (mounted) showSnack(context, e, type: SnackType.error);
    }
  }

  // ------------------------------------------------------------ fotoğraf

  Future<void> _changePhoto() async {
    if (_uploadingPhoto) return;
    final source = await showAppSheet<ImageSource>(
      context,
      title: 'Profil Fotoğrafı',
      builder: (ctx) => SafeArea(
        top: false,
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            ListTile(
              leading: const IconBox(icon: Icons.photo_library_rounded, size: 20),
              title: Text(kIsWeb ? 'Dosyadan Seç' : 'Galeriden Seç'),
              onTap: () => Navigator.pop(ctx, ImageSource.gallery),
            ),
            if (!kIsWeb)
              ListTile(
                leading: const IconBox(icon: Icons.camera_alt_rounded, size: 20, color: AppColors.secondary),
                title: const Text('Kamera ile Çek'),
                onTap: () => Navigator.pop(ctx, ImageSource.camera),
              ),
            const SizedBox(height: 12),
          ],
        ),
      ),
    );
    if (source == null || !mounted) return;

    XFile? picked;
    try {
      picked = await ImagePicker().pickImage(source: source, maxWidth: 1024, maxHeight: 1024, imageQuality: 85);
    } catch (_) {
      if (mounted) {
        showSnack(context, 'Fotoğraf seçilemedi. Uygulamanın kamera/galeri iznini kontrol edin.', type: SnackType.error);
      }
      return;
    }
    if (picked == null || !mounted) return;
    final bytes = await picked.readAsBytes();
    if (!mounted) return;
    if (bytes.length > 5 * 1024 * 1024) {
      showSnack(context, 'Fotoğraf 5 MB\'tan küçük olmalı.', type: SnackType.warning);
      return;
    }
    final name = picked.name.isEmpty ? 'profil.jpg' : picked.name;

    final container = ProviderScope.containerOf(context, listen: false);
    setState(() {
      _uploadingPhoto = true;
      _photoProgress = null;
    });
    try {
      await ref.read(profileRepositoryProvider).uploadPhoto(
            UploadFile(bytes: bytes, filename: name),
            onProgress: (sent, total) {
              if (mounted && total > 0) setState(() => _photoProgress = sent / total);
            },
          );
      container.invalidate(profileSummaryProvider);
      container.invalidate(profileCompletionProvider);
      if (!mounted) return;
      setState(() => _photoVersion++);
      showSnack(context, 'Profil fotoğrafınız güncellendi.', type: SnackType.success);
    } catch (e) {
      if (mounted) showSnack(context, e, type: SnackType.error);
    } finally {
      if (mounted) setState(() => _uploadingPhoto = false);
    }
  }

  // ------------------------------------------------------------ yapı

  @override
  Widget build(BuildContext context) {
    final session = ref.watch(sessionProvider);
    if (!session.isAuthenticated) return _guest(context);

    final summary = ref.watch(profileSummaryProvider);
    final completion = ref.watch(profileCompletionProvider);
    final perms = ref.watch(editPermissionsProvider).value ?? EditPermissions.readOnly;
    final missing = completion.value?.missingFields ?? const <String>{};

    final sections = _sections(session, perms, missing);
    final left = <Widget>[
      if (summary.hasError && !summary.hasValue)
        Padding(
          padding: const EdgeInsets.only(bottom: 16),
          child: InfoBanner(
            color: AppColors.error,
            icon: Icons.error_outline_rounded,
            title: 'Profil bilgileri yüklenemedi',
            message: ErrorState.messageOf(summary.error!),
            action: SecondaryButton(
              label: 'Tekrar Dene',
              icon: Icons.refresh_rounded,
              expanded: false,
              onPressed: () => ref.invalidate(profileSummaryProvider),
            ),
          ),
        ),
      _CompletionCard(value: completion, onRetry: () => ref.invalidate(profileCompletionProvider)),
      const SizedBox(height: 8),
      const SectionHeader(title: 'Profil Bilgileri', icon: Icons.person_search_rounded),
      if (sections.isEmpty)
        const AppCard(
          child: EmptyState(
            icon: Icons.lock_outline_rounded,
            title: 'Erişim izniniz yok',
            message: 'Profil bilgilerine erişim izniniz bulunmamaktadır.',
          ),
        )
      else
        _Grid(children: sections),
    ];
    final right = <Widget>[
      const SectionHeader(title: 'Hesap', icon: Icons.manage_accounts_outlined),
      _LinkList(links: [
        _Link(Icons.settings_outlined, 'Ayarlar', 'Tema, bildirim ve şifre', () => context.push(AppRoutes.settings)),
        _Link(Icons.support_agent_rounded, 'Yardım ve Destek', 'Bize ulaşın', () => context.push(AppRoutes.support)),
        _Link(Icons.info_outline_rounded, 'Hakkımızda', 'Uygulama ve şirket bilgileri', () => context.push(AppRoutes.about)),
      ]),
      const SizedBox(height: 12),
      _LinkList(links: [
        _Link(Icons.logout_rounded, 'Çıkış Yap', 'Hesabınızdan çıkış yapın', _logout, color: AppColors.error),
      ]),
    ];

    return AppPage(
      title: 'Profilim',
      subtitle: 'Bilgilerinizi görüntüleyin ve güncelleyin',
      maxWidth: Breakpoints.list,
      onRefresh: _refresh,
      header: _ProfileHeader(
        summary: summary,
        approval: session.approval,
        uploading: _uploadingPhoto,
        progress: _photoProgress,
        photoVersion: _photoVersion,
        onChangePhoto: _changePhoto,
      ),
      children: [
        if (context.isWide)
          Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Expanded(child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: left)),
              const SizedBox(width: 24),
              SizedBox(width: 340, child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: right)),
            ],
          )
        else ...[
          ...left,
          const SizedBox(height: 16),
          ...right,
        ],
      ],
    );
  }

  List<Widget> _sections(SessionState session, EditPermissions perms, Set<String> missing) {
    bool miss(Set<String> fields) => missing.any(fields.contains);
    final approved = session.isApproved;
    return [
      if (perms.canView('can_view_personal_info'))
        _SectionTile(
          icon: Icons.person_outline_rounded,
          color: AppColors.primary,
          title: 'Kişisel Bilgiler',
          subtitle: 'Ad, soyad, T.C. kimlik, doğum tarihi',
          missing: miss(_Fields.personal),
          onTap: () => context.push(AppRoutes.profilePersonal),
        ),
      if (perms.canView('can_view_contact_info'))
        _SectionTile(
          icon: Icons.contact_phone_outlined,
          color: AppColors.accent,
          title: 'İletişim Bilgileri',
          subtitle: 'Telefon, e-posta, adres',
          missing: miss(_Fields.contact),
          onTap: () => context.push(AppRoutes.profileContact),
        ),
      if (perms.canView('can_view_education_info'))
        _SectionTile(
          icon: Icons.school_outlined,
          color: AppColors.secondary,
          title: 'Eğitim ve Ek Bilgiler',
          subtitle: 'Eğitim seviyesi, yabancı dil',
          missing: miss(_Fields.education),
          onTap: () => context.push(AppRoutes.profileEducation),
        ),
      if (approved && (perms.canView('can_view_bank_info') || perms.canView('can_view_availability')))
        _SectionTile(
          icon: Icons.account_balance_wallet_outlined,
          color: AppColors.warning,
          title: 'Banka ve Müsaitlik',
          subtitle: 'IBAN, banka hesabı ve müsait günler',
          missing: miss(_Fields.work),
          onTap: () => context.push(AppRoutes.workInfo),
        ),
      if (approved)
        _SectionTile(
          icon: Icons.folder_open_rounded,
          color: AppColors.info,
          title: 'Belgelerim',
          subtitle: 'Evraklarınızı yükleyin ve görüntüleyin',
          missing: missing.any(_Fields.isDocument),
          onTap: () => context.push(AppRoutes.documents),
        ),
    ];
  }

  Widget _guest(BuildContext context) {
    return AppPage(
      title: 'Profilim',
      subtitle: 'Hesabınıza giriş yapın',
      header: Column(
        children: [
          Container(
            padding: const EdgeInsets.all(18),
            decoration: BoxDecoration(
              shape: BoxShape.circle,
              color: AppColors.primary.withValues(alpha: 0.1),
            ),
            child: const Icon(Icons.lock_outline_rounded, size: 44, color: AppColors.primary),
          ),
          const SizedBox(height: 14),
          const Text('Giriş Yapmanız Gerekiyor',
              textAlign: TextAlign.center, style: TextStyle(fontSize: 18, fontWeight: FontWeight.w700)),
          const SizedBox(height: 6),
          Text(
            'Profilinizi görüntülemek ve iş başvurusu yapmak için giriş yapın ya da yeni hesap oluşturun.',
            textAlign: TextAlign.center,
            style: TextStyle(color: context.palette.textMuted, height: 1.4),
          ),
          const SizedBox(height: 18),
          PrimaryButton(label: 'Giriş Yap', icon: Icons.login_rounded, onPressed: () => context.push(AppRoutes.login)),
          const SizedBox(height: 10),
          SecondaryButton(
            label: 'Kayıt Ol',
            icon: Icons.person_add_outlined,
            color: AppColors.primary,
            onPressed: () => context.push(AppRoutes.register),
          ),
        ],
      ),
      children: [
        const SectionHeader(title: 'Bilgi', icon: Icons.info_outline_rounded),
        _LinkList(links: [
          _Link(Icons.support_agent_rounded, 'Yardım ve Destek', 'Bize ulaşın', () => context.push(AppRoutes.support)),
          _Link(Icons.info_outline_rounded, 'Hakkımızda', 'Uygulama ve şirket bilgileri', () => context.push(AppRoutes.about)),
        ]),
      ],
    );
  }
}

// ---------------------------------------------------------------- başlık

class _ProfileHeader extends StatelessWidget {
  const _ProfileHeader({
    required this.summary,
    required this.approval,
    required this.uploading,
    required this.progress,
    required this.photoVersion,
    required this.onChangePhoto,
  });

  final AsyncValue<ProfileSummary?> summary;
  final ApprovalStatus? approval;
  final bool uploading;
  final double? progress;
  final int photoVersion;
  final VoidCallback onChangePhoto;

  @override
  Widget build(BuildContext context) {
    final s = summary.value;
    final loading = s == null && summary.isLoading;
    final (label, color, icon) = switch (approval) {
      final a? when a.isApproved => ('Onaylı', AppColors.success, Icons.verified_rounded),
      final a? when a.isRejected => ('Başvuru Reddedildi', AppColors.error, Icons.cancel_outlined),
      _ => ('Onay Bekliyor', AppColors.warning, Icons.hourglass_top_rounded),
    };
    final titles = s?.titles ?? const <String>[];

    return Row(
      children: [
        _Avatar(
          summary: s,
          uploading: uploading,
          progress: progress,
          version: photoVersion,
          onTap: onChangePhoto,
        ),
        const SizedBox(width: 16),
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              if (loading)
                Container(
                  height: 20,
                  width: 160,
                  decoration: BoxDecoration(
                    color: context.palette.border,
                    borderRadius: BorderRadius.circular(AppRadius.sm),
                  ),
                )
              else
                Text(
                  s?.fullName ?? 'Kullanıcı',
                  maxLines: 2,
                  overflow: TextOverflow.ellipsis,
                  style: const TextStyle(fontSize: 20, fontWeight: FontWeight.w800),
                ),
              const SizedBox(height: 4),
              Text(
                titles.isEmpty ? 'Çalışan' : titles.join(' · '),
                maxLines: 2,
                overflow: TextOverflow.ellipsis,
                style: TextStyle(color: context.palette.textMuted, fontSize: 13),
              ),
              const SizedBox(height: 8),
              StatusBadge(label: label, color: color, icon: icon, dense: true),
            ],
          ),
        ),
      ],
    );
  }
}

class _Avatar extends StatelessWidget {
  const _Avatar({
    required this.summary,
    required this.uploading,
    required this.progress,
    required this.version,
    required this.onTap,
  });

  final ProfileSummary? summary;
  final bool uploading;
  final double? progress;
  final int version;
  final VoidCallback onTap;

  static const double size = 84;

  @override
  Widget build(BuildContext context) {
    final url = summary?.profileImage;
    final initials = Container(
      decoration: const BoxDecoration(gradient: AppColors.brandGradient),
      alignment: Alignment.center,
      child: summary == null
          ? const Icon(Icons.person_rounded, color: Colors.white, size: 42)
          : Text(summary!.initials, style: const TextStyle(color: Colors.white, fontSize: 28, fontWeight: FontWeight.w800)),
    );

    return Semantics(
      button: true,
      label: 'Profil fotoğrafını değiştir',
      child: Tooltip(
        message: 'Profil fotoğrafını değiştir',
        child: InkWell(
          customBorder: const CircleBorder(),
          onTap: uploading ? null : onTap,
          child: SizedBox(
            width: size,
            height: size,
            child: Stack(
              clipBehavior: Clip.none,
              children: [
                ClipOval(
                  child: SizedBox(
                    width: size,
                    height: size,
                    child: url == null
                        ? initials
                        : CachedNetworkImage(
                            imageUrl: url,
                            cacheKey: version == 0 ? null : '$url#$version',
                            fit: BoxFit.cover,
                            placeholder: (_, _) => initials,
                            errorWidget: (_, _, _) => initials,
                          ),
                  ),
                ),
                if (uploading)
                  Positioned.fill(
                    child: Container(
                      decoration: BoxDecoration(shape: BoxShape.circle, color: Colors.black.withValues(alpha: 0.45)),
                      alignment: Alignment.center,
                      child: SizedBox(
                        width: 36,
                        height: 36,
                        child: CircularProgressIndicator(value: progress, strokeWidth: 3, color: Colors.white),
                      ),
                    ),
                  ),
                Positioned(
                  right: -2,
                  bottom: -2,
                  child: Container(
                    padding: const EdgeInsets.all(6),
                    decoration: BoxDecoration(
                      color: AppColors.accent,
                      shape: BoxShape.circle,
                      border: Border.all(color: context.palette.card, width: 2),
                    ),
                    child: const Icon(Icons.photo_camera_rounded, size: 16, color: Colors.white),
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

// ---------------------------------------------------------------- tamamlama

class _CompletionCard extends StatelessWidget {
  const _CompletionCard({required this.value, required this.onRetry});
  final AsyncValue<ProfileCompletion?> value;
  final VoidCallback onRetry;

  static Color colorOf(int pct) => pct >= 80 ? AppColors.success : (pct >= 50 ? AppColors.warning : AppColors.error);

  @override
  Widget build(BuildContext context) {
    final c = value.value;
    if (c == null && value.hasError) {
      return AppCard(
        child: Row(
          children: [
            const IconBox(icon: Icons.pie_chart_outline_rounded, color: AppColors.neutral),
            const SizedBox(width: 12),
            Expanded(
              child: Text('Profil tamamlama durumu alınamadı.',
                  style: TextStyle(color: context.palette.textMuted, fontSize: 13)),
            ),
            TextButton(onPressed: onRetry, child: const Text('Tekrar Dene')),
          ],
        ),
      );
    }
    final pct = c?.percentage ?? 0;
    final color = c == null ? AppColors.primary : colorOf(pct);
    final done = c != null && pct >= 80;
    final missing = c?.missing ?? const <MissingField>[];
    const maxChips = 6;

    return AppCard(
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          SizedBox(
            width: 76,
            height: 76,
            child: Stack(
              fit: StackFit.expand,
              children: [
                CircularProgressIndicator(
                  value: c == null ? null : pct / 100,
                  strokeWidth: 7,
                  strokeCap: StrokeCap.round,
                  color: color,
                  backgroundColor: color.withValues(alpha: 0.15),
                ),
                Center(
                  child: Text(
                    c == null ? '…' : '%$pct',
                    style: TextStyle(fontSize: 18, fontWeight: FontWeight.w800, color: color),
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(width: 16),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  done ? (pct >= 100 ? 'Profiliniz tamamlandı' : 'Profiliniz neredeyse tamam') : 'Profil Tamamlama',
                  style: const TextStyle(fontSize: 16, fontWeight: FontWeight.w700),
                ),
                const SizedBox(height: 4),
                Text(
                  c == null
                      ? 'Yükleniyor…'
                      : missing.isEmpty
                          ? 'Eksik bilgi bulunmuyor.'
                          : 'Eksik bilgilerinizi tamamlayarak başvurularınızda öne çıkın.',
                  style: TextStyle(fontSize: 13, color: context.palette.textMuted, height: 1.35),
                ),
                if (missing.isNotEmpty) ...[
                  const SizedBox(height: 10),
                  Wrap(
                    spacing: 6,
                    runSpacing: 6,
                    children: [
                      for (final m in missing.take(maxChips))
                        StatusBadge(label: m.label, color: AppColors.warning, dense: true),
                      if (missing.length > maxChips)
                        StatusBadge(label: '+${missing.length - maxChips}', color: AppColors.neutral, dense: true),
                    ],
                  ),
                ],
              ],
            ),
          ),
        ],
      ),
    );
  }
}

// ---------------------------------------------------------------- bölümler

class _SectionTile extends StatelessWidget {
  const _SectionTile({
    required this.icon,
    required this.color,
    required this.title,
    required this.subtitle,
    required this.missing,
    required this.onTap,
  });

  final IconData icon;
  final Color color;
  final String title;
  final String subtitle;
  final bool missing;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return AppCard(
      onTap: onTap,
      padding: const EdgeInsets.all(14),
      child: Row(
        children: [
          IconBox(icon: icon, color: color),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    Flexible(
                      child: Text(title,
                          overflow: TextOverflow.ellipsis,
                          style: const TextStyle(fontSize: 15, fontWeight: FontWeight.w600)),
                    ),
                    if (missing) ...[
                      const SizedBox(width: 8),
                      const StatusBadge(label: 'Eksik', color: AppColors.warning, dense: true),
                    ],
                  ],
                ),
                const SizedBox(height: 2),
                Text(subtitle,
                    maxLines: 2,
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(fontSize: 12, color: context.palette.textMuted)),
              ],
            ),
          ),
          Icon(Icons.chevron_right_rounded, color: context.palette.textMuted),
        ],
      ),
    );
  }
}

/// Genişliğe göre 1 veya 2 sütunlu kart ızgarası.
class _Grid extends StatelessWidget {
  const _Grid({required this.children});
  final List<Widget> children;

  @override
  Widget build(BuildContext context) {
    return LayoutBuilder(builder: (context, c) {
      final cols = c.maxWidth >= 560 ? 2 : 1;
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

class _Link {
  const _Link(this.icon, this.title, this.subtitle, this.onTap, {this.color});
  final IconData icon;
  final String title;
  final String subtitle;
  final VoidCallback onTap;
  final Color? color;
}

class _LinkList extends StatelessWidget {
  const _LinkList({required this.links});
  final List<_Link> links;

  @override
  Widget build(BuildContext context) {
    return AppCard(
      padding: EdgeInsets.zero,
      child: Column(
        children: [
          for (var i = 0; i < links.length; i++) ...[
            if (i > 0) Divider(height: 1, indent: 16, endIndent: 16, color: context.palette.border),
            ListTile(
              shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(AppRadius.lg)),
              leading: IconBox(icon: links[i].icon, color: links[i].color, size: 20),
              title: Text(
                links[i].title,
                style: TextStyle(fontWeight: FontWeight.w600, color: links[i].color),
              ),
              subtitle: Text(links[i].subtitle, style: TextStyle(fontSize: 12, color: context.palette.textMuted)),
              trailing: Icon(Icons.chevron_right_rounded, color: context.palette.textMuted),
              onTap: links[i].onTap,
            ),
          ],
        ],
      ),
    );
  }
}
