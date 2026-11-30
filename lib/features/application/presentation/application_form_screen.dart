import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:vardiya_app/core/network/api_exception.dart';
import 'package:vardiya_app/core/network/json.dart';
import 'package:vardiya_app/core/providers.dart';
import 'package:vardiya_app/core/router/app_routes.dart';
import 'package:vardiya_app/core/theme/app_colors.dart';
import 'package:vardiya_app/core/theme/app_theme.dart';
import 'package:vardiya_app/core/utils/formatters.dart';
import 'package:vardiya_app/core/utils/validators.dart';
import 'package:vardiya_app/core/widgets/widgets.dart';

import '../../completion/providers/completion_status_provider.dart';
import '../data/application_repository.dart';
import '../providers/application_providers.dart';
import 'widgets/application_steps.dart';

/// Onaysız kullanıcının 4 adımlı iş başvurusu formu.
///
/// Form değerleri bu ekranın state'inde tutulur ve sağlayıcılar autoDispose
/// olduğundan ekran her açılışta temiz başlar (reddedilen kullanıcıda varsa
/// önceki başvuru ile ön doldurulur).
class ApplicationFormScreen extends ConsumerStatefulWidget {
  const ApplicationFormScreen({super.key});

  @override
  ConsumerState<ApplicationFormScreen> createState() => _ApplicationFormScreenState();
}

class _ApplicationFormScreenState extends ConsumerState<ApplicationFormScreen> {
  static const _steps = [
    StepInfo('Kişisel Bilgiler', 'Kimlik ve iletişim bilgileriniz', Icons.person_outline_rounded),
    StepInfo('Adres Bilgileri', 'Nüfus kaydı, ikamet adresi ve e-posta', Icons.home_outlined),
    StepInfo('İş Bilgileri', 'Pozisyon, banka ve ek bilgiler', Icons.work_outline_rounded),
    StepInfo('Müsaitlik', 'Çalışabileceğiniz günler', Icons.event_available_outlined),
  ];

  /// Sunucu alan hatalarını ilgili adıma eşlemek için (sıra = ekrandaki sıra).
  static const _stepFields = [
    [
      'name', 'surname', 'id_number', 'birth_day', 'birth_place', 'gender', 'mother_name', 'father_name', //
      'phone', 'phone2', 'marital_status', 'education', 'blood_type', 'height', 'weight', 'shoe_size',
    ],
    ['registered_city', 'registered_district', 'city', 'district', 'neighborhood', 'address', 'email'],
    [
      'title_id', 'working_status', 'language', 'referral_source_id', 'bank_name', 'bank_branch_code', //
      'bank_account_number', 'iban', 'description',
    ],
    [
      'available_monday', 'available_tuesday', 'available_wednesday', 'available_thursday', //
      'available_friday', 'available_saturday', 'available_sunday',
    ],
  ];

  static const _days = [
    ('monday', 'Pazartesi'),
    ('tuesday', 'Salı'),
    ('wednesday', 'Çarşamba'),
    ('thursday', 'Perşembe'),
    ('friday', 'Cuma'),
    ('saturday', 'Cumartesi'),
    ('sunday', 'Pazar'),
  ];

  final _formKey = GlobalKey<FormState>();
  final _scroll = ScrollController();
  late final Map<String, GlobalKey> _keys = {
    for (final list in _stepFields)
      for (final k in list) k: GlobalKey(debugLabel: k),
  };

  // Metin alanları
  final _name = TextEditingController();
  final _surname = TextEditingController();
  final _idNumber = TextEditingController();
  final _birthPlace = TextEditingController();
  final _motherName = TextEditingController();
  final _fatherName = TextEditingController();
  final _phone = TextEditingController();
  final _phone2 = TextEditingController();
  final _height = TextEditingController();
  final _weight = TextEditingController();
  final _shoeSize = TextEditingController();
  final _neighborhood = TextEditingController();
  final _address = TextEditingController();
  final _email = TextEditingController();
  final _bankName = TextEditingController();
  final _bankBranch = TextEditingController();
  final _bankAccount = TextEditingController();
  final _iban = TextEditingController();
  final _description = TextEditingController();

