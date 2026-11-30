import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/network/json.dart';
import '../../../core/session/edit_permissions.dart';
import '../../../core/utils/formatters.dart';
import '../../../core/utils/validators.dart';
import '../../../core/widgets/widgets.dart';
import '../data/profile_models.dart';
import '../providers/profile_providers.dart';
import 'widgets/form_support.dart';

/// Kişisel bilgiler: kimlik, aile, fiziksel/sağlık.
///
/// Kimlik/aile alanları `POST /profile/personal`, fiziksel alanlar (kan grubu,
/// boy, kilo, ayakkabı) backend'de `POST /profile/education` ucundadır
/// (eski uygulamanın sözleşmesi korunur).
class PersonalInfoScreen extends ConsumerStatefulWidget {
  const PersonalInfoScreen({super.key});

  @override
  ConsumerState<PersonalInfoScreen> createState() => _PersonalInfoScreenState();
}

class _PersonalInfoScreenState extends ConsumerState<PersonalInfoScreen> with ProfileFormMixin {
  static const _textKeys = [
    'name',
    'surname',
    'id_number',
    'birth_place',
    'mother_name',
    'father_name',
    'chronic_illness',
    'height',
    'weight',
    'shoe_size',
  ];
  static const _intKeys = {'height', 'weight', 'shoe_size'};
  static const _educationKeys = {'blood_type', 'height', 'weight', 'shoe_size'};
  static const _personalKeys = {
    'name',
    'surname',
    'id_number',
    'gender',
    'birth_day',
    'birth_place',
    'marital_status',
    'mother_name',
    'father_name',
    'chronic_illness',
  };

  final _c = {for (final k in _textKeys) k: TextEditingController()};
  String? _gender;
  String? _marital;
  String? _blood;
  DateTime? _birth;
  Json _detail = const {};

  @override
  void dispose() {
    for (final c in _c.values) {
      c.dispose();
    }
    super.dispose();
  }

  void _init(Json d, EditPermissions p) {
    _detail = d;
    for (final k in _textKeys) {
      final v = _intKeys.contains(k) ? (asIntOrNull(d[k])?.toString() ?? '') : asString(d[k]).trim();
      _c[k]!.text = v;
      initial[k] = v;
    }
    _gender = asStringOrNull(d['gender']);
    _marital = asStringOrNull(d['marital_status']);
    _blood = asStringOrNull(d['blood_type']);
    _birth = asDate(d['birth_day']);
    initial['gender'] = _gender;
    initial['marital_status'] = _marital;
    initial['blood_type'] = _blood;
    initial['birth_day'] = _birth == null ? null : Fmt.apiDate(_birth!);
  }

  @override
  Map<String, FieldValue> currentValues(EditPermissions p) {
    final name = p.canEdit('can_edit_name');
    final physical = p.canEdit('can_edit_physical_info');
    int? toInt(Object? v) => int.tryParse('$v');
    return {
      'name': FieldValue(_c['name']!.text, editable: name),
      'surname': FieldValue(_c['surname']!.text, editable: p.canEdit('can_edit_surname')),
      'id_number': FieldValue(_c['id_number']!.text, editable: p.canEdit('can_edit_id_number')),
      'gender': FieldValue(_gender, editable: p.canEdit('can_edit_gender'), toApi: (v) => optionValueForApi('$v')),
      'birth_day': FieldValue(_birth == null ? null : Fmt.apiDate(_birth!), editable: p.canEdit('can_edit_birth_date')),
      'birth_place': FieldValue(_c['birth_place']!.text, editable: p.canEdit('can_edit_birth_place')),
      // Eski uygulama: medeni durum ve anne/baba adı için ayrı izin yok → can_edit_name.
      'marital_status': FieldValue(_marital, editable: name, toApi: (v) => optionValueForApi('$v')),
      'mother_name': FieldValue(_c['mother_name']!.text, editable: name),
      'father_name': FieldValue(_c['father_name']!.text, editable: name),
      'chronic_illness': FieldValue(_c['chronic_illness']!.text, editable: physical),
      'blood_type': FieldValue(_blood, editable: physical, toApi: (v) => optionValueForApi('$v')),
      'height': FieldValue(_c['height']!.text, editable: physical, toApi: toInt),
      'weight': FieldValue(_c['weight']!.text, editable: physical, toApi: toInt),
      'shoe_size': FieldValue(_c['shoe_size']!.text, editable: physical, toApi: toInt),
    };
  }

