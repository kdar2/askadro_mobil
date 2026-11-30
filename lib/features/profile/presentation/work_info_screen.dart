import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/network/api_exception.dart';
import '../../../core/session/edit_permissions.dart';
import '../../../core/theme/app_colors.dart';
import '../../../core/theme/app_theme.dart';
import '../../../core/utils/formatters.dart';
import '../../../core/utils/validators.dart';
import '../../../core/widgets/widgets.dart';
import '../data/profile_models.dart';
import '../providers/profile_providers.dart';
import 'widgets/form_support.dart';

/// Banka bilgileri ve müsait günler (eski uygulamada "İş Bilgilerim").
///
/// Düzenleme izni her GET yanıtındaki `can_edit` alanından gelir; görüntüleme
/// izni `can_view_bank_info` / `can_view_availability`.
class WorkInfoScreen extends ConsumerStatefulWidget {
  const WorkInfoScreen({super.key});

  @override
  ConsumerState<WorkInfoScreen> createState() => _WorkInfoScreenState();
}

class _WorkInfoScreenState extends ConsumerState<WorkInfoScreen> {
  final _formKey = GlobalKey<FormState>();

  // Banka
  bool _bankReady = false;
  bool _manualBank = false;
  final _bankName = TextEditingController();
  final _branch = TextEditingController();
  final _account = TextEditingController();
  final _iban = TextEditingController();
  Map<String, String> _bankInitial = const {};

  // Müsaitlik
  bool _availReady = false;
  Map<String, bool> _days = {};
  Map<String, bool> _daysInitial = {};

  bool _saving = false;
  Map<String, String> _fieldErrors = {};

  @override
  void dispose() {
    for (final c in [_bankName, _branch, _account, _iban]) {
      c.dispose();
    }
    super.dispose();
  }

  static String _formatIban(String raw) =>
      IbanInputFormatter().formatEditUpdate(TextEditingValue.empty, TextEditingValue(text: raw)).text;

  void _initBank(BankInfo b, List<String> banks) {
    _bankName.text = b.bankName;
    _branch.text = b.branchCode;
    _account.text = b.accountNumber;
    _iban.text = _formatIban(b.iban);
    _bankInitial = _bankValues();
    _manualBank = banks.isEmpty;
    _bankReady = true;
  }

  void _initAvail(Availability a) {
    _days = Map.of(a.days);
    _daysInitial = Map.of(a.days);
    _availReady = true;
  }

  Map<String, String> _bankValues() => {
        'bank_name': _bankName.text.trim(),
        'bank_branch_code': _branch.text.trim(),
        'bank_account_number': _account.text.trim(),
        'iban': _iban.text.replaceAll(' ', '').toUpperCase(),
      };

  bool get _bankDirty {
    if (!_bankReady) return false;
    final now = _bankValues();
    return now.entries.any((e) => _bankInitial[e.key] != e.value);
  }

  bool get _availDirty => _availReady && Availability.keys.any((k) => (_days[k] ?? false) != (_daysInitial[k] ?? false));

  void _touched(String key) => setState(() => _fieldErrors.remove(key));

