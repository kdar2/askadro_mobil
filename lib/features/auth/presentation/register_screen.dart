import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:url_launcher/url_launcher.dart';
import 'package:vardiya_app/core/config/app_config.dart';
import 'package:vardiya_app/core/network/api_exception.dart';
import 'package:vardiya_app/core/providers.dart';
import 'package:vardiya_app/core/router/app_routes.dart';
import 'package:vardiya_app/core/session/session_models.dart';
import 'package:vardiya_app/core/theme/app_colors.dart';
import 'package:vardiya_app/core/theme/app_theme.dart';
import 'package:vardiya_app/core/utils/formatters.dart';
import 'package:vardiya_app/core/utils/validators.dart';
import 'package:vardiya_app/core/widgets/widgets.dart';

import '../providers/login_prefill_provider.dart';
import 'widgets/auth_scaffold.dart';

class RegisterScreen extends ConsumerStatefulWidget {
  const RegisterScreen({super.key});

  @override
  ConsumerState<RegisterScreen> createState() => _RegisterScreenState();
}

class _RegisterScreenState extends ConsumerState<RegisterScreen> {
  final _formKey = GlobalKey<FormState>();
  final _scroll = ScrollController();
  final _name = TextEditingController();
  final _surname = TextEditingController();
  final _email = TextEditingController();
  final _phone = TextEditingController();
  final _password = TextEditingController();
  final _confirm = TextEditingController();

  bool _consent = false;
  bool _loading = false;
  String? _error;

  /// 422 + `code == 'account_exists'` mesajı.
  String? _accountExists;
  Map<String, String> _fieldErrors = const {};

  static const _serverFields = ['name', 'surname', 'email', 'phone', 'password', 'password_confirmation'];

  @override
  void dispose() {
    for (final c in [_name, _surname, _email, _phone, _password, _confirm]) {
      c.dispose();
    }
    _scroll.dispose();
    super.dispose();
  }

  void _clearFieldError(String key) {
    if (_fieldErrors.containsKey(key)) setState(() => _fieldErrors = Map.of(_fieldErrors)..remove(key));
  }

  Future<void> _submit() async {
    if (_loading) return;
    FocusScope.of(context).unfocus();
    // Önce sunucu kaynaklı hatalar temizlenir, sonra doğrulama yapılır.
    setState(() {
      _error = null;
      _accountExists = null;
      _fieldErrors = const {};
    });
    if (!(_formKey.currentState?.validate() ?? false)) return;

    setState(() => _loading = true);
    try {
      await ref.read(sessionProvider.notifier).register(RegisterRequest(
            name: _name.text,
            surname: _surname.text,
            email: _email.text,
            phone: TrPhoneInputFormatter.digits(_phone.text),
            password: _password.text,
          ));
      // Yönlendirmeyi router yapar; ekran hâlâ açıksa elle git.
      if (mounted) context.go('/');
    } on ApiException catch (e) {
      if (!mounted) return;
      setState(() {
        if (e.code == 'account_exists') {
          _accountExists = e.fieldError('phone') ?? e.message;
        } else {
          _error = e.message;
          _fieldErrors = {
            for (final k in _serverFields)
              if (e.fieldError(k) != null) k: e.fieldError(k)!,
          };
        }
      });
      if (_scroll.hasClients) {
        _scroll.animateTo(0, duration: const Duration(milliseconds: 300), curve: Curves.easeOut);
      }
    } finally {
      if (mounted) setState(() => _loading = false);
    }
  }

  void _goToLogin() {
    ref.read(loginPrefillProvider.notifier).set(TrPhoneInputFormatter.digits(_phone.text));
    context.go(AppRoutes.login);
  }

