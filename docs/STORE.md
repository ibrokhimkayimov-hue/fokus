# Do'konlarga chiqarish

Ilova identifikatori: `uz.fokus.app` (Android va iOS). Birinchi yuklashdan keyin uni o'zgartirib bo'lmaydi.

## 1. Obuna mahsulotlari (ikkala do'konda bir xil ID)

| ID | Turi |
|---|---|
| `fokus_pro_monthly` | 1 oy, 29 000 so'm |
| `fokus_pro_3months` | 3 oy, 60 000 so'm |
| `fokus_pro_6months` | 6 oy, 119 000 so'm |
| `fokus_pro_yearly` | 1 yil, 199 000 so'm |

Hammasi avtomatik yangilanadi. Narx do'konda belgilanadi. Ilova narxni do'kondan oladi, kodda narx yo'q.

## 2. Google Play

1. Imzo kaliti yarating, `android/key.properties` ga yozing: `storeFile`, `storePassword`, `keyAlias`, `keyPassword`. Kalitning nusxasini xavfsiz joyda saqlang.
2. `flutter build appbundle --release`, natija: `build/app/outputs/bundle/release/app-release.aab`.
3. Play Console'da obunalarni yarating va to'lov profilini to'ldiring.
4. **Data safety:** yig'iladi, hisobga bog'langan, faqat ilova ishlashi uchun, uzatishda shifrlanadi, foydalanuvchi o'chira oladi: Email, Ism, User ID, Installed apps (faqat bloklash uchun tanlanganlari), Other user-generated content (reja, tarix). Uchinchi tomonga berilmaydi (Firebase xizmat ko'rsatuvchi).
   **Hisobni o'chirish havolasi:** `https://fokus.chustone.uz/delete-account`
5. **Foreground service (special use):** foydalanuvchi o'zi belgilagan sessiya, limit yoki jadval paytida tanlangan ilovalarni yopish. Google qisqa video so'raydi: sessiyani boshlash va bloklangan ilovani ochish.
6. **Maxfiylik siyosati:** `https://fokus.chustone.uz/privacy` (matn: `assets/legal/privacy.txt`).
7. **App access:** tekshiruvchiga sinov hisobi bering yoki hisobsiz ishlashini yozing.

Eslatma: iOS'dagi "Foydalanish shartlari" havolasi Apple'ning standart kelishuviga olib boradi.

## 3. App Store

1. Apple Developer'da uchta App ID yarating: `uz.fokus.app`, `uz.fokus.app.ActivityMonitor`, `uz.fokus.app.ShieldConfiguration`. Har biriga **Family Controls** va **App Groups** (`group.uz.fokus.app`) ni yoqing, birinchisiga yana **Sign in with Apple** ni.
2. **Family Controls (Distribution)** ruxsatini Apple'dan so'rang: https://developer.apple.com/contact/request/family-controls-distribution. So'rovni uchala App ID uchun alohida yuboring. Javob bir necha hafta cho'zilishi mumkin, shuning uchun bu ishni birinchi bo'lib boshlang.
3. App Store Connect'da obuna guruhi va yuqoridagi to'rtta mahsulotni yarating.
4. Mac shart emas: `.github/workflows/ios-release.yml` GitHub'dagi macOS'da yig'ib, TestFlight'ga yuklaydi. Kerakli GitHub sirlari:
   - `APP_STORE_CONNECT_KEY_ID`, `APP_STORE_CONNECT_ISSUER_ID`, `APP_STORE_CONNECT_KEY_P8`
   - `IOS_DIST_CERT_P12`, `IOS_DIST_CERT_PASSWORD` (base64)
   - Provisioning profillar App Store Connect'dan o'zi olinadi
5. **App Privacy:** Email, Name, User ID, Other User Content: hisobga bog'langan, kuzatuv uchun emas, App Functionality.
6. Mac'da ishlash uchun bir marta: `gem install xcodeproj && ruby ios/scripts/setup_ios.rb`.

## 4. Click va Payme (keyin)

Google Play to'lov qoidasi Play orqali tarqatilgan ilovada raqamli obunani Play Billing bilan sotishni talab qiladi. Tashqi to'lovga ruxsat berilgan davlatlar ro'yxati cheklangan (2026-yilda AQSh, Buyuk Britaniya, Yevropa va boshqa ayrim bozorlar). O'zbekiston uchun yakuniy holatni Play Console'dagi Payments policy'dan tekshiring.

Xavfsiz yo'l: saytdan tarqatiladigan alohida APK (`flavor`), Click/Payme va obunani tasdiqlaydigan kichik server. Play va App Store versiyasiga qo'shilmaydi.

## 5. Chiqarishdan oldin telefonda tekshirish

- Xiaomi, Samsung va yana bitta telefonda: bloklash, telefonni o'chirib yoqish, ekran o'chiq holda sessiya tugashi.
- iPhone'da (TestFlight): tanlash oynasi, sessiya, 15 daqiqadan qisqa sessiya, kunlik limit, reja.
- Sinov hisobi bilan obuna olish, bekor qilish va tiklash.
