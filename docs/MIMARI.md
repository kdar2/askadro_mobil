# Vardiya uygulaması: mimari ve çalışma kuralları

Tek Flutter kod tabanı: Android, iOS ve web. Eski "Plus Vardiya" uygulamasının mantığı, yeni bir paletle yeniden yazıldı.
Analiz notları: `C:\Users\kadir\plusvardiya\docs\donusum-notlari\` (`00-genel-bakis.md` önce, sonra ilgili `01`–`05d`).

## Klasörler

```
lib/
  main.dart                      ProviderScope + MaterialApp.router
  core/                          ÇEKİRDEK: işçiler DEĞİŞTİRMEZ (ihtiyaç varsa raporda yaz)
    config/app_config.dart       API adresi (--dart-define=API_BASE_URL), uygulama adı
    theme/app_colors.dart        TEK renk kaynağı (palet burada)
    theme/app_theme.dart         AppRadius, AppSpace, context.palette, context.isDark
    network/api_client.dart      ApiClient: get/post/put/delete/upload → yanıt gövdesi; hata → ApiException
    network/api_endpoints.dart   Api.* uç noktaları
    network/api_exception.dart   message, statusCode, code, fieldErrors, data
    network/json.dart            asInt/asDouble/asBool/asString/asDate/asMap/asMapList/unwrapMap/unwrapList
    network/paginated.dart       Paginated<T>.fromResponse(body, Model.fromJson)
    session/                     sessionProvider (SessionState), editPermissionsProvider
    providers.dart               apiClientProvider, sessionProvider, themeModeProvider, secureStoreProvider ...
    router/app_routes.dart       AppRoutes.* yollar
    router/app_router.dart       go_router + yönlendirme kuralları (misafir / onaysız / onaylı)
    layout/app_shell.dart        yan menü (geniş) / alt menü (telefon), CompletionBanner, okunmamış rozeti
    utils/formatters.dart        Fmt.date/money/hours/relative/phone/apiDate; TrPhone/Iban/Thousands formatter
    utils/validators.dart        V.required/email/trMobile/password/confirm/tcKimlik/iban
    widgets/widgets.dart         AppPage, AppCard, SectionHeader, IconBox, StatusBadge, StatTile, InfoBanner, InfoRow,
                                 PrimaryButton, SecondaryButton, GradientButton, AppTextField, AppSelectField, Option,
                                 AppDateField, LoadingView, EmptyState, ErrorState, AsyncValueView,
                                 showSnack, showConfirmDialog, showAppSheet, MaxWidth, context.isWide
  features/<özellik>/
    data/        <x>_repository.dart (ApiClient kullanır), modeller
    providers/   Riverpod sağlayıcıları
    presentation/ ekranlar ve widget'lar
```

## Kurallar

1. **Yalnızca kendi klasörlerine yaz.** `core/`, `main.dart`, `pubspec.yaml` ve başka özelliklerin klasörleri yasak. Yeni paket gerekiyorsa ekleme, raporda iste.
2. **Yer tutucu ekranların sınıf adı ve kurucu imzası korunur** (router bunlara bağlı). İçini istediğin kadar değiştir, yeni dosyalar ekle.
3. **Renk:** ekranlarda hex renk yazma. `AppColors.*` (marka/durum) ve `context.palette.*` (arka plan, kart, kenarlık, metin) kullan. Koyu temada da doğru görünmeli.
4. **Metinler doğru Türkçe karakterle** (ı, ğ, ü, ş, ö, ç, İ). Eski uygulamadaki ASCII metinleri düzelt.
5. **Hata gösterimi:** her zaman `ApiException.message` (`showSnack(context, e, type: SnackType.error)` veya `ErrorState(error: e)`). Asla `e.toString()` gösterme. 422 `fieldErrors` ilgili alanın altına (`AppTextField.errorText`).
6. **Yenileme tam ekran spinner'a dönmez:** `AsyncValueView` mevcut veriyi korur. Liste ekranlarında aşağı çekerek yenileme + geniş ekranda başlıkta yenile butonu (`HeaderIconButton`).
7. **Duyarlı tasarım:** telefon (360 px) ve geniş ekran (≥1000 px, yan menü var) için düşün. Geniş ekranda kartlar ızgara (`context.gridColumns()`), formlar `AppPage(maxWidth: Breakpoints.content)`. Alt sayfalar için `showAppSheet` (telefonda bottom sheet, geniş ekranda pencere).
8. **Sayfa iskeleti:** her ekran `AppPage(title:, subtitle:, header:, children:/slivers:, onRefresh:)` ile başlar (gradyan bant + panel). Ana sekmelerde (kabuk içindeki) geri butonu otomatik gizlenir.
9. **Navigasyon:** `context.go(AppRoutes.x)` (sekme değişimi), `context.push(AppRoutes.x)` (detay). Yolları elle yazma.
10. **Yetkiler:** modül erişimi `ref.watch(sessionProvider).permissions`; alan/belge/istatistik izinleri `ref.watch(editPermissionsProvider)`.
11. **Eski uygulamanın bilinen hatalarını taşıma** (notlarda "bilinen eksikler" / "gözlem" bölümleri): ör. filtrelerin temizlenememesi, formun sıfırlanmaması, ham hata metni, sahte "başarılı" mesajları.
12. **Backend sözleşmesi** eski uygulamanın gerçekte kullandığı alanlardır; yanıt biçimi tutarsız olabilir, `json.dart` yardımcılarıyla toleranslı oku. Belirsizse en güvenli davranışı seç ve kodda `// DOĞRULANMADI:` yorumu bırak.
13. **Doğrulama:** kendi klasörün için `C:\Users\kadir\flutter\bin\flutter.bat analyze lib/features/<klasör>` sıfır hata/uyarı vermeli. Uygulamayı çalıştırma/derleme (paralel işçiler var); bunu koordinatör yapar.

## Riverpod 3 notları

- `StateProvider`/`StateNotifierProvider` kullanma (legacy). `Notifier`/`AsyncNotifier` + `NotifierProvider`/`AsyncNotifierProvider`, salt okuma için `FutureProvider`.
- Parametreli: `FutureProvider.autoDispose.family<T, int>((ref, id) async { ... })`.
- `await` sonrası notifier içinde state yazmadan önce `if (!ref.mounted) return;`.
- Otomatik tekrar deneme kapalı (main.dart'ta `retry: null`).

## Kabuk ve oturum

- Misafir: İş İlanları / Başvurularım (giriş ister) / Profil (giriş çağrısı gösterir) + Yardım, Hakkımızda.
- Giriş yapmış, onaysız: aynı 3 sekme + Bildirimler, Ayarlar; altta `CompletionBanner`.
- Onaylı: Ana Sayfa, Giriş/Çıkış (QR), Bildirimler, Profil + menüde Kazançlarım, Avans, Belgelerim, İş İlanları, Ayarlar, Destek, Hakkımızda.
- Oturum işlemleri: `ref.read(sessionProvider.notifier).login(id, pw, rememberMe:)`, `.register(RegisterRequest)`, `.logout()`, `.refreshApproval()`, `.deleteAccount(pw)`. Hepsi hata durumunda `ApiException` fırlatır. Giriş/çıkış sonrası yönlendirmeyi router yapar.
- Parola cihazda saklanmaz; "Beni hatırla" yalnızca token'ın kalıcı olup olmayacağını belirler.