  void _showConsentText() {
    showAppSheet<void>(
      context,
      title: 'Aydınlatma Metni',
      builder: (ctx) => SingleChildScrollView(
        padding: const EdgeInsets.fromLTRB(20, 0, 20, 24),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Text(
              '6698 sayılı Kişisel Verilerin Korunması Kanunu (KVKK) uyarınca veri sorumlusu '
              '${AppConfig.dataController} olarak sizi bilgilendiririz.\n\n'
              'İşlenen veriler: kimlik (ad, soyad, T.C. kimlik no, doğum bilgileri), iletişim (e-posta, '
              'telefon, adres), finans (banka, IBAN, kazanç ve avans kayıtları), çalışma kayıtları '
              '(başvurular, vardiyalar, giriş-çıkış saatleri), yüklediğiniz belgeler, cihaz bilgileri ve '
              'yalnızca QR ile giriş-çıkış anında alınan konum. Sağlık raporu ve adli sicil kaydı gibi '
              'özel nitelikli veriler yalnızca istihdam süreci ve yasal yükümlülükler için işlenir.\n\n'
              'Amaçlar: hesabınızın oluşturulması ve güvenliği, işe alım, vardiya planlaması, puantaj, '
              'ücret ve avans ödemeleri, SGK bildirimleri gibi yasal yükümlülüklerin yerine getirilmesi '
              've destek taleplerinin yanıtlanması.\n\n'
              'Hukuki sebepler: sözleşmenin kurulması ve ifası, hukuki yükümlülük, meşru menfaat ve '
              'gerekli hâllerde açık rıza (KVKK m. 5 ve 6).\n\n'
              'Aktarım: verileriniz satılmaz ve reklam amacıyla kullanılmaz; yalnızca atandığınız iş '
              'yerine, ödemeler için bankalara, yetkili kamu kurumlarına (ör. SGK) ve barındırma '
              'hizmeti sağlayıcılarımıza gerektiği ölçüde aktarılır.\n\n'
              'Haklarınız (KVKK m. 11): verilerinize erişme, düzeltilmesini veya silinmesini isteme, '
              'itiraz etme ve diğer haklarınız için ${AppConfig.supportEmail} adresine yazabilirsiniz. '
              'Hesabınızı Ayarlar > Hesabı Sil adımından da silebilirsiniz.',
              style: TextStyle(height: 1.5, color: ctx.palette.text),
            ),
            const SizedBox(height: 8),
            Align(
              alignment: Alignment.centerLeft,
              child: TextButton.icon(
                onPressed: () => launchUrl(
                  Uri.parse(AppConfig.privacyPolicyUrl),
                  mode: LaunchMode.externalApplication,
                ),
                icon: const Icon(Icons.open_in_new_rounded, size: 18),
                label: const Text('Gizlilik politikasının tamamı'),
              ),
            ),
            const SizedBox(height: 20),
            PrimaryButton(
              label: 'Okudum, onaylıyorum',
              onPressed: () {
                setState(() => _consent = true);
                Navigator.pop(ctx);
              },
            ),
          ],
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    ref.listen<SessionState>(sessionProvider, (prev, next) {
      if (_loading && !(prev?.isAuthenticated ?? false) && next.isAuthenticated) {
        showSnack(context, 'Kaydınız oluşturuldu', type: SnackType.success);
      }
    });

    final nameRow = [
      AppTextField(
        label: 'Ad',
        controller: _name,
        icon: Icons.person_outline_rounded,
        required: true,
        maxLength: 255,
        textCapitalization: TextCapitalization.words,
        textInputAction: TextInputAction.next,
        autofillHints: const [AutofillHints.givenName],
        errorText: _fieldErrors['name'],
        onChanged: (_) => _clearFieldError('name'),
        validator: V.required('Ad'),
      ),
      AppTextField(
        label: 'Soyad',
        controller: _surname,
        icon: Icons.person_outline_rounded,
        required: true,
        maxLength: 255,
        textCapitalization: TextCapitalization.words,
        textInputAction: TextInputAction.next,
        autofillHints: const [AutofillHints.familyName],
        errorText: _fieldErrors['surname'],
        onChanged: (_) => _clearFieldError('surname'),
        validator: V.required('Soyad'),
      ),
    ];

    return AuthScaffold(
      title: 'Kayıt Ol',
      subtitle: 'Yeni hesap oluşturun',
      icon: Icons.person_add_alt_1_rounded,
      scrollController: _scroll,
      children: [
        const ReturningWorkerNote(),
        if (_accountExists != null)
          Padding(
            padding: const EdgeInsets.only(bottom: 16),
            child: InfoBanner(
              color: AppColors.warning,
              icon: Icons.person_search_rounded,
              title: 'Bu bilgilerle kayıtlı bir hesap var',
              message: _accountExists!,
              action: PrimaryButton(label: 'Giriş Yap', icon: Icons.login_rounded, onPressed: _goToLogin),
            ),
          ),
        if (_error != null) FormErrorBox(message: _error!),
        AutofillGroup(
          child: Form(
            key: _formKey,
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                LayoutBuilder(
                  builder: (context, c) => c.maxWidth >= 340
                      ? Row(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Expanded(child: nameRow[0]),
                            const SizedBox(width: 12),
                            Expanded(child: nameRow[1]),
                          ],
                        )
                      : Column(children: nameRow),
                ),
                AppTextField(
                  label: 'E-posta',
                  controller: _email,
                  icon: Icons.email_outlined,
                  required: true,
                  hint: 'ornek@eposta.com',
                  keyboardType: TextInputType.emailAddress,
                  textInputAction: TextInputAction.next,
                  autofillHints: const [AutofillHints.email],
                  errorText: _fieldErrors['email'],
                  onChanged: (_) => _clearFieldError('email'),
                  validator: V.email,
                ),
                AppTextField(
                  label: 'Cep Telefonu',
                  controller: _phone,
                  icon: Icons.phone_outlined,
                  required: true,
                  prefixText: '+90 ',
                  hint: '5XX XXX XX XX',
                  keyboardType: TextInputType.phone,
                  textInputAction: TextInputAction.next,
                  autofillHints: const [AutofillHints.telephoneNumberNational],
                  inputFormatters: [TrPhoneInputFormatter()],
                  errorText: _fieldErrors['phone'],
                  onChanged: (_) {
                    _clearFieldError('phone');
                    if (_accountExists != null) setState(() => _accountExists = null);
                  },
                  validator: V.trMobile,
                ),
                AppTextField(
                  label: 'Şifre',
                  controller: _password,
                  icon: Icons.lock_outline_rounded,
                  required: true,
                  obscure: true,
                  textInputAction: TextInputAction.next,
                  autofillHints: const [AutofillHints.newPassword],
                  helper: 'En az 6 karakter',
                  errorText: _fieldErrors['password'],
                  onChanged: (_) => _clearFieldError('password'),
                  validator: V.password,
                ),
                AppTextField(
                  label: 'Şifre Tekrar',
                  controller: _confirm,
                  icon: Icons.lock_outline_rounded,
                  required: true,
                  obscure: true,
                  textInputAction: TextInputAction.done,
                  autofillHints: const [AutofillHints.newPassword],
                  errorText: _fieldErrors['password_confirmation'],
                  onChanged: (_) => _clearFieldError('password_confirmation'),
                  onSubmitted: (_) => _submit(),
                  validator: V.confirm(() => _password.text),
                ),
                _ConsentField(
                  value: _consent,
                  onChanged: (v) => setState(() => _consent = v),
                  onOpenText: _showConsentText,
                ),
              ],
            ),
          ),
        ),
        const SizedBox(height: 8),
        PrimaryButton(label: 'Kayıt Ol', icon: Icons.person_add_alt_1_rounded, loading: _loading, onPressed: _submit),
        const SizedBox(height: 8),
        AuthLinkRow(
          text: 'Zaten hesabın var mı?',
          action: 'Giriş yap',
          onPressed: () => context.go(AppRoutes.login),
        ),
      ],
    );
  }
}

