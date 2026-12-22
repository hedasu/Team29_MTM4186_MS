# habiPEt — Proje Kılavuzu ve Mimari Standartlar

Bu doküman, **habiPEt** Flutter projesinde geliştirme yapacak yazılım geliştiriciler ve yapay zeka ajanları için güncel teknik referans ve kalite kılavuzudur.

## 1. Proje Özeti ve Teknolojiler

- **Uygulama Adı:** habiPEt (oyunlaştırılmış alışkanlık takip ve sanal evcil hayvan uygulaması)
- **Ders / Ekip:** MTM4186 Mobile Programming Final Project — Team 29 (Şüheda Mazlum)
- **Uygulama Sürümü:** `1.0.0+1`
- **Flutter SDK:** `3.47.8` (stable)
- **Dart SDK:** `3.13.7` (`pubspec.yaml`: `^3.13.5`)
- **Backend / Bulut:** Firebase (`habipet-eac6e`) — Firebase Authentication + Cloud Firestore
- **Yapılandırılmış Firebase Platformları:** Android (`android/app/google-services.json`) ve Web (`lib/firebase_options.dart`)
- **Android SDK & Derleme Ayarları:**
  - `compileSdk`: `37` (`flutter_local_notifications` / `androidx.core:core:1.19.0` uyumluluğu)
  - `minSdk` / `targetSdk`: Flutter varsayılanları (`flutter.minSdkVersion` / `flutter.targetSdkVersion`)
  - Java / Kotlin: `17`, `isCoreLibraryDesugaringEnabled = true` (`com.android.tools:desugar_jdk_libs:2.1.4`)
  - Gradle eklentileri: AGP `9.1.0`, Kotlin `2.4.0`, Google Services `4.4.4`
  - İzinler: `POST_NOTIFICATIONS`, `RECEIVE_BOOT_COMPLETED`, `VIBRATE`
- **Onaylı Bağımlılıklar (`pubspec.yaml`):**
  - `cupertino_icons: ^1.0.8`
  - `firebase_core: ^5.3.0`
  - `firebase_auth: ^7.2.0`
  - `cloud_firestore: ^7.3.0`
  - `flutter_local_notifications: ^23.2.0`
  - `timezone: ^0.11.2`
  - `flutter_timezone: ^5.1.1`
- **Tasarım Dili:** **Sage & Cream** renk paleti ve Material 3 (Açık/Koyu tema, `ThemeStorage` ile kalıcı tema tercihi, `ClampingScrollPhysics` ile esneme kapalı kaydırma, yuvarlak uyarlanabilir Android launcher ikonları).
  - **Light Mode:** Primary `#557C6B`, Secondary `#BBD2C0`, Background `#FAF8F1`, Surface `#FFFFFF`, Surface Variant `#F0F5F2`, Accent `#D6A85B`, Text Primary `#273B34`, Text Secondary `#64756D`, Border `#DCE8DF`.
  - **Dark Mode:** Primary `#6EA286`, Secondary `#3A5B4F`, Background `#0F1412`, Surface `#1A221E`, Surface Variant `#232E28`, Accent `#D6A85B`, Text Primary `#E8EDE6`, Text Secondary `#A8B5AC`, Border `#34463C`.
  - **Alışkanlık Renk Kimliği:** Su (`#0EA5E9`), Spor (`#F97316`), Yoga (`#8B5CF6`), Sigara Bırakma (`#34D399`), Kitap (`#EAB308`).

## 2. Güncel Özellikler