  List<TextEditingController> get _controllers => [
        _name, _surname, _idNumber, _birthPlace, _motherName, _fatherName, _phone, _phone2, _height, //
        _weight, _shoeSize, _neighborhood, _address, _email, _bankName, _bankBranch, _bankAccount, _iban, _description,
      ];

  // Seçimler
  DateTime? _birthDay;
  int? _gender;
  int? _maritalStatus;
  int? _education;
  int? _bloodType;
  int? _registeredCity;
  int? _registeredDistrict;
  int? _city;
  int? _district;
  int? _titleId;
  int? _workingStatus;
  int? _language;
  int? _referralSource;
  final Set<String> _available = {};

  int _step = 0;
  bool _submitting = false;
  bool _prefilled = false;
  bool _fromPrevious = false;
  String? _topError;
  Map<String, String> _serverErrors = {};

  static final DateTime _firstBirthDate = DateTime(1950);
  DateTime get _lastBirthDate {
    final now = DateTime.now();
    return DateTime(now.year - 16, now.month, now.day);
  }

  @override
  void dispose() {
    for (final c in _controllers) {
      c.dispose();
    }
    _scroll.dispose();
    super.dispose();
  }

  // ------------------------------------------------------------ ön doldurma

  /// DOĞRULANMADI: `GET /api/application/me` alan adlarının başvuru gönderimiyle
  /// aynı olduğu varsayılır (eski uygulamadaki model böyle okuyordu).
  void _prefill(Json? j, ApplicationFormOptions o) {
    if (j == null) return;
    void text(TextEditingController c, String key) {
      final v = asStringOrNull(j[key]);
      if (v != null) c.text = v.trim();
    }

    int? pick(String key, List<Option<int>> list) {
      final id = asIntOrNull(j[key]);
      return (id != null && list.any((x) => x.value == id)) ? id : null;
    }

    void number(TextEditingController c, String key) {
      final n = asIntOrNull(j[key]);
      if (n != null && n > 0) c.text = '$n';
    }

    String phone(Object? v) => TrPhoneInputFormatter.format(TrPhoneInputFormatter.digits(asString(v)));

    text(_name, 'name');
    text(_surname, 'surname');
    text(_idNumber, 'id_number');
    text(_birthPlace, 'birth_place');
    text(_motherName, 'mother_name');
    text(_fatherName, 'father_name');
    text(_neighborhood, 'neighborhood');
    text(_address, 'address');
    text(_email, 'email');
    text(_bankName, 'bank_name');
    text(_bankBranch, 'bank_branch_code');
    text(_bankAccount, 'bank_account_number');
    text(_description, 'description');
    _phone.text = phone(j['phone']);
    _phone2.text = phone(j['phone2']);
    final iban = asStringOrNull(j['iban']);
    if (iban != null) {
      _iban.text = IbanInputFormatter().formatEditUpdate(TextEditingValue.empty, TextEditingValue(text: iban)).text;
    }
    number(_height, 'height');
    number(_weight, 'weight');
    number(_shoeSize, 'shoe_size');

    final birth = asDate(j['birth_day']);
    if (birth != null && !birth.isBefore(_firstBirthDate) && !birth.isAfter(_lastBirthDate)) _birthDay = birth;

    _gender = pick('gender', o.genders);
    _maritalStatus = pick('marital_status', o.maritalStatuses);
    _education = pick('education', o.educationLevels);
    _bloodType = pick('blood_type', o.bloodTypes);
    _registeredCity = pick('registered_city', o.cities);
    _registeredDistrict = _registeredCity == null ? null : asIntOrNull(j['registered_district']);
    _city = pick('city', o.cities);
    _district = _city == null ? null : asIntOrNull(j['district']);
    _titleId = pick('title_id', o.titles);
    _workingStatus = pick('working_status', o.workingStatuses);
    _language = pick('language', o.languages);
    _referralSource = pick('referral_source_id', o.referralSources);
    for (final (key, _) in _days) {
      if (asBool(j['available_$key'])) _available.add(key);
    }
    _fromPrevious = true;
  }

  // ------------------------------------------------------------ gezinme

