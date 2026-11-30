import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:image_picker/image_picker.dart';

import '../../../core/network/api_client.dart';
import '../../../core/network/api_exception.dart';
import '../../../core/theme/app_colors.dart';
import '../../../core/theme/app_theme.dart';
import '../../../core/utils/formatters.dart';
import '../../../core/widgets/widgets.dart';
import '../data/advance_models.dart';
import '../data/advance_repository.dart';
import '../providers/advance_providers.dart';

/// Avans talep formunu açar. Başarıyla gönderilirse `true` döner.
Future<bool> showAdvanceRequestSheet(BuildContext context, {bool completingPending = false}) async {
  final r = await showAppSheet<bool>(
    context,
    title: completingPending ? 'Avans Formunu Doldur' : 'Avans Talebi Oluştur',
    builder: (_) => const AdvanceRequestForm(),
  );
  return r ?? false;
}

class AdvanceRequestForm extends ConsumerStatefulWidget {
  const AdvanceRequestForm({super.key});

  @override
  ConsumerState<AdvanceRequestForm> createState() => _AdvanceRequestFormState();
}

class _AdvanceRequestFormState extends ConsumerState<AdvanceRequestForm> {
  static const _maxImageBytes = 2 * 1024 * 1024;

  final _formKey = GlobalKey<FormState>();
  final _amountCtrl = TextEditingController();
  final _reasonCtrl = TextEditingController();
  int _month = DateTime.now().month;

  Uint8List? _imageBytes;
  String _imageName = 'dilekce.jpg';
  String? _imageError;
  bool _picking = false;

  bool _submitting = false;
  String? _generalError;
  Map<String, List<String>> _fieldErrors = const {};

  bool _copied = false;
  Timer? _copiedTimer;

  @override
  void dispose() {
    _amountCtrl.dispose();
    _reasonCtrl.dispose();
    _copiedTimer?.cancel();
    super.dispose();
  }

  String? _serverError(String field) {
    final l = _fieldErrors[field];
    return (l == null || l.isEmpty) ? null : l.first;
  }

  void _clearServerError(String field) {
    if (_fieldErrors.containsKey(field)) {
      setState(() => _fieldErrors = Map.of(_fieldErrors)..remove(field));
    }
  }

  String _money(double v, AdvanceFormInfo info) => info.isTry ? Fmt.money(v) : '${Fmt.number(v)} ${info.currency}';

  String? _validateAmount(String? v, AdvanceFormInfo info) {
    final t = (v ?? '').trim();
    if (t.isEmpty) return 'Tutar zorunludur';
    final n = ThousandsInputFormatter.parse(t);
    if (n == null) return 'Geçerli bir tutar girin';
    if (n <= 0) return "Tutar 0'dan büyük olmalı";
    if (info.maxAmount > 0) {
      if (info.minAmount > 0 && n < info.minAmount) return 'En az ${_money(info.minAmount, info)} talep edebilirsiniz';
      if (n > info.maxAmount) return 'En fazla ${_money(info.maxAmount, info)} talep edebilirsiniz';
    }
    return null;
  }

  String? _validateReason(String? v) {
    final t = (v ?? '').trim();
    if (t.isEmpty) return 'Talep sebebi zorunludur';
    if (t.length < 10) return 'En az 10 karakter girin';
    if (t.length > 500) return 'En fazla 500 karakter girebilirsiniz';
    return null;
  }

  String _petitionText(PetitionProfile p) {
    String or(String v, int dots) => v.trim().isEmpty ? '.' * dots : v.trim();
    final title = or(p.titles.join(', '), 20);
    final name = or(p.fullName, 25);
    final tc = or(p.idNumber, 11);
    final month = Fmt.months[_month - 1];
    final amount = _amountCtrl.text.trim().isEmpty ? '.' * 10 : _amountCtrl.text.trim();
    return 'İşyerinizde $title olarak çalışan $name, $tc T.C. Kimlik numaralı işçinizim. '
        '$month ayı için $amount TL avans kullanmak istiyorum.\n\n'
        'Gereğinin yapılmasını arz ederim.\n\n'
        'Tarih: ${Fmt.date(DateTime.now())}\n'
        'Ad Soyad: $name\n'
        'İmza:';
  }

  Future<void> _copy(String text) async {
    await Clipboard.setData(ClipboardData(text: text));
    if (!mounted) return;
    setState(() => _copied = true);
    _copiedTimer?.cancel();
    _copiedTimer = Timer(const Duration(seconds: 2), () {
      if (mounted) setState(() => _copied = false);
    });
  }

