import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../../core/network/api_exception.dart';
import '../../../../core/network/json.dart';
import '../../../../core/session/edit_permissions.dart';
import '../../../../core/theme/app_colors.dart';
import '../../../../core/widgets/widgets.dart';
import '../../data/profile_models.dart';
import '../../providers/profile_providers.dart';

/// Karşılaştırma/gönderim için normalleştirme: metin kırpılır, boş → null.
Object? normalizeValue(Object? v) {
  if (v == null) return null;
  if (v is String) {
    final s = v.trim();
    return s.isEmpty ? null : s;
  }
  return v;
}

String? _key(Object? v) => normalizeValue(v)?.toString();

/// Form alanının bir anlık değeri.
class FieldValue {
  const FieldValue(this.value, {required this.editable, this.toApi});

  /// Ekrandaki (normalleştirilmemiş) değer.
  final Object? value;
  final bool editable;

  /// API'ye gönderilecek biçime çevirici (ör. seçim → int). Boş değer her
  /// zaman `null` gider.
  final Object? Function(Object? normalized)? toApi;
}

/// Yalnızca düzenlenebilir VE değişmiş alanları döndürür. Boşaltılan alan `null`.
Json changedPayload(Map<String, Object?> initial, Map<String, FieldValue> current) {
  final out = <String, dynamic>{};
  current.forEach((k, f) {
    if (!f.editable) return;
    if (_key(initial[k]) == _key(f.value)) return;
    final n = normalizeValue(f.value);
    out[k] = n == null ? null : (f.toApi?.call(n) ?? n);
  });
  return out;
}

/// Kaydedilmemiş değişiklik varsa geri çıkışta onay ister.
///
/// Not: `AppPage` başlığındaki geri butonu `context.pop()` kullandığı için
/// PopScope'u atlar. Bu yüzden form ekranları `dirty` iken `AppPage(showBack:
/// false)` verip sağ üstte [LeaveButton] gösterir.
class UnsavedChangesGuard extends StatelessWidget {
  const UnsavedChangesGuard({super.key, required this.dirty, required this.child});
  final bool dirty;
  final Widget child;

  /// Onay ister; onaylanırsa sayfayı kapatır.
  static Future<void> confirmLeave(BuildContext context) async {
    final ok = await showConfirmDialog(
      context,
      title: 'Değişiklikler kaydedilmedi',
      message: 'Yaptığınız değişiklikler kaybolacak. Çıkmak istediğinize emin misiniz?',
      confirmLabel: 'Çık',
      cancelLabel: 'Düzenlemeye Dön',
      destructive: true,
      icon: Icons.warning_amber_rounded,
    );
    if (ok && context.mounted && context.canPop()) context.pop();
  }

  @override
  Widget build(BuildContext context) {
    return PopScope(
      canPop: !dirty,
      onPopInvokedWithResult: (didPop, _) {
        if (!didPop) confirmLeave(context);
      },
      child: child,
    );
  }
}

/// Değişiklik varken başlıkta geri butonunun yerine geçen "Kapat" butonu.
class LeaveButton extends StatelessWidget {
  const LeaveButton({super.key});

  @override
  Widget build(BuildContext context) => HeaderIconButton(
        icon: Icons.close_rounded,
        tooltip: 'Kapat',
        onPressed: () => UnsavedChangesGuard.confirmLeave(context),
      );
}

/// Form ekranlarının ortak `AppPage` ayarları: değişiklik varken geri
/// butonu gizlenir, yerine onaylı "Kapat" gelir.
({bool? showBack, List<Widget> actions}) guardedHeader(BuildContext context, bool dirty) =>
    dirty && context.canPop() ? (showBack: false, actions: const [LeaveButton()]) : (showBack: null, actions: const []);

/// Bir kayıt ucu: hangi anahtarları taşıdığı ve nasıl gönderildiği.
class SavePart {
  const SavePart(this.label, this.keys, this.save);
  final String label;
  final Set<String> keys;
  final Future<void> Function(Json body) save;
}