  Future<void> _save({required bool canEditBank, required bool canEditAvail}) async {
    FocusScope.of(context).unfocus();
    if (!(_formKey.currentState?.validate() ?? true)) {
      showSnack(context, 'Lütfen işaretli alanları düzeltin.', type: SnackType.warning);
      return;
    }
    final saveBank = canEditBank && _bankDirty;
    final saveAvail = canEditAvail && _availDirty;
    if (!saveBank && !saveAvail) {
      showSnack(context, 'Kaydedilecek bir değişiklik yok.');
      return;
    }
    final repo = ref.read(profileRepositoryProvider);
    final container = ProviderScope.containerOf(context, listen: false);
    final bank = _bankValues();
    final days = Map.of(_days);
    setState(() {
      _saving = true;
      _fieldErrors = {};
    });

    final failures = <String>[];
    final errs = <String, String>{};
    final multi = saveBank && saveAvail;

    Future<void> run(String label, Future<void> Function() f, VoidCallback onOk) async {
      try {
        await f();
        onOk();
      } catch (e) {
        failures.add(multi ? saveErrorMessage(e, section: label) : saveErrorMessage(e));
        if (e is ApiException) {
          e.fieldErrors.forEach((k, v) {
            if (v.isNotEmpty) errs[k] = v.first;
          });
        }
      }
    }

    await Future.wait([
      if (saveBank)
        run(
          'Banka bilgileri',
          // Boş alan null gider ("" backend'de 422). Banka adı ADIYLA gönderilir.
          () => repo.saveBankInfo({for (final e in bank.entries) e.key: e.value.isEmpty ? null : e.value}),
          () => _bankInitial = bank,
        ),
      if (saveAvail) run('Müsait günler', () => repo.saveAvailability(days), () => _daysInitial = days),
    ]);
    if (failures.length < (saveBank ? 1 : 0) + (saveAvail ? 1 : 0)) {
      container.invalidate(profileCompletionProvider);
    }
    if (!mounted) return;
    setState(() {
      _saving = false;
      _fieldErrors = errs;
    });
    if (failures.isEmpty) {
      showSnack(context, 'Bilgileriniz kaydedildi.', type: SnackType.success);
    } else {
      showSnack(context, failures.join('\n'), type: SnackType.error);
    }
  }

  @override
  Widget build(BuildContext context) {
    final perms = ref.watch(editPermissionsProvider);
    final p = perms.value ?? EditPermissions.readOnly;
    final viewBank = p.canView('can_view_bank_info');
    final viewAvail = p.canView('can_view_availability');
    final bank = viewBank ? ref.watch(bankInfoProvider) : null;
    final avail = viewAvail ? ref.watch(availabilityProvider) : null;
    final options = ref.watch(profileFormOptionsProvider);

    if (!_bankReady && bank != null && bank.hasValue && options.hasValue) {
      _initBank(bank.requireValue, options.requireValue.banks);
    }
    if (!_availReady && avail != null && avail.hasValue) _initAvail(avail.requireValue);

    final dirty = _bankDirty || _availDirty;
    final h = guardedHeader(context, dirty);

    return UnsavedChangesGuard(
      dirty: dirty,
      child: AppPage(
        title: 'Banka ve Müsaitlik',
        subtitle: 'Ödeme hesabınız ve çalışmaya müsait günleriniz',
        showBack: h.showBack,
        actions: h.actions,
        children: [_body(perms, bank, avail, options)],
      ),
    );
  }