  Future<void> _pick(ImageSource source) async {
    setState(() => _picking = true);
    try {
      final x = await ImagePicker().pickImage(source: source, maxWidth: 1600, imageQuality: 70);
      if (x == null) return;
      final bytes = await x.readAsBytes();
      if (!mounted) return;
      if (bytes.lengthInBytes > _maxImageBytes) {
        setState(() => _imageError = "Görsel 2 MB'tan küçük olmalı. Daha düşük çözünürlüklü bir fotoğraf deneyin.");
        return;
      }
      var name = x.name.trim();
      if (name.isEmpty) name = 'dilekce.jpg';
      if (!name.contains('.')) name = '$name.jpg';
      setState(() {
        _imageBytes = bytes;
        _imageName = name;
        _imageError = null;
        _fieldErrors = Map.of(_fieldErrors)..remove('form_image');
      });
    } catch (_) {
      if (mounted) setState(() => _imageError = 'Görsel alınamadı. Kamera/galeri iznini kontrol edip tekrar deneyin.');
    } finally {
      if (mounted) setState(() => _picking = false);
    }
  }

  Future<void> _submit() async {
    FocusScope.of(context).unfocus();
    final valid = _formKey.currentState?.validate() ?? false;
    if (_imageBytes == null) setState(() => _imageError = 'İmzalı dilekçe görseli zorunludur.');
    if (!valid || _imageBytes == null) return;

    final amount = ThousandsInputFormatter.parse(_amountCtrl.text)!;
    setState(() {
      _submitting = true;
      _generalError = null;
      _fieldErrors = const {};
    });
    try {
      await ref.read(advanceRepositoryProvider).submit(
            amount: amount,
            reason: _reasonCtrl.text,
            image: UploadFile(bytes: _imageBytes!, filename: _imageName),
          );
      if (!mounted) return;
      Navigator.of(context).pop(true);
    } on ApiException catch (e) {
      if (!mounted) return;
      setState(() {
        _fieldErrors = e.fieldErrors;
        _generalError = e.message;
        final imgErr = e.fieldError('form_image');
        if (imgErr != null) _imageError = imgErr;
      });
    } catch (_) {
      if (mounted) setState(() => _generalError = 'Talep gönderilemedi. Lütfen tekrar deneyin.');
    } finally {
      if (mounted) setState(() => _submitting = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final infoAsync = ref.watch(advanceFormInfoProvider);
    final info = infoAsync.value ?? AdvanceFormInfo.empty;
    final profile = ref.watch(advancePetitionProfileProvider).value ?? PetitionProfile.empty;
    final petition = _petitionText(profile);

    return SingleChildScrollView(
      padding: const EdgeInsets.fromLTRB(20, 4, 20, 24),
      child: Form(
        key: _formKey,
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            if (infoAsync.isLoading && !infoAsync.hasValue)
              const Padding(
                padding: EdgeInsets.only(bottom: 14),
                child: LinearProgressIndicator(),
              )
            else if (infoAsync.hasError)
              const Padding(
                padding: EdgeInsets.only(bottom: 14),
                child: InfoBanner(
                  color: AppColors.warning,
                  icon: Icons.warning_amber_rounded,
                  message: 'Avans limiti alınamadı. Tutar, gönderim sırasında kontrol edilecek.',
                ),
              )
            else if (info.calculatedMax > 0)
              Padding(
                padding: const EdgeInsets.only(bottom: 14),
                child: InfoBanner(
                  icon: Icons.account_balance_wallet_outlined,
                  message: 'Talep edebileceğiniz en yüksek tutar: ${_money(info.calculatedMax, info)}',
                ),
              ),
            AppTextField(
              label: 'Talep tutarı',
              required: true,
              controller: _amountCtrl,
              icon: Icons.payments_outlined,
              hint: info.maxAmount > 0
                  ? '${Fmt.number(info.minAmount > 0 ? info.minAmount : 1)} – ${Fmt.number(info.maxAmount)}'
                  : 'Tutar girin',
              keyboardType: TextInputType.number,
              textInputAction: TextInputAction.next,
              inputFormatters: [ThousandsInputFormatter()],
              suffix: Padding(
                padding: const EdgeInsets.symmetric(horizontal: 14),
                child: Center(
                  widthFactor: 1,
                  child: Text(info.isTry ? 'TL' : info.currency, style: TextStyle(color: context.palette.textMuted)),
                ),
              ),
              validator: (v) => _validateAmount(v, info),
              errorText: _serverError('amount'),
              onChanged: (_) {
                _clearServerError('amount');
                setState(() {});
              },
            ),
            AppSelectField<int>(
              label: 'Avans talep edilen ay',
              icon: Icons.calendar_month_rounded,
              value: _month,
              options: [for (var m = 1; m <= 12; m++) Option(m, Fmt.months[m - 1])],
              onChanged: (v) => setState(() => _month = v ?? _month),
            ),
            AppTextField(
              label: 'Talep sebebi',
              required: true,
              controller: _reasonCtrl,
              icon: Icons.description_outlined,
              hint: 'Avans talebinizin sebebini açıklayın…',
              maxLines: 3,
              maxLength: 500,
              textCapitalization: TextCapitalization.sentences,
              validator: _validateReason,
              errorText: _serverError('reason'),
              onChanged: (_) => _clearServerError('reason'),
            ),
            _PetitionCard(text: petition, copied: _copied, onCopy: () => _copy(petition)),
            const SizedBox(height: 16),
            _ImageField(
              bytes: _imageBytes,
              error: _imageError,
              busy: _picking,
              onPick: _pick,
              onRemove: () => setState(() => _imageBytes = null),
            ),
            if (_generalError != null) ...[
              const SizedBox(height: 14),
              InfoBanner(color: AppColors.error, icon: Icons.error_outline_rounded, message: _generalError!),
            ],
            const SizedBox(height: 18),
            PrimaryButton(
              label: 'Talebi Gönder',
              icon: Icons.send_rounded,
              loading: _submitting,
              onPressed: _submit,
            ),
          ],
        ),
      ),
    );
  }
}

