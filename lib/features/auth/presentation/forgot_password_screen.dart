import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:vardiya_app/core/network/api_exception.dart';
import 'package:vardiya_app/core/router/app_routes.dart';
import 'package:vardiya_app/core/theme/app_colors.dart';
import 'package:vardiya_app/core/theme/app_theme.dart';
import 'package:vardiya_app/core/utils/validators.dart';
import 'package:vardiya_app/core/widgets/widgets.dart';

import '../data/password_reset_repository.dart';
import '../providers/login_prefill_provider.dart';
import 'widgets/auth_scaffold.dart';

/// Gerçek 3 adımlı şifre sıfırlama: e-posta → kod → yeni şifre.
class ForgotPasswordScreen extends ConsumerStatefulWidget {
  const ForgotPasswordScreen({super.key});

  @override
  ConsumerState<ForgotPasswordScreen> createState() => _ForgotPasswordScreenState();
}

class _ForgotPasswordScreenState extends ConsumerState<ForgotPasswordScreen> {
  static const _resendSeconds = 60;
  static const _stepLabels = ['E-posta', 'Doğrulama', 'Yeni Şifre'];

  final _formKey = GlobalKey<FormState>();
  final _email = TextEditingController();
  final _code = TextEditingController();
  final _password = TextEditingController();
  final _confirm = TextEditingController();

  int _step = 0;
  bool _loading = false;
  bool _resending = false;
  String? _error;
  String? _info;
  String? _resetToken;
  Map<String, String> _fieldErrors = const {};

  Timer? _timer;
  int _cooldown = 0;

  @override
  void dispose() {
    _timer?.cancel();
    for (final c in [_email, _code, _password, _confirm]) {
      c.dispose();
    }
    super.dispose();
  }

  PasswordResetRepository get _repo => ref.read(passwordResetRepositoryProvider);

  void _startCooldown() {
    _timer?.cancel();
    setState(() => _cooldown = _resendSeconds);
    _timer = Timer.periodic(const Duration(seconds: 1), (t) {
      if (!mounted) return t.cancel();
      setState(() => _cooldown--);
      if (_cooldown <= 0) t.cancel();
    });
  }

  void _clearFieldError(String key) {
    if (_fieldErrors.containsKey(key)) setState(() => _fieldErrors = Map.of(_fieldErrors)..remove(key));
  }

