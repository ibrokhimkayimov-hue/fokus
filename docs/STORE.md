# Do'konlarga chiqarish

Ilova identifikatori: `uz.fokus.app` (Android va iOS). Birinchi yuklashdan keyin uni o'zgartirib bo'lmaydi.

## 1. Obuna mahsulotlari (ikkala do'konda bir xil ID)

| ID | Google Play | App Store (O'zbekiston, dollarda) |
|---|---|---|
| `fokus_pro_monthly` | 1 oy, 29 000 so'm | $2.39 |
| `fokus_pro_3months` | 3 oy, 60 000 so'm | $4.89 |
| `fokus_pro_6months` | 6 oy, 119 000 so'm | $9.69 |
| `fokus_pro_yearly` | 1 yil, 199 000 so'm | $16.00 |

App Store O'zbekistonda so'mni qo'llamaydi, shuning uchun eng yaqin dollar narxi tanlangan (2026-12-30).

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

**Holat (2026-12-30):** 1.0.1 ichki sinovda (sinovchilar: Play Console'dagi "FOKUS" ro'yxati, qo'shilish: https://play.google.com/apps/internaltest/4701633223004759614). Do'kon sahifasi (logo, banner, rasmlar, inglizcha va ruscha matn), kategoriya, aloqa va anketalarning bir qismi tayyor. Play do'kon sahifasida o'zbek tili yo'q. Qolgan: Sign in details (sinov hisobi), shundan keyin Target audience (13+) va Data safety'ni saqlash, Content ratings (IARC shartlari), trader holati, foreground service videosi, do'kon sahifasidagi "AI asset declaration".

Matnlar: `store/listing.md`. Rasmlar: `python tool/make_store.py`.

## 3. App Store

1. **Tayyor:** uchta App ID (`uz.fokus.app`, `uz.fokus.app.ActivityMonitor`, `uz.fokus.app.ShieldConfiguration`), App Group `group.uz.fokus.app` va Family Controls (Development va Distribution) yoqilgan.
2. **Tayyor:** App Store Connect'dagi ilova (6854046308), `FOKUS PRO` guruhi va to'rtta tarif (narx, davlatlar, inglizcha nom, tekshiruv rasmi), 1.0.1 sahifasi (iPhone va iPad rasmlari, matn, kategoriya). Tasdiqdan keyin qo'lda chiqariladi.
3. **Qolgan:** ilovaning o'zi (quyidagi GitHub sirlari kerak; logo ham o'sha bilan keladi), yosh toifasi, Content Rights, tekshiruvchi uchun aloqa va sinov hisobi, pullik ilovalar shartnomasi, bank va soliq (Business bo'limi, faqat hisob egasi).
4. Mac shart emas: `.github/workflows/ios-release.yml` GitHub'dagi macOS'da yig'ib, TestFlight'ga yuklaydi. Kerakli GitHub sirlari:
   - `APP_STORE_CONNECT_KEY_ID`, `APP_STORE_CONNECT_ISSUER_ID`, `APP_STORE_CONNECT_KEY_P8`
   - `IOS_DIST_CERT_P12`, `IOS_DIST_CERT_PASSWORD` (base64)
   - Provisioning profillar App Store Connect'dan o'zi olinadi
5. **App Privacy (e'lon qilingan):** Email, Name, User ID, Other User Content, Other Usage Data: hisobga bog'langan, kuzatuv uchun emas, App Functionality.
6. Mac'da ishlash uchun bir marta: `gem install xcodeproj && ruby ios/scripts/setup_ios.rb`.

## 4. Click va Payme (keyin)

Google Play to'lov qoidasi Play orqali tarqatilgan ilovada raqamli obunani Play Billing bilan sotishni talab qiladi. Tashqi to'lovga ruxsat berilgan davlatlar ro'yxati cheklangan (2026-yilda AQSh, Buyuk Britaniya, Yevropa va boshqa ayrim bozorlar). O'zbekiston uchun yakuniy holatni Play Console'dagi Payments policy'dan tekshiring.

Xavfsiz yo'l: saytdan tarqatiladigan alohida APK (`flavor`), Click/Payme va obunani tasdiqlaydigan kichik server. Play va App Store versiyasiga qo'shilmaydi.

## 5. Chiqarishdan oldin telefonda tekshirish

- Xiaomi, Samsung va yana bitta telefonda: bloklash, telefonni o'chirib yoqish, ekran o'chiq holda sessiya tugashi.
- iPhone'da (TestFlight): tanlash oynasi, sessiya, 15 daqiqadan qisqa sessiya, kunlik limit, reja.
- Sinov hisobi bilan obuna olish, bekor qilish va tiklash.

## 6. Boshqaruv paneli

`https://fokus.chustone.uz/admin`: hisoblar soni, 30 kunlik o'sish, qidirish, PRO sovg'a qilish, bloklash, parolni tiklash xati, o'chirish, CSV. Kod: `admin/`, sinov: `node --test admin/server.test.mjs`.

- Serverda: `/opt/fokus-admin` (kod), `/etc/fokus-admin` (login, parol xeshi, Firebase kaliti; faqat root o'qiydi), xizmat `fokus-admin` (`deploy/fokus-admin.service`).
- Yangilash: `scp admin/{server.mjs,index.html,app.js,admin.css} root@SERVER:/opt/fokus-admin/`, keyin `systemctl restart fokus-admin`.
- Parolni almashtirish (serverda): `cd /opt/fokus-admin && read -rs P && printf %s "$P" | node server.mjs hash`, natijani `/etc/fokus-admin/env` dagi `ADMIN_HASH=` ga yozib, xizmatni qayta ishga tushiring.
- PRO sovg'a: muddat Firebase hisobining `proUntil` belgisiga yoziladi, ilova (1.0.1 dan) ochilganda yoki qayta ko'ringanda o'qiydi. Hisobi yo'q odamga sovg'a qilib bo'lmaydi.
- Tushum va obunalar panelda yo'q, ular Play Console va App Store Connect'da.