  void _save(EditPermissions p) {
    final repo = ref.read(profileRepositoryProvider);
    saveParts(p, [
      SavePart('Kişisel bilgiler', _personalKeys, repo.savePersonal),
      SavePart('Fiziksel bilgiler', _educationKeys, repo.saveEducation),
    ]);
  }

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
        title: 'Kişisel Bilgiler',
        subtitle: 'Kimlik, aile ve fiziksel bilgileriniz',
        showBack: h.showBack,
        actions: h.actions,
        children: [
          buildState(
            detail: detail,
            options: options,
            perms: perms,
            canView: (p) => p.canView('can_view_personal_info'),
            init: _init,
            form: _form,
          ),
        ],
      ),
    );
  }

  Widget _text(
    String key,
    String label,
    IconData icon, {
    required bool editable,
    String? Function(String?)? validator,
    TextInputType? keyboard,
    List<TextInputFormatter>? formatters,
    int maxLines = 1,
    int? maxLength,
    String? suffix,
    TextCapitalization caps = TextCapitalization.words,
  }) {
    return AppTextField(
      label: label,
      controller: _c[key],
      icon: icon,
      enabled: editable,
      validator: editable ? ifChanged(key, validator) : null,
      errorText: fieldErrors[key],
      keyboardType: keyboard,
      inputFormatters: formatters,
      maxLines: maxLines,
      maxLength: maxLength,
      textCapitalization: caps,
      suffix: suffix == null ? null : Padding(padding: const EdgeInsets.only(right: 12, top: 14), child: Text(suffix)),
      onChanged: (_) => touched(key),
    );
  }

  Widget _form(ProfileFormOptions o, EditPermissions p) {
    final v = currentValues(p);
    final anyEditable = v.values.any((f) => f.editable);
    final showPhysical = p.canView('can_view_physical_info');
    final now = DateTime.now();
    final digits = [FilteringTextInputFormatter.digitsOnly];

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        if (!anyEditable) const ReadOnlyNotice(what: 'Kişisel bilgileriniz'),
        FormSection(
          title: 'Temel Bilgiler',
          icon: Icons.badge_outlined,
          children: [
            FieldPair(
              first: _text('name', 'Ad', Icons.person_outline_rounded,
                  editable: v['name']!.editable, validator: V.required('Ad')),
              second: _text('surname', 'Soyad', Icons.person_outline_rounded,
                  editable: v['surname']!.editable, validator: V.required('Soyad')),
            ),
            FieldPair(
              first: _text('id_number', 'T.C. Kimlik No', Icons.badge_outlined,
                  editable: v['id_number']!.editable,
                  validator: (s) => V.tcKimlik(s, required: false),
                  keyboard: TextInputType.number,
                  formatters: [FilteringTextInputFormatter.digitsOnly, LengthLimitingTextInputFormatter(11)]),
              second: ProfileSelect(
                label: 'Cinsiyet',
                value: _gender,
                options: o.genders,
                enabled: v['gender']!.editable,
                icon: Icons.wc_outlined,
                errorText: fieldErrors['gender'],
                fallbackLabel: asStringOrNull(_detail['gender_label']),
                onChanged: (x) {
                  _gender = x;
                  touched('gender');
                },
              ),
            ),
            FieldPair(
              first: AppDateField(
                label: 'Doğum Tarihi',
                value: _birth,
                enabled: v['birth_day']!.editable,
                firstDate: DateTime(1940),
                lastDate: now,
                initialDate: DateTime(1990),
                errorText: fieldErrors['birth_day'],
                onChanged: (d) {
                  _birth = d;
                  touched('birth_day');
                },
              ),
              second: _text('birth_place', 'Doğum Yeri', Icons.location_city_outlined,
                  editable: v['birth_place']!.editable),
            ),
          ],
        ),
        FormSection(
          title: 'Aile Bilgileri',
          icon: Icons.family_restroom_outlined,
          children: [
            ProfileSelect(
              label: 'Medeni Durum',
              value: _marital,
              options: o.maritalStatuses,
              enabled: v['marital_status']!.editable,
              icon: Icons.family_restroom_outlined,
              errorText: fieldErrors['marital_status'],
              fallbackLabel: asStringOrNull(_detail['marital_status_label']),
              onChanged: (x) {
                _marital = x;
                touched('marital_status');
              },
            ),
            FieldPair(
              first: _text('mother_name', 'Anne Adı', Icons.woman_outlined, editable: v['mother_name']!.editable),
              second: _text('father_name', 'Baba Adı', Icons.man_outlined, editable: v['father_name']!.editable),
            ),
          ],
        ),
        if (showPhysical)
          FormSection(
            title: 'Fiziksel ve Sağlık Bilgileri',
            icon: Icons.monitor_heart_outlined,
            children: [
              FieldPair(
                first: ProfileSelect(
                  label: 'Kan Grubu',
                  value: _blood,
                  options: o.bloodTypes,
                  enabled: v['blood_type']!.editable,
                  icon: Icons.bloodtype_outlined,
                  errorText: fieldErrors['blood_type'],
                  fallbackLabel: asStringOrNull(_detail['blood_type_label']),
                  onChanged: (x) {
                    _blood = x;
                    touched('blood_type');
                  },
                ),
                second: _text('shoe_size', 'Ayakkabı Numarası', Icons.straighten_rounded,
                    editable: v['shoe_size']!.editable,
                    keyboard: TextInputType.number,
                    formatters: [...digits, LengthLimitingTextInputFormatter(2)],
                    validator: _range(20, 55, 'Ayakkabı numarası')),
              ),
              FieldPair(
                forceRow: true,
                first: _text('height', 'Boy (cm)', Icons.height_rounded,
                    editable: v['height']!.editable,
                    keyboard: TextInputType.number,
                    formatters: [...digits, LengthLimitingTextInputFormatter(3)],
                    validator: _range(100, 250, 'Boy')),
                second: _text('weight', 'Kilo (kg)', Icons.monitor_weight_outlined,
                    editable: v['weight']!.editable,
                    keyboard: TextInputType.number,
                    formatters: [...digits, LengthLimitingTextInputFormatter(3)],
                    validator: _range(30, 250, 'Kilo')),
              ),
              _text('chronic_illness', 'Kronik Hastalık', Icons.medical_information_outlined,
                  editable: v['chronic_illness']!.editable,
                  maxLines: 2,
                  caps: TextCapitalization.sentences),
            ],
          ),
        if (anyEditable) saveButton(p, () => _save(p)),
      ],
    );
  }

  /// Boşsa geçerli; doluysa aralık kontrolü.
  String? Function(String?) _range(int min, int max, String label) => (s) {
        final t = (s ?? '').trim();
        if (t.isEmpty) return null;
        final n = int.tryParse(t);
        if (n == null || n < min || n > max) return '$label $min–$max arasında olmalı';
        return null;
      };
}