/// Profil formlarının ortak durumu: ilk değerler, değişiklik takibi,
/// 422 alan hataları ve çok uçlu kayıt.
mixin ProfileFormMixin<T extends ConsumerStatefulWidget> on ConsumerState<T> {
  final formKey = GlobalKey<FormState>();
  bool ready = false;
  bool saving = false;
  final Map<String, Object?> initial = {};
  Map<String, String> fieldErrors = {};

  /// Ekrandaki güncel değerler (anahtar → değer + düzenlenebilirlik).
  Map<String, FieldValue> currentValues(EditPermissions p);

  bool isDirty(EditPermissions p) => changedPayload(initial, currentValues(p)).isNotEmpty;

  /// Doğrulayıcıyı yalnızca alan değiştiyse çalıştırır; sunucudaki eski/hatalı
  /// bir değer başka alanların kaydını engellemez. [transform]: ekrandaki
  /// metni ilk değerle karşılaştırılabilir biçime çevirir (ör. telefon → 10 hane).
  String? Function(String?)? ifChanged(
    String key,
    String? Function(String?)? validator, {
    String Function(String)? transform,
  }) {
    if (validator == null) return null;
    return (s) {
      final now = transform == null ? (s ?? '') : transform(s ?? '');
      if (_key(initial[key]) == _key(now)) return null;
      return validator(s);
    };
  }

  /// Alan değişince yeniden çiz ve o alanın sunucu hatasını temizle.
  void touched(String key) => setState(() => fieldErrors.remove(key));

  Future<void> saveParts(EditPermissions p, List<SavePart> parts) async {
    FocusScope.of(context).unfocus();
    if (!(formKey.currentState?.validate() ?? false)) {
      showSnack(context, 'Lütfen işaretli alanları düzeltin.', type: SnackType.warning);
      return;
    }
    final current = currentValues(p);
    final all = changedPayload(initial, current);
    if (all.isEmpty) {
      showSnack(context, 'Kaydedilecek bir değişiklik yok.');
      return;
    }
    final bodies = <SavePart, Json>{};
    for (final part in parts) {
      final body = <String, dynamic>{
        for (final e in all.entries)
          if (part.keys.contains(e.key)) e.key: e.value,
      };
      if (body.isNotEmpty) bodies[part] = body;
    }

    final container = ProviderScope.containerOf(context, listen: false);
    setState(() {
      saving = true;
      fieldErrors = {};
    });
    final failures = <String>[];
    final errs = <String, String>{};
    var anyOk = false;
    await Future.wait(bodies.entries.map((e) async {
      try {
        await e.key.save(e.value);
        anyOk = true;
        for (final k in e.value.keys) {
          initial[k] = current[k]?.value;
        }
      } catch (ex) {
        failures.add(bodies.length > 1 ? saveErrorMessage(ex, section: e.key.label) : saveErrorMessage(ex));
        if (ex is ApiException) {
          ex.fieldErrors.forEach((k, v) {
            if (v.isNotEmpty) errs[k] = v.first;
          });
        }
      }
    }));
    if (anyOk) invalidateProfileData(container);
    if (!mounted) return;
    setState(() {
      saving = false;
      fieldErrors = errs;
    });
    if (failures.isEmpty) {
      showSnack(context, 'Bilgileriniz kaydedildi.', type: SnackType.success);
      if (context.canPop()) context.pop();
    } else {
      showSnack(context, failures.join('\n'), type: SnackType.error);
    }
  }

  /// Ortak gövde: yetki/yükleme/hata durumları ve form.
  Widget buildState({
    required AsyncValue<Json> detail,
    required AsyncValue<ProfileFormOptions> options,
    required AsyncValue<EditPermissions> perms,
    required bool Function(EditPermissions p) canView,
    required void Function(Json detail, EditPermissions p) init,
    required Widget Function(ProfileFormOptions o, EditPermissions p) form,
  }) {
    if (!ready) {
      if (detail.hasError && !detail.hasValue) {
        return ErrorState(error: detail.error!, onRetry: () => ref.invalidate(profileDetailProvider));
      }
      if (!(detail.hasValue && options.hasValue && perms.hasValue)) return const LoadingView();
      init(detail.requireValue, perms.requireValue);
      ready = true;
    }
    final p = perms.value ?? EditPermissions.readOnly;
    if (!canView(p)) {
      return const EmptyState(
        icon: Icons.lock_outline_rounded,
        title: 'Erişim izniniz yok',
        message: 'Bu bilgileri görüntüleme izniniz bulunmuyor.',
      );
    }
    return Form(key: formKey, child: form(options.value ?? ProfileFormOptions.empty, p));
  }

  Widget saveButton(EditPermissions p, VoidCallback onSave) => Padding(
        padding: const EdgeInsets.only(top: 4),
        child: PrimaryButton(
          label: 'Kaydet',
          icon: Icons.save_rounded,
          loading: saving,
          onPressed: isDirty(p) ? onSave : null,
        ),
      );
}

