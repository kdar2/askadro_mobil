import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:vardiya_app/core/network/api_exception.dart';
import 'package:vardiya_app/core/providers.dart';
import 'package:vardiya_app/core/router/app_routes.dart';
import 'package:vardiya_app/core/session/session_models.dart';
import 'package:vardiya_app/core/theme/app_theme.dart';
import 'package:vardiya_app/core/widgets/widgets.dart';

import '../providers/login_prefill_provider.dart';
import 'widgets/auth_scaffold.dart';

class LoginScreen extends ConsumerStatefulWidget {
  const LoginScreen({super.key, this.from});

  /// Giriş sonrası dönülecek yol (router `?from=` ile verir).
  final String? from;

  @override
  ConsumerState<LoginScreen> createState() => _LoginScreenState();
}

class _LoginScreenState extends ConsumerState<LoginScreen> {
  final _formKey = GlobalKey<FormState>();
  final _scroll = ScrollController();
  final _identifier = TextEditingController();
  final _password = TextEditingController();

  bool _remember = true;
  bool _loading = false;

  // Ekran her açılışta temiz başlar: eski hata taşınmaz.
  String? _error;
  Map<String, String> _fieldErrors = const {};

  @override
  void initState() {
    super.initState();
    final prefill = ref.read(loginPrefillProvider);
    if (prefill != null && prefill.isNotEmpty) {
      _identifier.text = prefill;
      // Sağlayıcıyı build sırasında değiştirmemek için bir sonraki kareye bırak.
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (mounted) ref.read(loginPrefillProvider.notifier).clear();
      });
    } else {
      _loadLastIdentifier();
    }
  }

  Future<void> _loadLastIdentifier() async {
    String? last;
    try {
      last = await ref.read(secureStoreProvider).lastIdentifier();
    } catch (_) {
      last = null;
    }
    if (!mounted || last == null || last.isEmpty || _identifier.text.isNotEmpty) return;
    setState(() => _identifier.text = last!);
  }

  @override
  void dispose() {
    _scroll.dispose();
    _identifier.dispose();
    _password.dispose();
    super.dispose();
  }

  void _clearFieldError(String key) {
    if (_fieldErrors.containsKey(key)) setState(() => _fieldErrors = Map.of(_fieldErrors)..remove(key));
  }

  Future<void> _submit() async {
    if (_loading) return;
    FocusScope.of(context).unfocus();
    setState(() {
      _error = null;
      _fieldErrors = const {};
    });
    if (!(_formKey.currentState?.validate() ?? false)) return;

    setState(() => _loading = true);
    try {
      await ref.read(sessionProvider.notifier).login(_identifier.text.trim(), _password.text, rememberMe: _remember);
      // Yönlendirmeyi router yapar; ekran hâlâ açıksa elle git.
      if (mounted) context.go(widget.from ?? '/');
    } on ApiException catch (e) {
      if (!mounted) return;
      setState(() {
        _error = e.message;
        _fieldErrors = {
          for (final k in const ['identifier', 'password'])
            if (e.fieldError(k) != null) k: e.fieldError(k)!,
        };
      });
      _scrollToTop();
    } finally {
      if (mounted) setState(() => _loading = false);
    }
  }

  void _scrollToTop() {
    if (_scroll.hasClients) {
      _scroll.animateTo(0, duration: const Duration(milliseconds: 300), curve: Curves.easeOut);
    }
  }

  @override
  Widget build(BuildContext context) {
    // Başarı bildirimi: oturum açıldığı anda (router sayfayı değiştirmeden önce).
    ref.listen<SessionState>(sessionProvider, (prev, next) {
      if (_loading && !(prev?.isAuthenticated ?? false) && next.isAuthenticated) {
        showSnack(context, 'Giriş başarılı. Hoş geldiniz!', type: SnackType.success);
      }
    });

    return AuthScaffold(
      title: 'Giriş Yap',
      subtitle: 'Hesabınıza giriş yapın',
      icon: Icons.login_rounded,
      scrollController: _scroll,
      children: [
        const ReturningWorkerNote(),
        if (_error != null) FormErrorBox(message: _error!),
        AutofillGroup(
          child: Form(
            key: _formKey,
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                AppTextField(
                  label: 'E-posta, Telefon veya T.C. Kimlik No',
                  controller: _identifier,
                  icon: Icons.person_outline_rounded,
                  hint: 'ornek@eposta.com veya 5XX XXX XX XX',
                  keyboardType: TextInputType.emailAddress,
                  textInputAction: TextInputAction.next,
                  autofillHints: const [AutofillHints.username, AutofillHints.email, AutofillHints.telephoneNumber],
                  errorText: _fieldErrors['identifier'],
                  onChanged: (_) => _clearFieldError('identifier'),
                  validator: (v) =>
                      (v ?? '').trim().isEmpty ? 'E-posta, telefon veya T.C. Kimlik No girin' : null,
                ),
                AppTextField(
                  label: 'Şifre',
                  controller: _password,
                  icon: Icons.lock_outline_rounded,
                  obscure: true,
                  textInputAction: TextInputAction.done,
                  autofillHints: const [AutofillHints.password],
                  errorText: _fieldErrors['password'],
                  onChanged: (_) => _clearFieldError('password'),
                  onSubmitted: (_) => _submit(),
                  validator: (v) => (v ?? '').isEmpty ? 'Şifre zorunludur' : null,
                ),
              ],
            ),
          ),
        ),
        Row(
          children: [
            Expanded(
              child: InkWell(
                borderRadius: BorderRadius.circular(AppRadius.sm),
                onTap: () => setState(() => _remember = !_remember),
                child: Row(
                  children: [
                    Checkbox(value: _remember, onChanged: (v) => setState(() => _remember = v ?? false)),
                    const Flexible(child: Text('Beni hatırla')),
                    const SizedBox(width: 4),
                    Tooltip(
                      message: 'İşaretli değilse uygulamayı kapattığınızda oturumunuz sonlanır. Şifreniz cihazda saklanmaz.',
                      child: Icon(Icons.help_outline_rounded, size: 16, color: context.palette.textMuted),
                    ),
                  ],
                ),
              ),
            ),
            TextButton(
              onPressed: _loading ? null : () => context.push(AppRoutes.forgotPassword),
              child: const Text('Şifremi unuttum', style: TextStyle(fontWeight: FontWeight.w600)),
            ),
          ],
        ),
        const SizedBox(height: 12),
        PrimaryButton(label: 'Giriş Yap', icon: Icons.login_rounded, loading: _loading, onPressed: _submit),
        const SizedBox(height: 8),
        AuthLinkRow(
          text: 'Hesabın yok mu?',
          action: 'Kayıt ol',
          onPressed: () => context.go(AppRoutes.register),
        ),
        const SizedBox(height: 4),
        SecondaryButton(
          label: 'Giriş yapmadan ilanlara göz at',
          icon: Icons.work_outline_rounded,
          onPressed: () => context.go(AppRoutes.jobs),
        ),
      ],
    );
  }
}
