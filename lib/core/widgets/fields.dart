import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../theme/app_colors.dart';
import '../theme/app_theme.dart';
import '../utils/formatters.dart';

/// Üstte etiketli metin alanı. Alan altı hata için [validator] veya
/// sunucudan gelen [errorText] kullanın (422 `errors` → alan).
class AppTextField extends StatefulWidget {
  const AppTextField({
    super.key,
    required this.label,
    this.controller,
    this.initialValue,
    this.hint,
    this.icon,
    this.validator,
    this.errorText,
    this.keyboardType,
    this.textInputAction,
    this.inputFormatters,
    this.obscure = false,
    this.maxLines = 1,
    this.maxLength,
    this.enabled = true,
    this.required = false,
    this.onChanged,
    this.onSubmitted,
    this.prefixText,
    this.suffix,
    this.autofillHints,
    this.textCapitalization = TextCapitalization.none,
    this.helper,
  });

  final String label;
  final TextEditingController? controller;
  final String? initialValue;
  final String? hint;
  final IconData? icon;
  final String? Function(String?)? validator;
  final String? errorText;
  final TextInputType? keyboardType;
  final TextInputAction? textInputAction;
  final List<TextInputFormatter>? inputFormatters;
  final bool obscure;
  final int maxLines;
  final int? maxLength;
  final bool enabled;
  final bool required;
  final ValueChanged<String>? onChanged;
  final ValueChanged<String>? onSubmitted;
  final String? prefixText;
  final Widget? suffix;
  final Iterable<String>? autofillHints;
  final TextCapitalization textCapitalization;
  final String? helper;

  @override
  State<AppTextField> createState() => _AppTextFieldState();
}

class _AppTextFieldState extends State<AppTextField> {
  late bool _hidden = widget.obscure;

  @override
  Widget build(BuildContext context) {
    return FieldLabel(
      label: widget.label,
      required: widget.required,
      locked: !widget.enabled,
      child: TextFormField(
        controller: widget.controller,
        initialValue: widget.controller == null ? widget.initialValue : null,
        validator: widget.validator,
        keyboardType: widget.keyboardType,
        textInputAction: widget.textInputAction,
        inputFormatters: widget.inputFormatters,
        obscureText: _hidden,
        maxLines: widget.obscure ? 1 : widget.maxLines,
        maxLength: widget.maxLength,
        enabled: widget.enabled,
        onChanged: widget.onChanged,
        onFieldSubmitted: widget.onSubmitted,
        autofillHints: widget.autofillHints,
        textCapitalization: widget.textCapitalization,
        autovalidateMode: AutovalidateMode.onUserInteraction,
        decoration: InputDecoration(
          hintText: widget.hint,
          errorText: widget.errorText,
          helperText: widget.helper,
          helperMaxLines: 3,
          prefixIcon: widget.icon == null ? null : Icon(widget.icon, size: 20),
          prefixText: widget.prefixText,
          counterText: widget.maxLength != null && widget.maxLines > 1 ? null : '',
          suffixIcon: widget.obscure
              ? IconButton(
                  tooltip: _hidden ? 'Şifreyi göster' : 'Şifreyi gizle',
                  icon: Icon(_hidden ? Icons.visibility_outlined : Icons.visibility_off_outlined, size: 20),
                  onPressed: () => setState(() => _hidden = !_hidden),
                )
              : widget.suffix,
        ),
      ),
    );
  }
}

/// Alan etiketi: "Etiket *" ve kilitliyse kilit ikonu.
class FieldLabel extends StatelessWidget {
  const FieldLabel({super.key, required this.label, required this.child, this.required = false, this.locked = false});
  final String label;
  final Widget child;
  final bool required;
  final bool locked;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 14),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Padding(
            padding: const EdgeInsets.only(bottom: 6, left: 2),
            child: Row(
              children: [
                Flexible(
                  child: Text.rich(
                    TextSpan(children: [
                      TextSpan(text: label),
                      if (required) const TextSpan(text: ' *', style: TextStyle(color: AppColors.error)),
                    ]),
                    style: TextStyle(fontSize: 13, fontWeight: FontWeight.w600, color: context.palette.text),
                  ),
                ),
                if (locked) ...[
                  const SizedBox(width: 6),
                  Tooltip(
                    message: 'Bu alanı düzenleme yetkiniz yok',
                    child: Icon(Icons.lock_outline_rounded, size: 14, color: context.palette.textMuted),
                  ),
                ],
              ],
            ),
          ),
          child,
        ],
      ),
    );
  }
}

/// Seçenek (id + ad). Backend listeleri çoğunlukla `{id, name}`.
class Option<T> {
  const Option(this.value, this.label);
  final T value;
  final String label;

