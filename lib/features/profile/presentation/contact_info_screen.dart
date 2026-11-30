import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/network/json.dart';
import '../../../core/session/edit_permissions.dart';
import '../../../core/utils/formatters.dart';
import '../../../core/utils/validators.dart';
import '../../../core/widgets/widgets.dart';
import '../data/profile_models.dart';
import '../providers/profile_providers.dart';
import 'widgets/form_support.dart';

/// İletişim bilgileri: telefon/e-posta (`POST /profile/contact`) ve adres +
/// nüfusa kayıtlı yer (`POST /profile/personal`).
class ContactInfoScreen extends ConsumerStatefulWidget {
  const ContactInfoScreen({super.key});

  @override
  ConsumerState<ContactInfoScreen> createState() => _ContactInfoScreenState();
}

class _ContactInfoScreenState extends ConsumerState<ContactInfoScreen> with ProfileFormMixin {
  static const _contactKeys = {'phone', 'phone2', 'email'};
  static const _addressKeys = {'city', 'district', 'neighborhood', 'address', 'registered_city', 'registered_district'};

  final _phone = TextEditingController();
  final _phone2 = TextEditingController();
  final _email = TextEditingController();
  final _neighborhood = TextEditingController();
  final _address = TextEditingController();
  String? _city;
  String? _district;
  String? _regCity;
  String? _regDistrict;
  Json _detail = const {};

  @override
  void dispose() {
    for (final c in [_phone, _phone2, _email, _neighborhood, _address]) {
      c.dispose();
    }
    super.dispose();
  }

  void _init(Json d, EditPermissions p) {
    _detail = d;
    // Telefon: API'ye 10 hane; mevcut değer başında 0 / +90 ile gelebilir.
    final ph = TrPhoneInputFormatter.digits(asString(d['phone']));
    final ph2 = TrPhoneInputFormatter.digits(asString(d['phone2']));
    _phone.text = TrPhoneInputFormatter.format(ph);
    _phone2.text = TrPhoneInputFormatter.format(ph2);
    _email.text = asString(d['email']).trim();
    _neighborhood.text = asString(d['neighborhood']).trim();
    _address.text = asString(d['address']).trim();
    _city = asStringOrNull(d['city']);
    _district = asStringOrNull(d['district']);
    _regCity = asStringOrNull(d['registered_city']);
    _regDistrict = asStringOrNull(d['registered_district']);
    initial.addAll({
      'phone': ph,
      'phone2': ph2,
      'email': _email.text,
      'neighborhood': _neighborhood.text,
      'address': _address.text,
      'city': _city,
      'district': _district,
      'registered_city': _regCity,
      'registered_district': _regDistrict,
    });
  }

  @override
  Map<String, FieldValue> currentValues(EditPermissions p) {
    final address = p.canEdit('can_edit_address');
    Object? id(Object? v) => optionValueForApi('$v');
    return {
      'phone': FieldValue(TrPhoneInputFormatter.digits(_phone.text), editable: p.canEdit('can_edit_phone')),
      'phone2': FieldValue(TrPhoneInputFormatter.digits(_phone2.text), editable: p.canEdit('can_edit_phone2')),
      'email': FieldValue(_email.text, editable: p.canEdit('can_edit_email')),
      'city': FieldValue(_city, editable: address, toApi: id),
      'district': FieldValue(_district, editable: address, toApi: id),
      'neighborhood': FieldValue(_neighborhood.text, editable: p.canEdit('can_edit_neighborhood')),
      'address': FieldValue(_address.text, editable: address),
      'registered_city': FieldValue(_regCity, editable: address, toApi: id),
      'registered_district': FieldValue(_regDistrict, editable: address, toApi: id),
    };
  }

