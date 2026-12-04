import 'package:flutter/cupertino.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:intl/date_symbol_data_local.dart';
import 'package:vardiya_app/core/theme/app_theme.dart';
import 'package:vardiya_app/core/widgets/fields.dart';

void main() {
  setUpAll(() => initializeDateFormatting('tr_TR'));
  testWidgets('select + date cupertino', (t) async {
    int? v;
    DateTime? d;
    await t.pumpWidget(
      MaterialApp(
        locale: const Locale('tr', 'TR'),
        supportedLocales: const [Locale('tr', 'TR')],
        localizationsDelegates: const [
          GlobalMaterialLocalizations.delegate,
          GlobalWidgetsLocalizations.delegate,
          GlobalCupertinoLocalizations.delegate,
        ],
        theme: AppTheme.light(),
        home: Scaffold(
          body: StatefulBuilder(
            builder: (c, set) => Column(
              children: [
                AppSelectField<int>(
                  label: 'İl',
                  value: v,
                  options: const [
                    Option(1, 'Adana'),
                    Option(2, 'Bursa'),
                    Option(3, 'İzmir'),
                  ],
                  onChanged: (x) => set(() => v = x),
                ),
                AppDateField(
                  label: 'Doğum',
                  value: d,
                  firstDate: DateTime(1950),
                  lastDate: DateTime(2010),
                  onChanged: (x) => set(() => d = x),
                ),
              ],
            ),
          ),
        ),
      ),
    );
    await t.tap(find.text('Seçiniz'));
    await t.pumpAndSettle();
    expect(find.byType(CupertinoPicker), findsOneWidget);
    // Popup'ta Material yoksa metinler sarı çift alt çizgiyle çıkar.
    final ctx = t.element(find.text('Adana'));
    expect(DefaultTextStyle.of(ctx).style.decoration, isNot(TextDecoration.underline));
    expect(Material.maybeOf(ctx), isNotNull);
    await t.drag(find.byType(CupertinoPicker), const Offset(0, -45));
    await t.pumpAndSettle();
    await t.tap(find.text('Tamam'));
    await t.pumpAndSettle();
    expect(v, 2);
    expect(find.text('Bursa'), findsOneWidget);
    await t.tap(find.text('Tarih seçin'));
    await t.pumpAndSettle();
    expect(find.byType(CupertinoDatePicker), findsOneWidget);
    await t.tap(find.text('Tamam'));
    await t.pumpAndSettle();
    expect(d, DateTime(2010));
  });
}