class _PetitionCard extends StatelessWidget {
  const _PetitionCard({required this.text, required this.copied, required this.onCopy});
  final String text;
  final bool copied;
  final VoidCallback onCopy;

  @override
  Widget build(BuildContext context) {
    final primary = Theme.of(context).colorScheme.primary;
    return Container(
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: primary.withValues(alpha: 0.06),
        borderRadius: BorderRadius.circular(AppRadius.md),
        border: Border.all(color: primary.withValues(alpha: 0.25)),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            children: [
              Icon(Icons.article_outlined, size: 18, color: primary),
              const SizedBox(width: 6),
              Expanded(
                child: Text('Dilekçe önizleme', style: TextStyle(fontWeight: FontWeight.w700, color: primary, fontSize: 13)),
              ),
              TextButton.icon(
                onPressed: onCopy,
                icon: Icon(copied ? Icons.check_rounded : Icons.copy_rounded, size: 16),
                label: Text(copied ? 'Kopyalandı' : 'Kopyala'),
              ),
            ],
          ),
          const SizedBox(height: 4),
          SelectableText(text, style: const TextStyle(fontSize: 13, height: 1.5)),
          const SizedBox(height: 8),
          Text(
            'Bu metni kâğıda yazıp imzalayın, ardından fotoğrafını aşağıya ekleyin.',
            style: TextStyle(fontSize: 12, color: context.palette.textMuted),
          ),
        ],
      ),
    );
  }
}

class _ImageField extends StatelessWidget {
  const _ImageField({
    required this.bytes,
    required this.error,
    required this.busy,
    required this.onPick,
    required this.onRemove,
  });

  final Uint8List? bytes;
  final String? error;
  final bool busy;
  final void Function(ImageSource) onPick;
  final VoidCallback onRemove;

  @override
  Widget build(BuildContext context) {
    final p = context.palette;
    final primary = Theme.of(context).colorScheme.primary;
    final hasError = error != null;

    final Widget content;
    if (bytes != null) {
      content = Stack(
        children: [
          ClipRRect(
            borderRadius: BorderRadius.circular(AppRadius.md),
            child: Image.memory(bytes!, height: 180, width: double.infinity, fit: BoxFit.cover),
          ),
          Positioned(
            top: 6,
            right: 6,
            child: IconButton.filled(
              tooltip: 'Görseli kaldır',
              style: IconButton.styleFrom(backgroundColor: AppColors.error, foregroundColor: Colors.white),
              onPressed: onRemove,
              icon: const Icon(Icons.close_rounded, size: 18),
            ),
          ),
        ],
      );
    } else {
      content = Container(
        padding: const EdgeInsets.all(16),
        decoration: BoxDecoration(
          color: p.background,
          borderRadius: BorderRadius.circular(AppRadius.md),
          border: Border.all(color: hasError ? AppColors.error : p.border),
        ),
        child: Column(
          children: [
            Icon(Icons.add_photo_alternate_outlined, size: 36, color: hasError ? AppColors.error : primary),
            const SizedBox(height: 6),
            Text('İmzalı dilekçenin fotoğrafını ekleyin', textAlign: TextAlign.center, style: TextStyle(color: p.textMuted)),
            const SizedBox(height: 12),
            if (busy)
              const SizedBox(width: 24, height: 24, child: CircularProgressIndicator(strokeWidth: 2.5))
            else
              Wrap(
                spacing: 8,
                runSpacing: 8,
                alignment: WrapAlignment.center,
                children: [
                  SecondaryButton(
                    expanded: false,
                    icon: Icons.photo_library_outlined,
                    label: kIsWeb ? 'Görsel seç' : 'Galeriden seç',
                    onPressed: () => onPick(ImageSource.gallery),
                  ),
                  if (!kIsWeb)
                    SecondaryButton(
                      expanded: false,
                      icon: Icons.photo_camera_outlined,
                      label: 'Fotoğraf çek',
                      onPressed: () => onPick(ImageSource.camera),
                    ),
                ],
              ),
          ],
        ),
      );
    }

    return FieldLabel(
      label: 'İmzalı dilekçe görseli',
      required: true,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          content,
          Padding(
            padding: const EdgeInsets.only(top: 6, left: 2),
            child: Text(
              error ?? 'JPG veya PNG, en fazla 2 MB.',
              style: TextStyle(fontSize: 12, color: hasError ? AppColors.error : p.textMuted),
            ),
          ),
        ],
      ),
    );
  }
}