  void _goTo(int step) {
    setState(() => _step = step);
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (_scroll.hasClients) {
        _scroll.animateTo(0, duration: const Duration(milliseconds: 300), curve: Curves.easeOut);
      }
    });
  }

  void _ensureVisible(BuildContext ctx) {
    Scrollable.ensureVisible(ctx, duration: const Duration(milliseconds: 300), alignment: 0.15, curve: Curves.easeOut);
  }

  void _clearError(String key) {
    if (_serverErrors.containsKey(key)) setState(() => _serverErrors.remove(key));
  }

  /// Yalnızca aktif adım doğrulanır (form yalnızca aktif adımın alanlarını içerir).
  void _next() {
    if (_submitting) return;
    FocusScope.of(context).unfocus();
    if (_serverErrors.isNotEmpty || _topError != null) {
      setState(() {
        _serverErrors = {};
        _topError = null;
      });
    }
    final invalid = _formKey.currentState?.validateGranularly() ?? const {};
    if (invalid.isNotEmpty) {
      _ensureVisible(invalid.first.context);
      showSnack(context, 'Lütfen işaretli alanları kontrol edin.', type: SnackType.warning);
      return;
    }
    if (_step < _steps.length - 1) {
      _goTo(_step + 1);
    } else {
      _submit();
    }
  }

  void _back() {
    if (_step > 0 && !_submitting) _goTo(_step - 1);
  }

  // ------------------------------------------------------------ gönderim

  Json _toJson() {
    String t(TextEditingController c) => c.text.trim();
    final body = <String, dynamic>{
      'name': t(_name),
      'surname': t(_surname),
      'id_number': t(_idNumber),
      'birth_day': _birthDay == null ? null : Fmt.apiDate(_birthDay!),
      'birth_place': t(_birthPlace),
      'gender': _gender,
      'phone': TrPhoneInputFormatter.digits(_phone.text),
      'title_id': _titleId,
      'working_status': _workingStatus,
      'mother_name': t(_motherName),
      'father_name': t(_fatherName),
      'registered_city': _registeredCity,
      'registered_district': _registeredDistrict,
      'city': _city,
      'district': _district,
      'phone2': TrPhoneInputFormatter.digits(_phone2.text),
    };
    // Yalnızca doluysa gönderilenler.
    void optional(String key, Object? v) {
      if (v == null || (v is String && v.isEmpty)) return;
      body[key] = v;
    }

    optional('email', t(_email));
    optional('referral_source_id', _referralSource);
    optional('marital_status', _maritalStatus);
    optional('address', t(_address));
    optional('neighborhood', t(_neighborhood));
    optional('description', t(_description));
    optional('bank_name', t(_bankName));
    optional('bank_branch_code', t(_bankBranch));
    optional('bank_account_number', t(_bankAccount));
    optional('iban', _iban.text.replaceAll(' ', '').toUpperCase());
    optional('language', _language);
    optional('education', _education);
    optional('height', int.tryParse(t(_height)));
    optional('weight', int.tryParse(t(_weight)));
    optional('blood_type', _bloodType);
    optional('shoe_size', int.tryParse(t(_shoeSize)));
    for (final (key, _) in _days) {
      body['available_$key'] = _available.contains(key);
    }
    return body;
  }

  Future<void> _submit() async {
    setState(() {
      _submitting = true;
      _topError = null;
    });
    try {
      await ref.read(applicationRepositoryProvider).store(_toJson());
      if (!mounted) return;
      await _showSuccessDialog();
      if (!mounted) return;
      await ref.read(sessionProvider.notifier).refreshApproval();
      if (!mounted) return;
      ref.invalidate(completionStatusProvider);
      context.go(AppRoutes.jobs);
    } on ApiException catch (e) {
      if (!mounted) return;
      _applyServerErrors(e);
      showSnack(context, e, type: SnackType.error);
    } finally {
      if (mounted) setState(() => _submitting = false);
    }
  }

  /// 422 alan hatalarını alanlara dağıtır ve ilk hatalı alanın adımına döner.
  void _applyServerErrors(ApiException e) {
    final errors = <String, String>{
      for (final entry in e.fieldErrors.entries)
        if (entry.value.isNotEmpty) entry.key: entry.value.first,
    };
    int? targetStep;
    String? firstKey;
    for (var s = 0; s < _stepFields.length && targetStep == null; s++) {
      for (final k in _stepFields[s]) {
        if (errors.containsKey(k)) {
          targetStep = s;
          firstKey = k;
          break;
        }
      }
    }
    setState(() {
      _serverErrors = errors;
      _topError = e.message;
      if (targetStep != null) _step = targetStep;
    });
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted) return;
      // Seçim alanlarının sunucu hatası doğrulayıcı üzerinden görünür.
      _formKey.currentState?.validate();
      final ctx = firstKey == null ? null : _keys[firstKey]?.currentContext;
      if (ctx != null) {
        _ensureVisible(ctx);
      } else if (_scroll.hasClients) {
        _scroll.animateTo(0, duration: const Duration(milliseconds: 300), curve: Curves.easeOut);
      }
    });
  }

  Future<void> _showSuccessDialog() {
    return showDialog<void>(
      context: context,
      barrierDismissible: false,
      builder: (ctx) => PopScope(
        canPop: false,
        child: Dialog(
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 420),
            child: Padding(
              padding: const EdgeInsets.fromLTRB(24, 28, 24, 24),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Center(
                    child: Container(
                      padding: const EdgeInsets.all(16),
                      decoration: BoxDecoration(color: AppColors.success.withValues(alpha: 0.12), shape: BoxShape.circle),
                      child: const Icon(Icons.check_circle_rounded, size: 56, color: AppColors.success),
                    ),
                  ),
                  const SizedBox(height: 16),
                  const Text(
                    'Başvurunuz alındı',
                    textAlign: TextAlign.center,
                    style: TextStyle(fontSize: 20, fontWeight: FontWeight.w800),
                  ),
                  const SizedBox(height: 8),
                  Text(
                    'Başvurunuz başarıyla alınmıştır. En kısa sürede sizinle iletişime geçeceğiz.',
                    textAlign: TextAlign.center,
                    style: TextStyle(color: ctx.palette.textMuted, height: 1.4),
                  ),
                  const SizedBox(height: 24),
                  PrimaryButton(label: 'Tamam', onPressed: () => Navigator.of(ctx).pop()),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }

  // ------------------------------------------------------------ alan yardımcıları

  Widget _keyed(String key, Widget child) => KeyedSubtree(key: _keys[key], child: child);

  Widget _text(
    String key,
    String label,
    TextEditingController controller, {
    bool required = false,
    IconData? icon,
    String? hint,
    TextInputType? keyboardType,
    List<TextInputFormatter>? formatters,
    String? Function(String?)? validator,
    int maxLines = 1,
    int? maxLength,
    String? prefixText,
    TextCapitalization capitalization = TextCapitalization.none,
  }) {
    return _keyed(
      key,
      AppTextField(
        label: label,
        controller: controller,
        required: required,
        icon: icon,
        hint: hint,
        keyboardType: keyboardType,
        inputFormatters: formatters,
        validator: validator ?? (required ? V.required(label) : null),
        maxLines: maxLines,
        maxLength: maxLength,
        prefixText: prefixText,
        textCapitalization: capitalization,
        textInputAction: maxLines > 1 ? TextInputAction.newline : TextInputAction.next,
        errorText: _serverErrors[key],
        onChanged: (_) => _clearError(key),
      ),
    );
  }

  /// Not: AppSelectField `errorText`'i açılır alanın kendi hatası ezdiği için
  /// sunucu hatası doğrulayıcıdan döndürülür.
  Widget _select(
    String key,
    String label,
    int? value,
    List<Option<int>> options,
    void Function(int?) apply, {
    bool required = false,
    IconData? icon,
  }) {
    return _keyed(
      key,
      AppSelectField<int>(
        label: label,
        value: value,
        options: options,
        required: required,
        icon: icon,
        onChanged: (v) => setState(() {
          _serverErrors.remove(key);
          apply(v);
        }),
        validator: (v) => _serverErrors[key] ?? ((required && v == null) ? '$label seçiniz' : null),
      ),
    );
  }

  Widget _districtField(String key, int? cityId, int? value, void Function(int?) apply) {
    final async = cityId == null ? null : ref.watch(applicationDistrictsProvider(cityId));
    final options = (async != null && async.hasValue) ? async.requireValue : const <Option<int>>[];
    final muted = context.palette.textMuted;

    Widget? note;
    if (cityId == null) {
      note = Text('Önce il seçin', style: TextStyle(fontSize: 12, color: muted));
    } else if (async!.isLoading) {
      note = Row(
        children: [
          const SizedBox(width: 12, height: 12, child: CircularProgressIndicator(strokeWidth: 2)),
          const SizedBox(width: 8),
          Text('İlçeler yükleniyor…', style: TextStyle(fontSize: 12, color: muted)),
        ],
      );
    } else if (async.hasError) {
      note = Row(
        children: [
          const Icon(Icons.error_outline_rounded, size: 16, color: AppColors.error),
          const SizedBox(width: 6),
          Expanded(
            child: Text(
              'İlçeler yüklenemedi: ${ErrorState.messageOf(async.error!)}',
              style: const TextStyle(fontSize: 12, color: AppColors.error),
            ),
          ),
          TextButton(
            style: TextButton.styleFrom(minimumSize: const Size(0, 32), tapTargetSize: MaterialTapTargetSize.shrinkWrap),
            onPressed: () => ref.invalidate(applicationDistrictsProvider(cityId)),
            child: const Text('Tekrar dene'),
          ),
        ],
      );
    }

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        _select(key, 'İlçe', value, options, apply, required: true, icon: Icons.map_outlined),
        if (note != null)
          Transform.translate(
            offset: const Offset(0, -8),
            child: Padding(padding: const EdgeInsets.only(left: 4, bottom: 6), child: note),
          ),
      ],
    );
  }

  static String? Function(String?) _range(int min, int max) => (v) {
        final s = (v ?? '').trim();
        if (s.isEmpty) return null;
        final n = int.tryParse(s);
        return (n == null || n < min || n > max) ? '$min–$max arası' : null;
      };

  static final _digits = FilteringTextInputFormatter.digitsOnly;

  // ------------------------------------------------------------ adımlar

  List<Widget> _personalStep(ApplicationFormOptions o) => [
        FormSection(
          title: 'Kimlik Bilgileri',
          icon: Icons.badge_outlined,
          children: [
            ResponsivePair(
              first: _text('name', 'Ad', _name,
                  required: true, icon: Icons.person_outline_rounded, hint: 'Adınızı girin', capitalization: TextCapitalization.words),
              second: _text('surname', 'Soyad', _surname,
                  required: true, icon: Icons.person_outline_rounded, hint: 'Soyadınızı girin', capitalization: TextCapitalization.words),
            ),
            ResponsivePair(
              first: _text(
                'id_number',
                'T.C. Kimlik No',
                _idNumber,
                required: true,
                icon: Icons.badge_outlined,
                hint: '11 haneli T.C. Kimlik No',
                keyboardType: TextInputType.number,
                formatters: [_digits, LengthLimitingTextInputFormatter(11)],
                validator: V.tcKimlik,
              ),
              second: _keyed(
                'birth_day',
                AppDateField(
                  label: 'Doğum Tarihi',
                  value: _birthDay,
                  required: true,
                  firstDate: _firstBirthDate,
                  lastDate: _lastBirthDate,
                  initialDate: DateTime(1990),
                  errorText: _serverErrors['birth_day'],
                  onChanged: (d) => setState(() {
                    _serverErrors.remove('birth_day');
                    _birthDay = d;
                  }),
                ),
              ),
            ),
            ResponsivePair(
              first: _text('birth_place', 'Doğum Yeri', _birthPlace,
                  required: true, icon: Icons.location_on_outlined, hint: 'Şehir', capitalization: TextCapitalization.words),
              second: _select('gender', 'Cinsiyet', _gender, o.genders, (v) => _gender = v,
                  required: true, icon: Icons.wc_outlined),
            ),
          ],
        ),
        FormSection(
          title: 'Aile ve İletişim',
          icon: Icons.contact_phone_outlined,
          children: [
            ResponsivePair(
              first: _text('mother_name', 'Anne Adı', _motherName,
                  required: true, icon: Icons.person_outline_rounded, capitalization: TextCapitalization.words),
              second: _text('father_name', 'Baba Adı', _fatherName,
                  required: true, icon: Icons.person_outline_rounded, capitalization: TextCapitalization.words),
            ),
            ResponsivePair(
              first: _text(
                'phone',
                'Telefon',
                _phone,
                required: true,
                icon: Icons.phone_outlined,
                prefixText: '+90 ',
                hint: '5XX XXX XX XX',
                keyboardType: TextInputType.phone,
                formatters: [TrPhoneInputFormatter()],
                validator: V.trMobile,
              ),
              second: _text(
                'phone2',
                'İkinci Telefon',
                _phone2,
                required: true,
                icon: Icons.phone_outlined,
                prefixText: '+90 ',
                hint: '5XX XXX XX XX',
                keyboardType: TextInputType.phone,
                formatters: [TrPhoneInputFormatter()],
                validator: V.trMobile,
              ),
            ),
          ],
        ),
        FormSection(
          title: 'Diğer Bilgiler',
          subtitle: 'İsteğe bağlı',
          icon: Icons.tune_rounded,
          children: [
            ResponsivePair(
              first: _select('marital_status', 'Medeni Durum', _maritalStatus, o.maritalStatuses, (v) => _maritalStatus = v,
                  icon: Icons.favorite_outline_rounded),
              second: _select('education', 'Eğitim Durumu', _education, o.educationLevels, (v) => _education = v,
                  icon: Icons.school_outlined),
            ),
            _select('blood_type', 'Kan Grubu', _bloodType, o.bloodTypes, (v) => _bloodType = v,
                icon: Icons.water_drop_outlined),
            Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Expanded(
                  child: _text('height', 'Boy (cm)', _height,
                      hint: '170',
                      keyboardType: TextInputType.number,
                      formatters: [_digits, LengthLimitingTextInputFormatter(3)],
                      validator: _range(140, 220)),
                ),
                const SizedBox(width: 10),
                Expanded(
                  child: _text('weight', 'Kilo (kg)', _weight,
                      hint: '70',
                      keyboardType: TextInputType.number,
                      formatters: [_digits, LengthLimitingTextInputFormatter(3)],
                      validator: _range(40, 160)),
                ),
                const SizedBox(width: 10),
                Expanded(
                  child: _text('shoe_size', 'Ayakkabı No', _shoeSize,
                      hint: '42',
                      keyboardType: TextInputType.number,
                      formatters: [_digits, LengthLimitingTextInputFormatter(2)],
                      validator: _range(35, 51)),
                ),
              ],
            ),
          ],
        ),
      ];

  List<Widget> _addressStep(ApplicationFormOptions o) => [
        FormSection(
          title: 'Nüfusa Kayıtlı Olduğu Yer',
          icon: Icons.description_outlined,
          children: [
            ResponsivePair(
              first: _select('registered_city', 'İl', _registeredCity, o.cities, (v) {
                if (v != _registeredCity) {
                  _registeredDistrict = null;
                  _serverErrors.remove('registered_district');
                }
                _registeredCity = v;
              }, required: true, icon: Icons.location_city_outlined),
              second: _districtField('registered_district', _registeredCity, _registeredDistrict, (v) => _registeredDistrict = v),
            ),
          ],
        ),
        FormSection(
          title: 'İkamet Adresi',
          icon: Icons.home_outlined,
          children: [
            ResponsivePair(
              first: _select('city', 'İl', _city, o.cities, (v) {
                if (v != _city) {
                  _district = null;
                  _serverErrors.remove('district');
                }
                _city = v;
              }, required: true, icon: Icons.location_city_outlined),
              second: _districtField('district', _city, _district, (v) => _district = v),
            ),
            _text('neighborhood', 'Mahalle', _neighborhood, hint: 'Mahalle adı', icon: Icons.signpost_outlined),
            _text('address', 'Açık Adres', _address,
                hint: 'Detaylı adres bilgisi', icon: Icons.pin_drop_outlined, maxLines: 3, maxLength: 500),
          ],
        ),
        FormSection(
          title: 'İletişim',
          icon: Icons.contact_mail_outlined,
          children: [
            _text('email', 'E-posta', _email,
                required: true,
                icon: Icons.email_outlined,
                hint: 'ornek@eposta.com',
                keyboardType: TextInputType.emailAddress,
                validator: V.email),
          ],
        ),
      ];

  List<Widget> _workStep(ApplicationFormOptions o) => [
        FormSection(
          title: 'Pozisyon',
          icon: Icons.work_outline_rounded,
          children: [
            ResponsivePair(
              first: _select('title_id', 'Başvurulan Pozisyon', _titleId, o.titles, (v) => _titleId = v,
                  required: true, icon: Icons.work_outline_rounded),
              second: _select('working_status', 'Çalışma Durumu', _workingStatus, o.workingStatuses,
                  (v) => _workingStatus = v,
                  required: true, icon: Icons.work_history_outlined),
            ),
            ResponsivePair(
              first: _select('language', 'Yabancı Dil', _language, o.languages, (v) => _language = v,
                  icon: Icons.language_outlined),
              second: _select('referral_source_id', 'Bizi Nereden Duydunuz?', _referralSource, o.referralSources,
                  (v) => _referralSource = v,
                  icon: Icons.campaign_outlined),
            ),
          ],
        ),
        FormSection(
          title: 'Banka Bilgileri',
          subtitle: 'İsteğe bağlı',
          icon: Icons.account_balance_outlined,
          children: [
            _text('bank_name', 'Banka Adı', _bankName,
                hint: 'Örn: Ziraat Bankası', icon: Icons.account_balance_outlined, capitalization: TextCapitalization.words),
            ResponsivePair(
              first: _text('bank_branch_code', 'Şube Kodu', _bankBranch,
                  hint: 'XXXX', icon: Icons.tag_outlined, keyboardType: TextInputType.number, formatters: [_digits]),
              second: _text('bank_account_number', 'Hesap No', _bankAccount,
                  hint: 'XXXXXXXX', icon: Icons.tag_outlined, keyboardType: TextInputType.number, formatters: [_digits]),
            ),
            _text('iban', 'IBAN', _iban,
                hint: 'TR00 0000 0000 0000 0000 0000 00',
                icon: Icons.credit_card_outlined,
                capitalization: TextCapitalization.characters,
                formatters: [IbanInputFormatter()],
                validator: (v) => V.iban(v)),
          ],
        ),
        FormSection(
          title: 'Ek Bilgiler',
          icon: Icons.notes_outlined,
          children: [
            _text('description', 'Açıklama (İsteğe bağlı)', _description,
                hint: 'Eklemek istediğiniz notları yazabilirsiniz', maxLines: 4, maxLength: 1000),
          ],
        ),
      ];

  List<Widget> _availabilityStep() => [
        FormSection(
          title: 'Hangi günler çalışabilirsiniz?',
          subtitle: 'Müsait olduğunuz günleri seçin (isteğe bağlı)',
          icon: Icons.schedule_outlined,
          trailing: TextButton(
            onPressed: () => setState(() {
              if (_available.length == _days.length) {
                _available.clear();
              } else {
                _available.addAll(_days.map((d) => d.$1));
              }
            }),
            child: Text(_available.length == _days.length ? 'Temizle' : 'Tümünü seç'),
          ),
          children: [
            LayoutBuilder(
              builder: (context, c) {
                final cols = c.maxWidth >= 520 ? 2 : 1;
                final w = (c.maxWidth - 12 * (cols - 1)) / cols;
                return Wrap(
                  spacing: 12,
                  children: [
                    for (final (key, label) in _days)
                      SizedBox(
                        width: w,
                        child: KeyedSubtree(
                          key: _keys['available_$key'],
                          child: DayTile(
                            label: label,
                            selected: _available.contains(key),
                            error: _serverErrors['available_$key'],
                            onTap: () => setState(() {
                              _serverErrors.remove('available_$key');
                              _available.contains(key) ? _available.remove(key) : _available.add(key);
                            }),
                          ),
                        ),
                      ),
                  ],
                );
              },
            ),
            const SizedBox(height: 4),
            Text(
              _available.isEmpty ? 'Henüz gün seçmediniz.' : '${_available.length} gün seçildi.',
              style: TextStyle(fontSize: 12, color: context.palette.textMuted),
            ),
          ],
        ),
      ];

  // ------------------------------------------------------------ yerleşim

  @override
  Widget build(BuildContext context) {
    final optionsAsync = ref.watch(applicationFormOptionsProvider);
    final meAsync = ref.watch(myApplicationProvider);

    if (!optionsAsync.hasValue) {
      return AppPage(
        title: 'İş Başvurusu',
        subtitle: 'Başvuru formu',
        actions: _closeAction(context),
        children: [
          if (optionsAsync.hasError && !optionsAsync.isLoading)
            ErrorState(error: optionsAsync.error!, onRetry: () => ref.invalidate(applicationFormOptionsProvider))
          else
            const LoadingView(message: 'Form hazırlanıyor…'),
        ],
      );
    }
    if (meAsync.isLoading && !meAsync.hasValue) {
      return AppPage(
        title: 'İş Başvurusu',
        subtitle: 'Başvuru formu',
        actions: _closeAction(context),
        children: const [LoadingView(message: 'Form hazırlanıyor…')],
      );
    }

    final options = optionsAsync.requireValue;
    if (!_prefilled) {
      _prefilled = true;
      _prefill(meAsync.hasValue ? meAsync.requireValue : null, options);
    }

    final wide = context.isWide;
    final info = _steps[_step];
    final maxWidth = wide ? Breakpoints.list : Breakpoints.content;

    final form = Form(
      key: _formKey,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          if (_topError != null)
            Padding(
              padding: const EdgeInsets.only(bottom: 16),
              child: InfoBanner(color: AppColors.error, icon: Icons.error_outline_rounded, message: _topError!),
            ),
          if (_fromPrevious && _step == 0)
            const Padding(
              padding: EdgeInsets.only(bottom: 16),
              child: InfoBanner(
                icon: Icons.history_rounded,
                message: 'Önceki başvurunuzdaki bilgiler forma getirildi. Lütfen kontrol edip gerekirse güncelleyin.',
              ),
            ),
          ...switch (_step) {
            0 => _personalStep(options),
            1 => _addressStep(options),
            2 => _workStep(options),
            _ => _availabilityStep(),
          },
        ],
      ),
    );

    return AppPage(
      title: 'İş Başvurusu',
      subtitle: 'Adım ${_step + 1}/${_steps.length} · ${info.title}',
      actions: _closeAction(context),
      maxWidth: maxWidth,
      scrollController: _scroll,
      bottomBar: _BottomBar(
        maxWidth: maxWidth,
        step: _step,
        isLast: _step == _steps.length - 1,
        submitting: _submitting,
        onBack: _back,
        onNext: _next,
      ),
      children: [
        if (wide)
          Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              SizedBox(
                width: 260,
                child: VerticalStepList(
                  steps: _steps,
                  current: _step,
                  onTap: (i) {
                    if (i < _step && !_submitting) _goTo(i);
                  },
                ),
              ),
              const SizedBox(width: 24),
              Expanded(child: form),
            ],
          )
        else ...[
          StepProgressBar(total: _steps.length, current: _step, info: info),
          const SizedBox(height: 16),
          form,
        ],
      ],
    );
  }

  List<Widget> _closeAction(BuildContext context) => GoRouter.of(context).canPop()
      ? const []
      : [HeaderIconButton(icon: Icons.close_rounded, tooltip: 'Kapat', onPressed: () => context.go(AppRoutes.jobs))];
}