/// KVKK / aydınlatma metni onayı (zorunlu).
class _ConsentField extends StatelessWidget {
  const _ConsentField({required this.value, required this.onChanged, required this.onOpenText});
  final bool value;
  final ValueChanged<bool> onChanged;
  final VoidCallback onOpenText;

  @override
  Widget build(BuildContext context) {
    return FormField<bool>(
      initialValue: value,
      validator: (_) => value ? null : 'Devam etmek için aydınlatma metnini onaylamalısınız',
      builder: (state) {
        final hasError = state.hasError && !value;
        return Padding(
          padding: const EdgeInsets.only(bottom: 8),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Checkbox(
                    value: value,
                    isError: hasError,
                    onChanged: (v) {
                      onChanged(v ?? false);
                      state.didChange(v);
                    },
                  ),
                  Expanded(
                    child: Padding(
                      padding: const EdgeInsets.only(top: 12),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          GestureDetector(
                            behavior: HitTestBehavior.opaque,
                            onTap: () {
                              onChanged(!value);
                              state.didChange(!value);
                            },
                            child: const Text(
                              'Kişisel verilerimin işlenmesine ilişkin aydınlatma metnini okudum ve onaylıyorum.',
                              style: TextStyle(fontSize: 13, height: 1.4),
                            ),
                          ),
                          TextButton(
                            style: TextButton.styleFrom(
                              padding: EdgeInsets.zero,
                              minimumSize: const Size(0, 32),
                              tapTargetSize: MaterialTapTargetSize.shrinkWrap,
                            ),
                            onPressed: onOpenText,
                            child: const Text('Aydınlatma metnini görüntüle'),
                          ),
                        ],
                      ),
                    ),
                  ),
                ],
              ),
              if (hasError)
                Padding(
                  padding: const EdgeInsets.only(left: 12),
                  child: Text(state.errorText!, style: const TextStyle(color: AppColors.error, fontSize: 12)),
                ),
            ],
          ),
        );
      },
    );
  }
}
