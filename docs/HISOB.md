# Hisobni yoqish (Firebase)

Kod tayyor. `lib/core/firebase_config.dart` bo'sh turganda ilova hisobsiz ishlaydi va kirish tugmalari ko'rinmaydi. Quyidagi qiymatlar yozilgach hammasi yoqiladi.

## 1. Loyiha

1. https://console.firebase.google.com da loyiha oching (masalan, `fokus`). Analytics kerak emas.
2. **Authentication → Sign-in method**: `Email/Password`, `Google` va `Apple` ni yoqing.
3. **Authentication → Settings → User actions**: `Email enumeration protection` yoqilgan bo'lsin. **Password policy**: kamida 8 belgi.
4. **Authentication → Templates**: xatlarda ko'rinadigan nomni `FOKUS` qiling. Parol tiklash va tasdiqlash xatini Firebase yuboradi, SMTP kerak emas. Xat tili ilova tiliga qarab so'raladi; Firebase'da o'zbekcha shablon bo'lmasa, xat matnini shu yerda o'zingiz yozing.
5. **Firestore Database**: bazani `(default)` nomi bilan yarating, so'ng qoidalarni joylang: `firebase deploy --only firestore:rules` yoki `firestore.rules` matnini konsolga ko'chiring. **Qoidalarsiz chiqarmang**: foydalanuvchi ma'lumotini faqat shular himoya qiladi.

## 2. Android

1. Loyihaga Android ilova qo'shing: `uz.fokus.app`.
2. SHA-1 va SHA-256 izlarini kiriting: yuklash kaliti, sinov (debug) kaliti va **Play Console → App signing** dagi kalit. Oxirgisi bo'lmasa, Play'dan o'rnatilgan ilovada Google bilan kirish ishlamaydi.

```
cd android && ./gradlew signingReport
```

3. `google-services.json` dan: `current_key` → `_androidKey`, `mobilesdk_app_id` → `_androidAppId`, `project_number` → `_senderId`, `project_id` → `_projectId`, `client_type: 3` turgan `client_id` → `_webClientId`. Faylning o'zi loyihaga qo'shilmaydi.

## 3. iOS

1. Loyihaga iOS ilova qo'shing: `uz.fokus.app`.
2. `GoogleService-Info.plist` dan: `API_KEY` → `_iosKey`, `GOOGLE_APP_ID` → `_iosAppId`, `CLIENT_ID` → `_iosClientId`.
3. Apple Developer'da `uz.fokus.app` App ID'siga **Sign in with Apple** ni yoqing va profillarni yangilang. Apple qoidasi (4.8): Google bilan kirish bo'lsa, shunday muqobil ham bo'lishi kerak.
4. Firebase'dagi `Apple` bo'limiga Team ID, Key ID va `.p8` kalitini kiriting. Hisob o'chirilganda Apple ruxsatini bekor qilish shunga tayanadi.
5. Google'dan qaytish manzilini `ios/scripts/setup_ios.rb` o'zi qo'shadi.

Kalitlarni cheklash: Google Cloud → Credentials'da har bir API kalitni o'z ilovasiga (paket nomi + SHA-1, bundle ID) bog'lang. Bu qiymatlar maxfiy emas, ular ilova ichida baribir ko'rinadi.

## 4. Kompyuterda sinash (Firebase loyihasisiz)

```
firebase emulators:start --project demo-fokus
flutter test test/emulator_test.dart --dart-define=FIREBASE_EMULATOR=127.0.0.1
flutter run --dart-define=FIREBASE_EMULATOR=10.0.2.2
```

Yuborilgan xatlar o'rniga havolalar emulyator jurnalida chiqadi. Google va Apple bilan kirish haqiqiy loyiha va telefonda sinaladi.

## Qanday ishlaydi

- `lib/core/account.dart`: kirish, ro'yxatdan o'tish, parolni tiklash, tasdiqlash, chiqish, o'chirish.
- `lib/core/cloud.dart`: ma'lumotning hisobdagi nusxasi (`users/{uid}`, bitta matn). O'zgarishdan 4 soniya keyin yuboriladi; internet bo'lmasa kutadi. Ikki telefonda har xil o'zgarish bo'lsa, qaysi biri qolishini foydalanuvchi tanlaydi.
- Qattiq rejim paytida hisobdagi nusxa telefondagini almashtirmaydi.