class _BottomBar extends StatelessWidget {
  const _BottomBar({
    required this.maxWidth,
    required this.step,
    required this.isLast,
    required this.submitting,
    required this.onBack,
    required this.onNext,
  });

  final double maxWidth;
  final int step;
  final bool isLast;
  final bool submitting;
  final VoidCallback onBack;
  final VoidCallback onNext;

  @override
  Widget build(BuildContext context) {
    final p = context.palette;
    return DecoratedBox(
      decoration: BoxDecoration(
        color: p.card,
        border: Border(top: BorderSide(color: p.border)),
        boxShadow: [BoxShadow(color: p.shadow, blurRadius: 10, offset: const Offset(0, -2))],
      ),
      child: SafeArea(
        top: false,
        child: Padding(
          padding: const EdgeInsets.fromLTRB(16, 12, 16, 12),
          child: Center(
            heightFactor: 1,
            child: ConstrainedBox(
              constraints: BoxConstraints(maxWidth: maxWidth),
              child: Row(
                children: [
                  if (step > 0) ...[
                    Expanded(
                      child: SecondaryButton(
                        label: 'Geri',
                        icon: Icons.arrow_back_rounded,
                        onPressed: submitting ? null : onBack,
                      ),
                    ),
                    const SizedBox(width: 12),
                  ],
                  Expanded(
                    flex: step > 0 ? 2 : 1,
                    child: PrimaryButton(
                      label: isLast ? 'Başvur' : 'Devam',
                      icon: isLast ? Icons.send_rounded : Icons.arrow_forward_rounded,
                      loading: submitting,
                      onPressed: onNext,
                    ),
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}
