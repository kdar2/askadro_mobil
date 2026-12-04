import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:intl/date_symbol_data_local.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:vardiya_app/core/providers.dart';
import 'package:vardiya_app/main.dart';

/// Misafir olarak açılış: splash → İş İlanları. Ağ istekleri testte başarısız
/// olur; amaç ekranların çökmeden / taşmadan çizildiğini görmek.
Future<void> _pumpApp(WidgetTester tester, Size size) async {
  tester.view.physicalSize = size;
  tester.view.devicePixelRatio = 1;
  addTearDown(tester.view.reset);

  FlutterSecureStorage.setMockInitialValues({});
  SharedPreferences.setMockInitialValues({});
  final prefs = await SharedPreferences.getInstance();

  await tester.pumpWidget(ProviderScope(
    retry: (_, _) => null,
    overrides: [sharedPreferencesProvider.overrideWithValue(prefs)],
    child: const VardiyaApp(),
  ));
  // Oturum kontrolü + yönlendirme + başarısız ağ isteği.
  for (var i = 0; i < 20; i++) {
    await tester.pump(const Duration(milliseconds: 100));
  }
}

void main() {
  setUpAll(() => initializeDateFormatting('tr_TR'));

  testWidgets('telefon: misafir İş İlanları sekmesine düşer', (tester) async {
    await _pumpApp(tester, const Size(390, 844));
    expect(find.text('İş İlanları'), findsWidgets);
    expect(find.byTooltip('Menü'), findsOneWidget); // sağ üstte menü
    expect(tester.takeException(), isNull);
  });

  testWidgets('geniş ekran: yan menü görünür', (tester) async {
    await _pumpApp(tester, const Size(1440, 900));
    expect(find.byTooltip('Menü'), findsNothing);
    expect(find.text('Giriş Yap'), findsWidgets);
    expect(tester.takeException(), isNull);
  });
}