  void _save(EditPermissions p) {
    final repo = ref.read(profileRepositoryProvider);
    saveParts(p, [
      SavePart('Telefon ve e-posta', _contactKeys, repo.saveContact),
      SavePart('Adres bilgileri', _addressKeys, repo.savePersonal),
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
        title: 'İletişim Bilgileri',
        subtitle: 'Telefon, e-posta ve adres bilgileriniz',
        showBack: h.showBack,
        actions: h.actions,
        children: [
          buildState(
            detail: detail,
            options: options,
            perms: perms,
            canView: (p) => p.canView('can_view_contact_info'),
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
        if (!anyEditable) const ReadOnlyNotice(what: 'İletişim bilgileriniz'),
        FormSection(
          title: 'Telefon ve E-posta',
          icon: Icons.contact_phone_outlined,
          children: [
            FieldPair(
              first: AppTextField(
                label: 'Cep Telefonu',
                controller: _phone,
                icon: Icons.phone_outlined,
                hint: '5XX XXX XX XX',
                prefixText: '0 ',
                keyboardType: TextInputType.phone,
                inputFormatters: [TrPhoneInputFormatter()],
                enabled: v['phone']!.editable,
                validator: v['phone']!.editable
                    ? ifChanged('phone', (s) => V.trMobile(s), transform: TrPhoneInputFormatter.digits)
                    : null,
                errorText: fieldErrors['phone'],
                onChanged: (_) => touched('phone'),
              ),
              second: AppTextField(
                label: 'Alternatif Telefon',
                controller: _phone2,
                icon: Icons.phone_outlined,
                hint: '5XX XXX XX XX',
                prefixText: '0 ',
                keyboardType: TextInputType.phone,
                inputFormatters: [TrPhoneInputFormatter()],
                enabled: v['phone2']!.editable,
                validator: v['phone2']!.editable
                    ? ifChanged('phone2', (s) => V.trMobile(s, required: false), transform: TrPhoneInputFormatter.digits)
                    : null,
                errorText: fieldErrors['phone2'],
                onChanged: (_) => touched('phone2'),
              ),
            ),
            AppTextField(
              label: 'E-posta',
              controller: _email,
              icon: Icons.email_outlined,
              keyboardType: TextInputType.emailAddress,
              enabled: v['email']!.editable,
              validator: v['email']!.editable ? ifChanged('email', (s) => V.email(s)) : null,
              errorText: fieldErrors['email'],
              onChanged: (_) => touched('email'),
            ),
          ],
        ),
        FormSection(
          title: 'Adres Bilgileri',
          icon: Icons.home_outlined,
          children: [
            FieldPair(
              first: ProfileSelect(
                label: 'İl',
                value: _city,
                options: o.cities,
                enabled: v['city']!.editable,
                icon: Icons.location_city_outlined,
                errorText: fieldErrors['city'],
                fallbackLabel: asStringOrNull(_detail['city_name']),
                onChanged: (x) {
                  if (x == _city) return;
                  _city = x;
                  _district = null;
                  touched('city');
                },
              ),
              second: _DistrictSelect(
                key: ValueKey('district-$_city'),
                label: 'İlçe',
                cityId: _city,
                value: _district,
                enabled: v['district']!.editable,
                errorText: fieldErrors['district'],
                fallbackLabel: _city == asStringOrNull(_detail['city']) ? asStringOrNull(_detail['district_name']) : null,
                onChanged: (x) {
                  _district = x;
                  touched('district');
                },
              ),
            ),
            AppTextField(
              label: 'Mahalle',
              controller: _neighborhood,
              icon: Icons.signpost_outlined,
              enabled: v['neighborhood']!.editable,
              errorText: fieldErrors['neighborhood'],
              textCapitalization: TextCapitalization.words,
              onChanged: (_) => touched('neighborhood'),
            ),
            AppTextField(
              label: 'Açık Adres',
              controller: _address,
              icon: Icons.place_outlined,
              maxLines: 2,
              enabled: v['address']!.editable,
              errorText: fieldErrors['address'],
              textCapitalization: TextCapitalization.sentences,
              onChanged: (_) => touched('address'),
            ),
          ],
        ),
        FormSection(
          title: 'Nüfusa Kayıtlı Yer',
          icon: Icons.account_balance_outlined,
          children: [
            FieldPair(
              first: ProfileSelect(
                label: 'Nüfusa Kayıtlı İl',
                value: _regCity,
                options: o.cities,
                enabled: v['registered_city']!.editable,
                icon: Icons.location_city_outlined,
                errorText: fieldErrors['registered_city'],
                fallbackLabel: asStringOrNull(_detail['registered_city_name']),
                onChanged: (x) {
                  if (x == _regCity) return;
                  _regCity = x;
                  _regDistrict = null;
                  touched('registered_city');
                },
              ),
              second: _DistrictSelect(
                key: ValueKey('reg-district-$_regCity'),
                label: 'Nüfusa Kayıtlı İlçe',
                cityId: _regCity,
                value: _regDistrict,
                enabled: v['registered_district']!.editable,
                errorText: fieldErrors['registered_district'],
                fallbackLabel: _regCity == asStringOrNull(_detail['registered_city'])
                    ? asStringOrNull(_detail['registered_district_name'])
                    : null,
                onChanged: (x) {
                  _regDistrict = x;
                  touched('registered_district');
                },
              ),
            ),
          ],
        ),
        if (anyEditable) saveButton(p, () => _save(p)),
      ],
    );
  }
}

/// İle bağlı ilçe seçimi; il yoksa / yüklenirken / hatada bilgi gösterir.
class _DistrictSelect extends ConsumerWidget {
  const _DistrictSelect({
    super.key,
    required this.label,
    required this.cityId,
    required this.value,
    required this.enabled,
    required this.onChanged,
    this.errorText,
    this.fallbackLabel,
  });

  final String label;
  final String? cityId;
  final String? value;
  final bool enabled;
  final ValueChanged<String?> onChanged;
  final String? errorText;
  final String? fallbackLabel;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final city = cityId;
    Widget placeholder(String text, {Widget? suffix}) => FieldLabel(
          label: label,
          locked: !enabled,
          child: InputDecorator(
            isEmpty: true,
            decoration: InputDecoration(
              enabled: false,
              hintText: text,
              errorText: errorText,
              prefixIcon: const Icon(Icons.location_on_outlined, size: 20),
              suffixIcon: suffix,
            ),
          ),
        );

    if (city == null) return placeholder('Önce il seçin');
    final districts = ref.watch(profileDistrictsProvider(city));
    if (districts.hasError && !districts.hasValue) {
      return placeholder(
        'İlçeler yüklenemedi',
        suffix: IconButton(
          tooltip: 'Tekrar dene',
          icon: const Icon(Icons.refresh_rounded),
          onPressed: () => ref.invalidate(profileDistrictsProvider(city)),
        ),
      );
    }
    if (!districts.hasValue) return placeholder('İlçeler yükleniyor…');
    return ProfileSelect(
      label: label,
      value: value,
      options: districts.requireValue,
      enabled: enabled,
      icon: Icons.location_on_outlined,
      errorText: errorText,
      fallbackLabel: fallbackLabel,
      onChanged: onChanged,
    );
  }
}