  @override
  bool operator ==(Object other) => other is Option<T> && other.value == value;
  @override
  int get hashCode => value.hashCode;
}

/// Açılır seçim alanı (web ve mobilde aynı). Liste boşsa devre dışı.
class AppSelectField<T> extends StatelessWidget {
  const AppSelectField({
    super.key,
    required this.label,
    required this.value,
    required this.options,
    required this.onChanged,
    this.hint = 'Seçiniz',
    this.icon,
    this.required = false,
    this.enabled = true,
    this.locked,
    this.emptyHint = 'Seçenek yok',
    this.validator,
    this.errorText,
  });

  final String label;
  final T? value;
  final List<Option<T>> options;
  final ValueChanged<T?> onChanged;
  final String hint;
  final IconData? icon;
  final bool required;

  /// false ise alan tıklanamaz.
  final bool enabled;

  /// Kilit ikonu ("düzenleme yetkiniz yok") gösterilsin mi.
  /// Verilmezse `!enabled` kullanılır. Yetki dışı bir nedenle devre dışıysa
  /// (ör. "önce il seçin") `locked: false` verin.
  final bool? locked;

  /// Liste boşken gösterilecek ipucu (ör. "Önce il seçin", "Yükleniyor…").
  final String emptyHint;
  final String? Function(T?)? validator;

  /// Sunucu (422) hatası. Doğrulayıcı hatasının önüne geçer.
  final String? errorText;

  @override
  Widget build(BuildContext context) {
    final has = value != null && options.any((o) => o.value == value);
    final canUse = enabled && options.isNotEmpty;
    return FieldLabel(
      label: label,
      required: required,
      locked: locked ?? !enabled,
      child: DropdownButtonFormField<T>(
        // Değer dışarıdan değişince (ör. il değişip ilçe sıfırlanınca) alanın
        // yeniden kurulması için.
        key: ValueKey<Object?>(has ? value : null),
        initialValue: has ? value : null,
        isExpanded: true,
        validator: validator ?? (required ? (v) => v == null ? '$label seçiniz' : null : null),
        forceErrorText: errorText,
        autovalidateMode: AutovalidateMode.onUserInteraction,
        onChanged: canUse ? onChanged : null,
        borderRadius: BorderRadius.circular(AppRadius.md),
        decoration: InputDecoration(
          hintText: options.isEmpty ? emptyHint : hint,
          prefixIcon: icon == null ? null : Icon(icon, size: 20),
        ),
        items: [
          for (final o in options)
            DropdownMenuItem<T>(value: o.value, child: Text(o.label, overflow: TextOverflow.ellipsis)),
        ],
      ),
    );
  }
}

/// Tarih seçim alanı (gösterim `GG.AA.YYYY`).
class AppDateField extends StatelessWidget {
  const AppDateField({
    super.key,
    required this.label,
    required this.value,
    required this.onChanged,
    required this.firstDate,
    required this.lastDate,
    this.initialDate,
    this.required = false,
    this.enabled = true,
    this.icon = Icons.calendar_today_outlined,
    this.errorText,
  });

  final String label;
  final DateTime? value;
  final ValueChanged<DateTime?> onChanged;
  final DateTime firstDate;
  final DateTime lastDate;
  final DateTime? initialDate;
  final bool required;
  final bool enabled;
  final IconData icon;
  final String? errorText;

  @override
  Widget build(BuildContext context) {
    return FieldLabel(
      label: label,
      required: required,
      locked: !enabled,
      child: FormField<DateTime>(
        initialValue: value,
        validator: required ? (_) => value == null ? '$label seçiniz' : null : null,
        builder: (state) => InkWell(
          borderRadius: BorderRadius.circular(AppRadius.md),
          onTap: !enabled
              ? null
              : () async {
                  final picked = await showDatePicker(
                    context: context,
                    initialDate: value ?? initialDate ?? lastDate,
                    firstDate: firstDate,
                    lastDate: lastDate,
                    locale: const Locale('tr', 'TR'),
                  );
                  if (picked != null) {
                    onChanged(picked);
                    state.didChange(picked);
                  }
                },
          child: InputDecorator(
            isEmpty: value == null,
            decoration: InputDecoration(
              enabled: enabled,
              hintText: 'Tarih seçin',
              errorText: errorText ?? state.errorText,
              prefixIcon: Icon(icon, size: 20),
              suffixIcon: const Icon(Icons.expand_more_rounded),
            ),
            child: value == null ? null : Text(Fmt.date(value)),
          ),
        ),
      ),
    );
  }
}
