# AsKadro: işçi uygulaması (Flutter, Android + iOS + web)

Eski "Plus Vardiya" uygulamasının mantığıyla, yeni bir paletle (petrol yeşili `#0F766E` + amber `#F59E0B`) yeniden yazıldı.
Tek kod tabanı: telefonda alt menülü mobil uygulama, geniş ekranda (≥1000 px) yan menülü web paneli.

- Mimari ve kurallar: [`docs/MIMARI.md`](docs/MIMARI.md)
- Eski uygulama ve yönetici paneli analizi: `C:\Users\kadir\plusvardiya\docs\donusum-notlari\`

## Çalıştırma

```powershell
flutter pub get
flutter run -d chrome                     # web
flutter run -d <android-cihaz>            # Android
flutter test                              # birim + duman testleri
flutter build web --release               # build/web
flutter build apk --release               # (imza ayarı gerekir)
```

Derleme zamanı ayarları (`--dart-define`):

| Anahtar | Varsayılan | Açıklama |
|---|---|---|
| `API_BASE_URL` | `https://www.worknplus.com` | Backend adresi (ör. `http://127.0.0.1:8007`) |
| `APP_NAME` | `Vardiya` | Görünen uygulama adı |
| `SUPPORT_PHONE`, `SUPPORT_EMAIL`, `SUPPORT_WHATSAPP` | boş | Destek kanalları (boşsa gizlenir) |
| `COMPANY_WEBSITE` | boş | Hakkımızda ekranındaki web sitesi |

Palet: yalnızca `lib/core/theme/app_colors.dart`.

## Ekranlar

| Kullanıcı | Ekranlar |
|---|---|
| Misafir | İş ilanları + detay, Giriş, Kayıt, Şifremi unuttum (3 adım), Profil (giriş çağrısı), Destek, Hakkımızda |
| Onay bekleyen | + Başvurularım, 4 adımlı başvuru formu, profil tamamlama bandı, Bildirimler, Ayarlar, Profil düzenleme |
| Onaylı çalışan | + Ana sayfa (vardiyalar, teklif kabul/ret, aylık özet), QR ile giriş/çıkış (kamera veya elle kod), Kazançlarım (aylık özet + ödemeler), Avans (dilekçe önizleme, imzalı form), Belgelerim (yükle/değiştir/sil), Banka ve müsaitlik |

## Eski uygulamaya göre başlıca düzeltmeler

- Ham istisna metinleri yerine sunucu mesajı; 422 hataları ilgili alanın altında.
- Şifremi unuttum gerçekten çalışıyor (eskisi sahteydi).
- Parola cihazda saklanmıyor; cihaz kimliği kalıcı UUID (web dahil).
- Eşzamanlı 401'lerde tek token yenileme.
- Tek QR akışı; `ALREADY_CHECKED_OUT` başarı gibi gösterilmiyor; masaüstü için elle kod girişi.
- Kazançlarım ekranı (eskide veri katmanı vardı, ekran yoktu); profil fotoğrafı yükleme; belge silme/değiştirme/ek dosya.
- Filtreler tek tek temizlenebiliyor; formlar her açılışta temiz; yenilemede tam ekran spinner yok.
- T.C. Kimlik (algoritma), IBAN (mod-97), telefon maskesi doğrulamaları.
- Tüm metinler doğru Türkçe karakterle; açık/koyu tema.

## Backend ile doğrulanması gerekenler

Kodda `// DOĞRULANMADI:` yorumlarıyla işaretli (`grep -r "DOĞRULANMADI" lib`). Başlıcaları:

1. Şifre sıfırlama gövdeleri (`send-code {email}`, `check-code {email, code}`, `reset {email, code, token?, password, password_confirmation}`).
2. QR: token'ın `token`/`qr_token` olarak gönderilmesi; check-in/out'ta `job_id`; `today-status` yanıt alanları.
3. Dashboard yöntemi (önce POST, 405'te GET), `view_locked` alanının yeri.
4. Avans durum değerleri ve onay adımları (`pending_worker`, `pending`, `approved`, `paid` …); ödeme `status` değerleri; fazla mesai alan adı.
5. Belge silme `DELETE /api/v2/worker/documents/{tip}`, ek dosya alanı `file`, profil fotoğrafı alanı `photo`.
6. İlan başvurusunda ön yazı `cover_letter`; "zaten başvuruldu" yanıt kodu.
7. Okunmamış bildirim sayısı `unread_count`; `device_type: web`.
8. Tek cihaz kuralı: web ve mobil aynı anda açıkken `SESSION_EXPIRED_NEW_LOGIN` üretilip üretilmediği.
9. Web için backend'de CORS izni (tarayıcıdan `worknplus.com`'a istek).

## Henüz yapılmayanlar

- Push bildirimleri (Firebase yapılandırması yok; `notifications/data/push_service.dart` arayüzü hazır, tercihler cihazda saklanıyor).
- Gerçek logo / marka adı (geçici `AppLogo`).
- Android release imzası, uygulama ikonları.
