import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/network/json.dart';
import '../../../core/session/edit_permissions.dart';
import '../../../core/widgets/widgets.dart';
import '../data/profile_models.dart';
import '../providers/profile_providers.dart';
import 'widgets/form_support.dart';

/// Eğitim ve ek bilgiler: eğitim seviyesi ve yabancı dil
/// (`POST /profile/education` `{education, language1}`).
class EducationInfoScreen extends ConsumerStatefulWidget {
  const EducationInfoScreen({super.key});

  @override
  ConsumerState<EducationInfoScreen> createState() => _EducationInfoScreenState();
}

class _EducationInfoScreenState extends ConsumerState<EducationInfoScreen> with ProfileFormMixin {
  String? _education;
  String? _language;
  Json _detail = const {};

  void _init(Json d, EditPermissions p) {
    _detail = d;
    _education = asStringOrNull(d['education'] ?? d['education_level']);
    _language = asStringOrNull(d['language1']);
    initial['education'] = _education;
    initial['language1'] = _language;
  }

  @override
  Map<String, FieldValue> currentValues(EditPermissions p) => {
        'education': FieldValue(_education,
            editable: p.canEdit('can_edit_education_level'), toApi: (v) => optionValueForApi('$v')),
        'language1': FieldValue(_language, editable: p.canEdit('can_edit_language1'), toApi: (v) => optionValueForApi('$v')),
      };

  @override
  Widget build(BuildContext context) {
    final detail = ref.watch(profileDetailProvider);
    final options = ref.watch(profileFormOptionsProvider);
    final perms = ref.watch(editPermissionsProvider);
    final p = perms.value ?? EditPermissions.readOnly;
    final dirty = ready && isDirty(p);
    final h = guardedHeader(context, dirty);

    return UnsavedChangesGuard(
      dirty: dirty,
      child: AppPage(
        title: 'Eğitim ve Ek Bilgiler',
        subtitle: 'Eğitim durumu ve yabancı dil bilginiz',
        showBack: h.showBack,
        actions: h.actions,
        children: [
          buildState(
            detail: detail,
            options: options,
            perms: perms,
            canView: (p) => p.canView('can_view_education_info'),
            init: _init,
            form: _form,
          ),
        ],
      ),
    );
  }

  Widget _form(ProfileFormOptions o, EditPermissions p) {
    final v = currentValues(p);
    final anyEditable = v.values.any((f) => f.editable);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        if (!anyEditable) const ReadOnlyNotice(what: 'Eğitim bilgileriniz'),
        FormSection(
          title: 'Eğitim Durumu',
          icon: Icons.school_outlined,
          children: [
            ProfileSelect(
              label: 'Eğitim Seviyesi',
              value: _education,
              options: o.educationLevels,
              enabled: v['education']!.editable,
              icon: Icons.school_outlined,
              errorText: fieldErrors['education'],
              fallbackLabel: asStringOrNull(_detail['education_level_label'] ?? _detail['education_label']),
              onChanged: (x) {
                _education = x;
                touched('education');
              },
            ),
          ],
        ),
        FormSection(
          title: 'Yabancı Dil Bilgisi',
          icon: Icons.translate_rounded,
          children: [
            ProfileSelect(
              label: 'Yabancı Dil',
              value: _language,
              options: o.languages,
              enabled: v['language1']!.editable,
              icon: Icons.language_outlined,
              errorText: fieldErrors['language1'],
              fallbackLabel: asStringOrNull(_detail['language1_label']),
              onChanged: (x) {
                _language = x;
                touched('language1');
              },
            ),
          ],
        ),
        const Padding(
          padding: EdgeInsets.only(bottom: 16),
          child: InfoBanner(message: 'Sertifikalarınızı ve diğer belgelerinizi Belgelerim bölümünden yükleyebilirsiniz.'),
        ),
        if (anyEditable)
          saveButton(p, () {
            final repo = ref.read(profileRepositoryProvider);
            saveParts(p, [SavePart('Eğitim bilgileri', const {'education', 'language1'}, repo.saveEducation)]);
          }),
      ],
    );
  }
}