  void _handleError(ApiException e) {
    setState(() {
      _error = e.message;
      _info = null;
      _fieldErrors = {
        for (final k in const ['email', 'code', 'password', 'password_confirmation'])
          if (e.fieldError(k) != null) k: e.fieldError(k)!,
      };
    });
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
      switch (_step) {
        case 0:
          final msg = await _repo.sendCode(_email.text);
          if (!mounted) return;
          _code.clear();
          _startCooldown();
          setState(() {
            _step = 1;
            _info = msg ?? '${_email.text.trim()} adresine bir doğrulama kodu gönderdik.';
          });
        case 1:
          final token = await _repo.checkCode(_email.text, _code.text);
          if (!mounted) return;
          setState(() {
            _resetToken = token;
            _step = 2;
            _info = null;
          });
        case 2:
          await _repo.reset(
            email: _email.text,
            code: _code.text,
            password: _password.text,
            token: _resetToken,
          );
          if (!mounted) return;
          ref.read(loginPrefillProvider.notifier).set(_email.text.trim());
          showSnack(context, 'Şifreniz güncellendi. Yeni şifrenizle giriş yapabilirsiniz.', type: SnackType.success);
          context.go(AppRoutes.login);
      }
    } on ApiException catch (e) {
      if (mounted) _handleError(e);
    } finally {
      if (mounted) setState(() => _loading = false);
    }
  }

  Future<void> _resend() async {
    if (_cooldown > 0 || _resending) return;
    setState(() {
      _resending = true;
      _error = null;
    });
    try {
      final msg = await _repo.sendCode(_email.text);
      if (!mounted) return;
      _startCooldown();
      setState(() => _info = msg ?? 'Yeni bir doğrulama kodu gönderdik.');
    } on ApiException catch (e) {
      if (mounted) _handleError(e);
    } finally {
      if (mounted) setState(() => _resending = false);
    }
  }

  void _back() {
    if (_step == 0) return;
    setState(() {
      _step--;
      _error = null;
      _info = null;
      _fieldErrors = const {};
      if (_step < 2) {
        _password.clear();
        _confirm.clear();
        _resetToken = null;
      }
    });
  }

  @override
  Widget build(BuildContext context) {
    final (button, icon) = switch (_step) {
      0 => ('Kod Gönder', Icons.send_rounded),
      1 => ('Kodu Doğrula', Icons.verified_outlined),
      _ => ('Şifreyi Güncelle', Icons.lock_reset_rounded),
    };

    return AuthScaffold(
      title: 'Şifremi Unuttum',
      subtitle: 'Şifrenizi üç adımda sıfırlayın',
      icon: Icons.lock_reset_rounded,
      children: [
        _StepIndicator(labels: _stepLabels, current: _step),
        const SizedBox(height: 20),
        if (_error != null) FormErrorBox(message: _error!),
        if (_info != null && _error == null)
          Padding(
            padding: const EdgeInsets.only(bottom: 16),
            child: InfoBanner(color: AppColors.success, icon: Icons.mark_email_read_outlined, message: _info!),
          ),
        Form(
          key: _formKey,
          child: KeyedSubtree(
            key: ValueKey(_step),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: switch (_step) {
                0 => _emailStep(),
                1 => _codeStep(),
                _ => _passwordStep(),
              },
            ),
          ),
        ),
        const SizedBox(height: 4),
        PrimaryButton(label: button, icon: icon, loading: _loading, onPressed: _submit),
        if (_step > 0) ...[
          const SizedBox(height: 10),
          SecondaryButton(label: 'Geri', icon: Icons.arrow_back_rounded, onPressed: _loading ? null : _back),
        ],
        const SizedBox(height: 8),
        Center(
          child: TextButton.icon(
            onPressed: () => context.go(AppRoutes.login),
            icon: const Icon(Icons.login_rounded, size: 18),
            label: const Text('Giriş ekranına dön'),
          ),
        ),
      ],
    );
  }

  List<Widget> _emailStep() => [
        Padding(
          padding: const EdgeInsets.only(bottom: 16),
          child: Text(
            'Hesabınıza kayıtlı e-posta adresini girin; size bir doğrulama kodu gönderelim.',
            style: TextStyle(color: context.palette.textMuted, height: 1.4),
          ),
        ),
        AppTextField(
          label: 'E-posta',
          controller: _email,
          icon: Icons.email_outlined,
          required: true,
          hint: 'ornek@eposta.com',
          keyboardType: TextInputType.emailAddress,
          textInputAction: TextInputAction.done,
          autofillHints: const [AutofillHints.email],
          errorText: _fieldErrors['email'],
          onChanged: (_) => _clearFieldError('email'),
          onSubmitted: (_) => _submit(),
          validator: V.email,
        ),
      ];

  List<Widget> _codeStep() => [
        Padding(
          padding: const EdgeInsets.only(bottom: 16),
          child: Text.rich(
            TextSpan(children: [
              TextSpan(text: _email.text.trim(), style: const TextStyle(fontWeight: FontWeight.w700)),
              const TextSpan(text: ' adresine gönderilen doğrulama kodunu girin.'),
            ]),
            style: TextStyle(color: context.palette.textMuted, height: 1.4),
          ),
        ),
        AppTextField(
          label: 'Doğrulama Kodu',
          controller: _code,
          icon: Icons.pin_outlined,
          required: true,
          maxLength: 12,
          keyboardType: TextInputType.visiblePassword,
          textInputAction: TextInputAction.done,
          autofillHints: const [AutofillHints.oneTimeCode],
          errorText: _fieldErrors['code'],
          onChanged: (_) => _clearFieldError('code'),
          onSubmitted: (_) => _submit(),
          validator: V.required('Doğrulama kodu'),
        ),
        Align(
          alignment: Alignment.centerRight,
          child: Padding(
            padding: const EdgeInsets.only(bottom: 8),
            child: TextButton.icon(
              onPressed: (_cooldown > 0 || _resending || _loading) ? null : _resend,
              icon: _resending
                  ? const SizedBox(width: 16, height: 16, child: CircularProgressIndicator(strokeWidth: 2))
                  : const Icon(Icons.refresh_rounded, size: 18),
              label: Text(_cooldown > 0 ? 'Kodu tekrar gönder ($_cooldown sn)' : 'Kodu tekrar gönder'),
            ),
          ),
        ),
      ];

  List<Widget> _passwordStep() => [
        Padding(
          padding: const EdgeInsets.only(bottom: 16),
          child: Text(
            'Hesabınız için yeni bir şifre belirleyin.',
            style: TextStyle(color: context.palette.textMuted, height: 1.4),
          ),
        ),
        AppTextField(
          label: 'Yeni Şifre',
          controller: _password,
          icon: Icons.lock_outline_rounded,
          required: true,
          obscure: true,
          helper: 'En az 6 karakter',
          textInputAction: TextInputAction.next,
          autofillHints: const [AutofillHints.newPassword],
          errorText: _fieldErrors['password'],
          onChanged: (_) => _clearFieldError('password'),
          validator: V.password,
        ),
        AppTextField(
          label: 'Yeni Şifre Tekrar',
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
      ];
}

/// Yatay adım göstergesi: numaralı daireler + bağlantı çizgileri.
class _StepIndicator extends StatelessWidget {
  const _StepIndicator({required this.labels, required this.current});
  final List<String> labels;
  final int current;

  @override
  Widget build(BuildContext context) {
    final primary = Theme.of(context).colorScheme.primary;
    final p = context.palette;
    return Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        for (var i = 0; i < labels.length; i++) ...[
          Expanded(
            child: Column(
              children: [
                Row(
                  children: [
                    Expanded(child: i == 0 ? const SizedBox() : _line(i <= current ? primary : p.border)),
                    _dot(context, i, primary),
                    Expanded(
                      child: i == labels.length - 1 ? const SizedBox() : _line(i < current ? primary : p.border),
                    ),
                  ],
                ),
                const SizedBox(height: 6),
                Text(
                  labels[i],
                  textAlign: TextAlign.center,
                  style: TextStyle(
                    fontSize: 12,
                    fontWeight: i == current ? FontWeight.w700 : FontWeight.w500,
                    color: i <= current ? p.text : p.textMuted,
                  ),
                ),
              ],
            ),
          ),
        ],
      ],
    );
  }

  Widget _line(Color c) => Container(height: 2, color: c);

  Widget _dot(BuildContext context, int i, Color primary) {
    final done = i < current;
    final active = i == current;
    final p = context.palette;
    return AnimatedContainer(
      duration: const Duration(milliseconds: 200),
      width: 32,
      height: 32,
      decoration: BoxDecoration(
        shape: BoxShape.circle,
        color: done || active ? primary : p.card,
        border: Border.all(color: done || active ? primary : p.border, width: 2),
      ),
      alignment: Alignment.center,
      child: done
          ? const Icon(Icons.check_rounded, size: 18, color: Colors.white)
          : Text(
              '${i + 1}',
              style: TextStyle(fontWeight: FontWeight.w700, color: active ? Colors.white : p.textMuted),
            ),
    );
  }
}
