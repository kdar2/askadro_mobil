import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../core/network/api_endpoints.dart';
import '../../../core/network/api_exception.dart';
import '../../../core/network/json.dart';
import '../../../core/providers.dart';
import '../../../core/router/app_routes.dart';
import '../../../core/theme/app_colors.dart';
import '../../../core/utils/validators.dart';
import '../../../core/widgets/widgets.dart';

class ChangePasswordScreen extends ConsumerStatefulWidget {
  const ChangePasswordScreen({super.key});

  @override
  ConsumerState<ChangePasswordScreen> createState() => _ChangePasswordScreenState();
}

class _ChangePasswordScreenState extends ConsumerState<ChangePasswordScreen> {
  final _formKey = GlobalKey<FormState>();
  final _current = TextEditingController();
  final _new = TextEditingController();
  final _confirm = TextEditingController();

  bool _busy = false;
  String? _error;
  Map<String, List<String>> _fieldErrors = const {};

  @override
  void dispose() {
    _current.dispose();
    _new.dispose();
    _confirm.dispose();
    super.dispose();
  }

  String? _fe(String k) {
    final l = _fieldErrors[k];
    return (l == null || l.isEmpty) ? null : l.first;
  }

  void _clear(String k) {
    if (_fieldErrors.containsKey(k)) setState(() => _fieldErrors = Map.of(_fieldErrors)..remove(k));
  }

  Future<void> _submit() async {
    FocusScope.of(context).unfocus();
    if (!(_formKey.currentState?.validate() ?? false)) return;
    setState(() {
      _busy = true;
      _error = null;
      _fieldErrors = const {};
    });
    try {
      final body = await ref.read(apiClientProvider).post(Api.changePassword, body: {
        'current_password': _current.text,
        'password': _new.text,
        'password_confirmation': _confirm.text,
      });
      if (!mounted) return;
      final msg = asStringOrNull(asMap(body)['message']) ?? 'Şifreniz değiştirildi.';
      showSnack(context, msg, type: SnackType.success);
      if (context.canPop()) {
        context.pop();
      } else {
        context.go(AppRoutes.settings);
      }
    } on ApiException catch (e) {
      if (!mounted) return;
      setState(() {
        _fieldErrors = e.fieldErrors;
        _error = e.message;
      });
    } catch (_) {
      if (mounted) setState(() => _error = 'Şifre değiştirilemedi. Lütfen tekrar deneyin.');
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    return AppPage(
      title: 'Şifre Değiştir',
      subtitle: 'Güvenliğiniz için şifrenizi düzenli olarak değiştirin',
      maxWidth: 560,
      children: [
        AppCard(
          padding: const EdgeInsets.all(20),
          child: Form(
            key: _formKey,
            child: AutofillGroup(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  AppTextField(
                    label: 'Mevcut şifre',
                    required: true,
                    controller: _current,
                    obscure: true,
                    icon: Icons.lock_outline_rounded,
                    hint: 'Mevcut şifrenizi girin',
                    autofillHints: const [AutofillHints.password],
                    textInputAction: TextInputAction.next,
                    validator: V.required('Mevcut şifre'),
                    errorText: _fe('current_password'),
                    onChanged: (_) => _clear('current_password'),
                  ),
                  AppTextField(
                    label: 'Yeni şifre',
                    required: true,
                    controller: _new,
                    obscure: true,
                    icon: Icons.lock_reset_rounded,
                    hint: 'En az 6 karakter',
                    autofillHints: const [AutofillHints.newPassword],
                    textInputAction: TextInputAction.next,
                    validator: V.password,
                    errorText: _fe('password'),
                    onChanged: (_) => _clear('password'),
                  ),
                  AppTextField(
                    label: 'Yeni şifre (tekrar)',
                    required: true,
                    controller: _confirm,
                    obscure: true,
                    icon: Icons.lock_reset_rounded,
                    hint: 'Yeni şifrenizi tekrar girin',
                    autofillHints: const [AutofillHints.newPassword],
                    textInputAction: TextInputAction.done,
                    validator: V.confirm(() => _new.text),
                    errorText: _fe('password_confirmation'),
                    onChanged: (_) => _clear('password_confirmation'),
                    onSubmitted: (_) => _submit(),
                  ),
                  if (_error != null) ...[
                    InfoBanner(color: AppColors.error, icon: Icons.error_outline_rounded, message: _error!),
                    const SizedBox(height: 14),
                  ],
                  const SizedBox(height: 4),
                  PrimaryButton(label: 'Şifreyi Değiştir', icon: Icons.check_rounded, loading: _busy, onPressed: _submit),
                ],
              ),
            ),
          ),
        ),
      ],
    );
  }
}