/// Kaydetme hatası özeti (422'de alan hataları ayrıca alanların altında).
String saveErrorMessage(Object e, {String? section}) {
  final msg = e is ApiException ? e.message : 'Bir hata oluştu. Lütfen tekrar deneyin.';
  return section == null ? msg : '$section kaydedilemedi: $msg';
}

/// Hiç düzenleme yetkisi yoksa gösterilen uyarı.
class ReadOnlyNotice extends StatelessWidget {
  const ReadOnlyNotice({super.key, required this.what});
  final String what;

  @override
  Widget build(BuildContext context) => Padding(
        padding: const EdgeInsets.only(bottom: 16),
        child: InfoBanner(
          color: AppColors.warning,
          icon: Icons.lock_outline_rounded,
          message: '$what onaylanmış durumda. Değişiklik için insan kaynakları ile iletişime geçin.',
        ),
      );
}

/// Kart içinde form bölümü.
class FormSection extends StatelessWidget {
  const FormSection({super.key, required this.title, required this.icon, required this.children, this.subtitle});
  final String title;
  final String? subtitle;
  final IconData icon;
  final List<Widget> children;

  @override
  Widget build(BuildContext context) => Padding(
        padding: const EdgeInsets.only(bottom: 16),
        child: AppCard(
          padding: const EdgeInsets.fromLTRB(16, 8, 16, 4),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              SectionHeader(title: title, subtitle: subtitle, icon: icon),
              ...children,
            ],
          ),
        ),
      );
}

/// Seçim alanı; mevcut değer listede yoksa sunucudan gelen etiketle
/// ([fallbackLabel], ör. `gender_label`, `city_name`) gösterilir.
class ProfileSelect extends StatelessWidget {
  const ProfileSelect({
    super.key,
    required this.label,
    required this.value,
    required this.options,
    required this.enabled,
    required this.onChanged,
    this.icon,
    this.errorText,
    this.fallbackLabel,
  });

  final String label;
  final String? value;
  final List<Option<String>> options;
  final bool enabled;
  final ValueChanged<String?> onChanged;
  final IconData? icon;
  final String? errorText;
  final String? fallbackLabel;

  @override
  Widget build(BuildContext context) {
    var opts = options;
    final v = value;
    if (v != null && !opts.any((o) => o.value == v) && (fallbackLabel ?? '').trim().isNotEmpty) {
      opts = [Option(v, fallbackLabel!.trim()), ...opts];
    }
    return AppSelectField<String>(
      key: ValueKey('$label|${opts.length}|$enabled'),
      label: label,
      value: v,
      options: opts,
      enabled: enabled,
      icon: icon,
      errorText: errorText,
      hint: 'Seçin',
      onChanged: onChanged,
    );
  }
}

/// Geniş ekranda iki alanı yan yana, telefonda alt alta dizer.
class FieldPair extends StatelessWidget {
  const FieldPair({super.key, required this.first, required this.second, this.forceRow = false});
  final Widget first;
  final Widget second;
  final bool forceRow;

  @override
  Widget build(BuildContext context) {
    if (!forceRow && !context.isTablet) return Column(children: [first, second]);
    return Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [Expanded(child: first), const SizedBox(width: 12), Expanded(child: second)],
    );
  }
}