- **Terminoloji Standardı:** Başarı ödülleri uygulama genelinde **Rozet**, harcanabilir para birimi ise **Jeton** olarak adlandırılır. Firestore şema alan adları (`coins`, `priceInBadges`, `rewardCoins`) korunmuştur.
- **Firebase Authentication & Hesap Yönetimi:**
  - E-posta/şifre ile kayıt (ad, soyad, e-posta, şifre tekrar, isteğe bağlı cinsiyet/doğum tarihi, zorunlu KVKK onayı) ve giriş.
  - Anonim misafir girişi (`signInAnonymously`) ve UID/ilerlemeyi koruyarak kalıcı hesaba dönüştürme (`linkWithCredential`, `UpgradeGuestView`).
  - Beni Hatırla (yalnızca e-posta yerel saklanır; şifre hiçbir yerel depolamada veya Firestore'da saklanmaz).
  - Şifremi Unuttum (`sendPasswordResetEmail`), e-posta doğrulama ve yeniden gönderme, mevcut şifreyle şifre değiştirme.
  - **Hesabı Kapat & Sıfırla:** Misafir olmayan kullanıcılarda yeniden doğrulama → Firestore kullanıcı ve alt koleksiyon verilerinin silinmesi → yerel bildirimlerin iptali → Firebase Auth hesabının silinmesi → `LoginView`'a dönüş.
- **Cloud Firestore Veri Kalıcılığı:**
  - Koleksiyon yapısı: `users/{uid}`, `users/{uid}/habits/{habitId}`, `users/{uid}/badges/{badgeId}`, `users/{uid}/cupboard/{foodId}`, `users/{uid}/purchases/{purchaseId}`.
  - Her yeni hesap **1. günden**, `0` jeton, boş alışkanlık/dolap, Seviye 1 / `0` XP evcil hayvan ve kilitli rozetlerle başlar. Mevcut kullanıcıların ilerlemesi sıfırlanmaz.
  - Market satın alma (`purchaseFoodAtomic`) ve besleme (`feedPetAtomic`) işlemleri `runTransaction` ile atomik yürütülür; katalog fiyatı sunucu tarafı referansıyla doğrulanır.
- **Güvenlik Kuralları ([`firestore.rules`](firestore.rules)):**
  - Yalnızca oturum açmış ve `request.auth.uid == userId` koşulunu sağlayan kullanıcı kendi verilerini okuyup yazabilir.
  - Negatif olmayan tam sayı ve evcil hayvan sınır doğrulamaları uygulanır.
  - `purchases` kayıtlarında güncelleme kapalıdır (`allow update: if false;`).
  - Güvenli hesap silme için `users/{userId}` ve tüm alt koleksiyonlarda `allow delete: if isOwner(userId);` tanımlıdır.
  - Diğer tüm yollar varsayılan olarak kapalıdır (`allow read, write: if false;`).
- **Gerçek Yerel Bildirimler (Android):**
  - `flutter_local_notifications` + cihaz saat dilimi desteği (`flutter_timezone`, `timezone`).
  - Günlük hatırlatma, evcil hayvan besleme bildirimi ve alışkanlık bazlı hatırlatma saatleri.
  - Alışkanlık tamamlandığında ilgili bildirim ertesi güne ötelenir, silindiğinde iptal edilir; çıkış ve hesap değişiminde tüm alarmlar temizlenir (`cancelAll`).
  - Web ortamında `NoOpLocalNotificationService` kullanılır.
- **Evcil Hayvan, Alışkanlık, Rozet, Market, Dolap ve Takvim:**
  - Hayvan türü/ismi değiştirildiğinde seviye, XP, yaş ve doygunluk yeni hayvana aktarılır.
  - Alışkanlıkların başlangıç tarihi, gün sayacı, kesintisiz serisi ve 21 günlük hedefi birbirinden bağımsız izlenir.
  - Çoklu alışkanlık, günlük, haftalık, aylık, yıllık ve 21 gün özel rozetleri jeton kazandırır; **Rozetler** ekranında alışkanlık bazlı filtreleme desteklenir.
  - Profil düzenleme (`EditProfileView`) ve akademik proje taslağı hukuki metin ekranları (`LegalDocumentView`: KVKK & Gizlilik Politikası) mevcuttur.

## 3. Gerçek Klasör Mimarisi (Özellik Bazlı)

```text
lib/
├── main.dart
├── app.dart
├── firebase_options.dart
├── core/
│   ├── constants/
│   │   └── app_colors.dart
│   ├── extensions/
│   │   ├── context_extensions.dart
│   │   └── date_extensions.dart
│   ├── router/
│   │   └── app_router.dart
│   ├── services/
│   │   ├── local_notification_service.dart
│   │   ├── user_data_repository.dart
│   │   └── user_data_sync_controller.dart
│   ├── theme/
│   │   ├── app_theme.dart
│   │   ├── theme_controller.dart
│   │   ├── theme_storage.dart
│   │   ├── theme_storage_io.dart
│   │   ├── theme_storage_stub.dart
│   │   └── theme_storage_web.dart
│   └── widgets/
│       ├── app_bottom_navigation.dart
│       ├── app_logo.dart
│       └── app_scope.dart
└── features/
    ├── auth/
    │   ├── controller/auth_controller.dart
    │   ├── models/user_model.dart
    │   ├── repository/
    │   │   ├── auth_repository.dart
    │   │   ├── remember_me_storage.dart
    │   │   ├── remember_me_storage_io.dart
    │   │   ├── remember_me_storage_stub.dart
    │   │   └── remember_me_storage_web.dart
    │   ├── view/
    │   │   ├── auth_gate.dart
    │   │   └── login_view.dart
    │   └── widgets/auth_text_field.dart
    ├── badges/
    │   ├── controller/badge_controller.dart
    │   ├── models/badge_model.dart
    │   ├── repository/badge_repository.dart
    │   ├── view/badges_view.dart
    │   └── widgets/ (badge_card.dart, badge_progress.dart, special_badge.dart)
    ├── calendar/
    │   ├── controller/calendar_controller.dart
    │   ├── models/calendar_day_model.dart
    │   ├── view/calendar_view.dart
    │   └── widgets/ (calendar_day.dart, calendar_habit_item.dart)
    ├── cupboard/
    │   ├── controller/cupboard_controller.dart
    │   ├── models/cupboard_item_model.dart
    │   ├── repository/cupboard_repository.dart
    │   ├── view/cupboard_view.dart
    │   └── widgets/ (feeding_button.dart, food_inventory_card.dart)
    ├── habits/
    │   ├── controller/habit_controller.dart
    │   ├── models/ (habit_icon_helper.dart, habit_model.dart)
    │   ├── repository/habit_repository.dart
    │   ├── view/ (add_habit_view.dart, habits_view.dart)
    │   └── widgets/ (habit_card.dart, habit_color_picker.dart, habit_progress.dart)
    ├── home/
    │   ├── controller/home_controller.dart
    │   ├── view/home_view.dart
    │   └── widgets/ (habit_summary_card.dart, pet_preview_card.dart, welcome_dialog.dart)
    ├── market/
    │   ├── controller/market_controller.dart
    │   ├── models/food_model.dart
    │   ├── repository/market_repository.dart
    │   ├── view/market_view.dart
    │   └── widgets/ (food_card.dart, purchase_button.dart)
    ├── notifications/
    │   ├── controller/notification_controller.dart
    │   ├── models/notification_model.dart
    │   ├── view/notifications_view.dart
    │   └── widgets/notification_item_card.dart
    ├── pets/
    │   ├── controller/ (pet_animation_controller.dart, pet_controller.dart)
    │   ├── models/ (pet_growth_stage.dart, pet_model.dart)
    │   ├── repository/pet_repository.dart
    │   ├── view/ (pet_detail_view.dart, pet_selection_view.dart)
    │   └── widgets/ (home_pet_widget.dart, living_pet_painter.dart, pet_age_indicator.dart, pet_character.dart, pet_level_indicator.dart)
    └── profile/
        ├── controller/profile_controller.dart
        ├── view/ (edit_profile_view.dart, help_support_view.dart, legal_document_view.dart, profile_view.dart, settings_view.dart, upgrade_guest_view.dart)
        └── widgets/ (gender_birth_date_fields.dart, profile_stat_card.dart, settings_tile.dart)

test/
├── auth_test.dart
├── fake_auth_repository.dart
├── firestore_features_test.dart
├── in_memory_user_data_repository.dart
├── notifications_and_account_test.dart
└── widget_test.dart
```

## 4. Kod Kalite Standartları

1. **State Yönetimi:** Sayfa düzeyinde ağır `setState` kullanılmaz; iş mantığı `ChangeNotifier` controller'larında, yalnızca yerel form/animasyon durumu `StatefulWidget` içinde tutulur. Harici ağır state yönetim paketleri eklenmez.
2. **UI ve Performans:** Statik widget'larda `const` kullanılır; renk/stil tanımları tema dosyalarından alınır; `build` metotları küçük özel widget'lara bölünür (hedef ≤40 satır).
3. **Güvenlik ve Gizlilik:** Şifreler yerel depolamada veya Firestore'da saklanmaz; kişisel/test verisi ve gizli anahtarlar commit edilmez.

## 5. Geliştirme, Analiz ve Doğrulama Komutları

```bash
flutter pub get
flutter analyze            # 0 uyarı / 0 hata
flutter test               # 28/28 birim ve widget testi
flutter build apk --debug  # Android debug APK
flutter run
```

## 6. Test Kapsamı ve Test Edilmemiş Platformlar

- **Doğrulanan:** `flutter analyze` (0 sorun), `flutter test` (28/28 geçti), `flutter build apk --debug`, Android emülatör (`Medium_Phone_API_37.0`, API 37) üzerinde kayıt/giriş/profil/alışkanlık/gerçek bildirim teslimi/atomik market alışverişi/veri kalıcılığı/hesap izolasyonu/`Rozet`-`Jeton` tutarlılığı/güvenli hesap silme (yayınlanmış `firestore.rules` ile iki geçici test hesabı).
- **Test Edilmeyen / Yapılandırılmayan:** iOS, macOS, Windows ve Linux (`firebase_options.dart` içinde yapılandırılmadı); fiziksel Android cihaz; release imzalı APK. Web'de Firebase yapılandırılmıştır ve önceki Auth/Firestore kontrollerinde çalıştırılmıştır, ancak zamanlanmış yerel bildirimler Android/iOS'a özeldir.

## 7. Ajan Yanıt Standartları

- **Açıklamalar:** Türkçe, teknik terimlerin özünü bozmadan net ve doğrudan.
- **Değişiklik Sunumları:** Büyük dosyalarda tüm içerik yerine hedef satırlar/diff özeti.
- **Dosya Yolları:** Bahsedilen her dosya için tıklanabilir bağlantı.
- **Doğrulama:** Kod değişikliği sonrası `flutter analyze` ve `flutter test` çalıştırılır.