  Widget _body(
    AsyncValue<EditPermissions> perms,
    AsyncValue<BankInfo>? bank,
    AsyncValue<Availability>? avail,
    AsyncValue<ProfileFormOptions> options,
  ) {
    if (!perms.hasValue) return const LoadingView();
    if (bank == null && avail == null) {
      return const EmptyState(
        icon: Icons.lock_outline_rounded,
        title: 'Erişim izniniz yok',
        message: 'Banka ve müsaitlik bilgilerine erişim izniniz bulunmuyor.',
      );
    }
    bool failed(AsyncValue? v) => v == null || (v.hasError && !v.hasValue);
    bool pending(AsyncValue? v) => v != null && !v.hasValue && !v.hasError;
    if (failed(bank) && failed(avail)) {
      return ErrorState(error: (bank?.error ?? avail?.error)!, onRetry: _retryAll);
    }
    if (pending(bank) || pending(avail) || (bank != null && bank.hasValue && !_bankReady)) return const LoadingView();

    final canEditBank = bank?.value?.canEdit ?? false;
    final canEditAvail = avail?.value?.canEdit ?? false;
    final banks = options.value?.banks ?? const <String>[];

    final bankCard = bank == null
        ? null
        : (bank.hasError && !bank.hasValue)
            ? _SectionError(title: 'Banka bilgileri yüklenemedi', error: bank.error!, onRetry: () => ref.invalidate(bankInfoProvider))
            : _bankSection(canEditBank, banks);
    final availCard = avail == null
        ? null
        : (avail.hasError && !avail.hasValue)
            ? _SectionError(title: 'Müsait günler yüklenemedi', error: avail.error!, onRetry: () => ref.invalidate(availabilityProvider))
            : _availSection(canEditAvail);

    return Form(
      key: _formKey,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          ?bankCard,
          ?availCard,
          if (canEditBank || canEditAvail)
            PrimaryButton(
              label: 'Kaydet',
              icon: Icons.save_rounded,
              loading: _saving,
              onPressed: (canEditBank && _bankDirty) || (canEditAvail && _availDirty)
                  ? () => _save(canEditBank: canEditBank, canEditAvail: canEditAvail)
                  : null,
            ),
        ],
      ),
    );
  }

  void _retryAll() {
    ref.invalidate(bankInfoProvider);
    ref.invalidate(availabilityProvider);
  }

  Widget _bankSection(bool canEdit, List<String> banks) {
    final name = _bankName.text.trim();
    final useSelect = !_manualBank && banks.isNotEmpty;
    return FormSection(
      title: 'Banka Bilgileri',
      subtitle: 'Ödemeleriniz bu hesaba yapılır',
      icon: Icons.account_balance_rounded,
      children: [
        if (!canEdit) const ReadOnlyNotice(what: 'Banka bilgileriniz'),
        if (useSelect) ...[
          ProfileSelect(
            label: 'Banka',
            value: name.isEmpty ? null : name,
            options: [for (final b in banks) Option(b, b)],
            enabled: canEdit,
            icon: Icons.business_rounded,
            errorText: _fieldErrors['bank_name'],
            fallbackLabel: name,
            onChanged: (x) {
              _bankName.text = x ?? '';
              _touched('bank_name');
            },
          ),
          if (canEdit)
            Align(
              alignment: Alignment.centerLeft,
              child: TextButton.icon(
                onPressed: () => setState(() => _manualBank = true),
                icon: const Icon(Icons.edit_outlined, size: 18),
                label: const Text('Bankam listede yok, elle yazacağım'),
              ),
            ),
        ] else
          AppTextField(
            label: 'Banka Adı',
            controller: _bankName,
            icon: Icons.business_rounded,
            hint: 'Banka adını girin',
            enabled: canEdit,
            errorText: _fieldErrors['bank_name'],
            textCapitalization: TextCapitalization.words,
            onChanged: (_) => _touched('bank_name'),
            suffix: canEdit && banks.isNotEmpty
                ? IconButton(
                    tooltip: 'Listeden seç',
                    icon: const Icon(Icons.list_rounded),
                    onPressed: () => setState(() => _manualBank = false),
                  )
                : null,
          ),
        AppTextField(
          label: 'IBAN',
          controller: _iban,
          icon: Icons.credit_card_rounded,
          hint: 'TR00 0000 0000 0000 0000 0000 00',
          enabled: canEdit,
          keyboardType: TextInputType.visiblePassword,
          textCapitalization: TextCapitalization.characters,
          inputFormatters: [IbanInputFormatter()],
          // Yalnızca banka bilgisi değiştiyse doğrula (sunucudaki eski hatalı
          // IBAN, yalnız müsaitlik kaydını engellemesin).
          validator: canEdit ? (s) => _bankDirty ? V.iban(s) : null : null,
          errorText: _fieldErrors['iban'],
          onChanged: (_) => _touched('iban'),
        ),
        FieldPair(
          first: AppTextField(
            label: 'Şube Kodu',
            controller: _branch,
            icon: Icons.pin_outlined,
            enabled: canEdit,
            keyboardType: TextInputType.number,
            inputFormatters: [FilteringTextInputFormatter.digitsOnly, LengthLimitingTextInputFormatter(10)],
            errorText: _fieldErrors['bank_branch_code'],
            onChanged: (_) => _touched('bank_branch_code'),
          ),
          second: AppTextField(
            label: 'Hesap Numarası',
            controller: _account,
            icon: Icons.numbers_rounded,
            enabled: canEdit,
            keyboardType: TextInputType.number,
            inputFormatters: [FilteringTextInputFormatter.digitsOnly, LengthLimitingTextInputFormatter(20)],
            errorText: _fieldErrors['bank_account_number'],
            onChanged: (_) => _touched('bank_account_number'),
          ),
        ),
      ],
    );
  }

  Widget _availSection(bool canEdit) {
    final count = Availability.keys.where((k) => _days[k] ?? false).length;
    return Padding(
      padding: const EdgeInsets.only(bottom: 16),
      child: AppCard(
        padding: const EdgeInsets.fromLTRB(16, 8, 16, 16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            SectionHeader(
              title: 'Müsait Olduğum Günler',
              subtitle: canEdit ? 'Çalışmaya müsait olduğunuz günleri seçin' : 'Müsait günleriniz',
              icon: Icons.calendar_month_rounded,
              trailing: StatusBadge(
                label: '$count/7',
                color: count > 0 ? AppColors.accent : AppColors.neutral,
                icon: Icons.event_available_rounded,
              ),
            ),
            if (!canEdit) const ReadOnlyNotice(what: 'Müsaitlik bilgileriniz'),
            Row(
              children: [
                for (var i = 0; i < Availability.keys.length; i++)
                  Expanded(
                    child: _DayChip(
                      short: Availability.shortLabels[i],
                      long: Availability.longLabels[i],
                      selected: _days[Availability.keys[i]] ?? false,
                      onTap: canEdit
                          ? () => setState(() => _days[Availability.keys[i]] = !(_days[Availability.keys[i]] ?? false))
                          : null,
                    ),
                  ),
              ],
            ),
          ],
        ),
      ),
    );
  }
}

