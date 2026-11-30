import 'package:flutter/services.dart';
import 'package:intl/intl.dart';

/// Türkçe biçimlendirme yardımcıları. main() içinde `initializeDateFormatting('tr_TR')`
/// çağrılır.
abstract final class Fmt {
  static final _date = DateFormat('dd.MM.yyyy', 'tr_TR');
  static final _dateLong = DateFormat('d MMMM yyyy', 'tr_TR');
  static final _dateShort = DateFormat('d MMM', 'tr_TR');
  static final _dayName = DateFormat('EEEE', 'tr_TR');
  static final _time = DateFormat('HH:mm', 'tr_TR');
  static final _dateTime = DateFormat('dd.MM.yyyy HH:mm', 'tr_TR');
  static final _monthYear = DateFormat('MMMM yyyy', 'tr_TR');
  static final _money = NumberFormat.currency(locale: 'tr_TR', symbol: '₺', decimalDigits: 2);
  static final _moneyNoDecimals = NumberFormat.currency(locale: 'tr_TR', symbol: '₺', decimalDigits: 0);
  static final _number = NumberFormat.decimalPattern('tr_TR');

  static String date(DateTime? d, [String empty = '-']) => d == null ? empty : _date.format(d);
  static String dateLong(DateTime? d, [String empty = '-']) => d == null ? empty : _dateLong.format(d);
  static String dateShort(DateTime? d, [String empty = '-']) => d == null ? empty : _dateShort.format(d);
  static String dayName(DateTime? d, [String empty = '-']) => d == null ? empty : _dayName.format(d);
  static String time(DateTime? d, [String empty = '-']) => d == null ? empty : _time.format(d);
  static String dateTime(DateTime? d, [String empty = '-']) => d == null ? empty : _dateTime.format(d);
  static String monthYear(DateTime d) => _monthYear.format(d);

  /// `1.234,50 ₺`. [wholeIfRound] true ise kuruşsuz tutarlar `1.234 ₺` yazılır.
  static String money(num? v, {bool wholeIfRound = true}) {
    if (v == null) return '-';
    if (wholeIfRound && v == v.roundToDouble()) return _moneyNoDecimals.format(v);
    return _money.format(v);
  }

  static String number(num? v) => v == null ? '-' : _number.format(v);

  /// `7,5 sa` gibi saat gösterimi.
  static String hours(num? v) {
    if (v == null) return '-';
    final s = v == v.roundToDouble() ? v.toInt().toString() : v.toStringAsFixed(1).replaceAll('.', ',');
    return '$s sa';
  }

  /// "az önce", "5 dk önce", "3 saat önce", "dün", "4 gün önce", sonra tarih.
  static String relative(DateTime? d, {DateTime? now}) {
    if (d == null) return '-';
    final n = now ?? DateTime.now();
    final diff = n.difference(d);
    if (diff.isNegative) return date(d);
    if (diff.inMinutes < 1) return 'az önce';
    if (diff.inMinutes < 60) return '${diff.inMinutes} dk önce';
    if (diff.inHours < 24) return '${diff.inHours} saat önce';
    if (diff.inDays == 1) return 'dün';
    if (diff.inDays < 7) return '${diff.inDays} gün önce';
    return date(d);
  }

  static const months = [
    'Ocak', 'Şubat', 'Mart', 'Nisan', 'Mayıs', 'Haziran',
    'Temmuz', 'Ağustos', 'Eylül', 'Ekim', 'Kasım', 'Aralık',
  ];

  /// API'ye `YYYY-MM-DD`.
  static String apiDate(DateTime d) =>
      '${d.year.toString().padLeft(4, '0')}-${d.month.toString().padLeft(2, '0')}-${d.day.toString().padLeft(2, '0')}';

  /// `5XXXXXXXXX` → `0 (5XX) XXX XX XX`
  static String phone(String? raw) {
    if (raw == null) return '-';
    final d = raw.replaceAll(RegExp(r'\D'), '');
    final ten = d.length > 10 ? d.substring(d.length - 10) : d;
    if (ten.length != 10) return raw;
    return '0 (${ten.substring(0, 3)}) ${ten.substring(3, 6)} ${ten.substring(6, 8)} ${ten.substring(8)}';
  }
}

/// Türkiye cep telefonu maskesi: görünüm `5XX XXX XX XX`.
/// Rakam dışı karakterleri, baştaki `0` ve `90`'ı atar; 10 haneye kırpar.
/// Değeri API'ye göndermek için [TrPhoneInputFormatter.digits] kullanın.
class TrPhoneInputFormatter extends TextInputFormatter {
  static String digits(String text) {
    var d = text.replaceAll(RegExp(r'\D'), '');
    if (d.startsWith('90') && d.length > 10) d = d.substring(2);
    if (d.startsWith('0')) d = d.substring(1);
    return d.length > 10 ? d.substring(0, 10) : d;
  }

  static String format(String digits) {
    final b = StringBuffer();
    for (var i = 0; i < digits.length; i++) {
      if (i == 3 || i == 6 || i == 8) b.write(' ');
      b.write(digits[i]);
    }
    return b.toString();
  }

  @override
  TextEditingValue formatEditUpdate(TextEditingValue oldValue, TextEditingValue newValue) {
    var d = digits(newValue.text);
    // Boşluğa denk gelen silme: bir önceki rakamı da sil.
    if (newValue.text.length < oldValue.text.length && d == digits(oldValue.text) && d.isNotEmpty) {
      d = d.substring(0, d.length - 1);
    }
    final f = format(d);
    return TextEditingValue(text: f, selection: TextSelection.collapsed(offset: f.length));
  }
}

/// IBAN maskesi: `TR00 0000 0000 0000 0000 0000 00`. API'ye boşluksuz gönderin
/// (`value.replaceAll(' ', '')`).
class IbanInputFormatter extends TextInputFormatter {
  @override
  TextEditingValue formatEditUpdate(TextEditingValue oldValue, TextEditingValue newValue) {
    final raw = newValue.text.toUpperCase().replaceAll(RegExp(r'[^A-Z0-9]'), '');
    final cut = raw.length > 26 ? raw.substring(0, 26) : raw;
    final b = StringBuffer();
    for (var i = 0; i < cut.length; i++) {
      if (i > 0 && i % 4 == 0) b.write(' ');
      b.write(cut[i]);
    }
    final f = b.toString();
    return TextEditingValue(text: f, selection: TextSelection.collapsed(offset: f.length));
  }
}

/// Binlik ayraçlı tam sayı girişi: `1.234.567`.
class ThousandsInputFormatter extends TextInputFormatter {
  static final _f = NumberFormat.decimalPattern('tr_TR');

  static int? parse(String text) => int.tryParse(text.replaceAll('.', '').replaceAll(' ', ''));

  @override
  TextEditingValue formatEditUpdate(TextEditingValue oldValue, TextEditingValue newValue) {
    final d = newValue.text.replaceAll(RegExp(r'\D'), '');
    if (d.isEmpty) return const TextEditingValue();
    final f = _f.format(int.parse(d.length > 12 ? d.substring(0, 12) : d));
    return TextEditingValue(text: f, selection: TextSelection.collapsed(offset: f.length));
  }
}