class _DayChip extends StatelessWidget {
  const _DayChip({required this.short, required this.long, required this.selected, required this.onTap});
  final String short;
  final String long;
  final bool selected;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    final p = context.palette;
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 3),
      child: Semantics(
        button: onTap != null,
        selected: selected,
        label: long,
        child: Tooltip(
          message: long,
          child: Material(
            color: Colors.transparent,
            child: InkWell(
              borderRadius: BorderRadius.circular(AppRadius.md),
              onTap: onTap,
              child: AnimatedContainer(
                duration: const Duration(milliseconds: 200),
                padding: const EdgeInsets.symmetric(vertical: 14),
                decoration: BoxDecoration(
                  color: selected ? AppColors.accent.withValues(alpha: 0.15) : p.background,
                  borderRadius: BorderRadius.circular(AppRadius.md),
                  border: Border.all(
                    color: selected ? AppColors.accent : p.border,
                    width: selected ? 2 : 1,
                  ),
                ),
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Icon(
                      selected ? Icons.check_circle_rounded : Icons.circle_outlined,
                      size: 16,
                      color: selected ? AppColors.accent : p.textDisabled,
                    ),
                    const SizedBox(height: 4),
                    Text(
                      short,
                      style: TextStyle(
                        fontSize: 13,
                        fontWeight: selected ? FontWeight.w700 : FontWeight.w500,
                        color: onTap == null && !selected ? p.textMuted : p.text,
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}

class _SectionError extends StatelessWidget {
  const _SectionError({required this.title, required this.error, required this.onRetry});
  final String title;
  final Object error;
  final VoidCallback onRetry;

  @override
  Widget build(BuildContext context) => Padding(
        padding: const EdgeInsets.only(bottom: 16),
        child: InfoBanner(
          color: AppColors.error,
          icon: Icons.error_outline_rounded,
          title: title,
          message: ErrorState.messageOf(error),
          action: SecondaryButton(label: 'Tekrar Dene', icon: Icons.refresh_rounded, expanded: false, onPressed: onRetry),
        ),
      );
}

