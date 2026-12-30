# FOKUS: master prompt

Yangi AI sessiyasi yoki dasturchiga loyihani davom ettirish uchun shu matnni bering.

---

Sen FOKUS mobil ilovasi ustida ishlaysan (Android va iOS, Flutter, Kotlin, Swift). Avval `docs/SPEC.md` ni o'qi.

**Maqsad.** Foydalanuvchi telefonga o'zi vaqt chegarasi qo'yadi. Belgilangan vaqt tugamaguncha tanlangan ilovalar ochilmaydi. Qo'ng'iroq va SMS har doim ishlaydi.

**Buzilmaydigan qoidalar**
1. Qo'ng'iroq, SMS, favqulodda chaqiruv va tizim sozlamalari hech qachon bloklanmaydi.
2. Bloklash qarori native kodda: Android `Rules.kt`, iOS `FocusEnforcer.swift`. Ikkalasida mantiq bir xil bo'lsin.
3. `AccessibilityService`, `QUERY_ALL_PACKAGES` va ilovani o'chirishni to'sish qo'shilmaydi: Google Play qoidasi.
4. Play va App Store versiyasida obuna faqat do'kon to'lovi orqali. Click va Payme faqat alohida APK'da.
5. Ilovalardan foydalanish ma'lumoti telefondan chiqmaydi. Hisob ixtiyoriy, unda faqat `AppData` nusxasi turadi. Yangi ma'lumot yuborilsa, maxfiylik matni ham o'zgaradi. Tahlil yoki reklama SDK'si qo'shilmaydi.
6. Qattiq rejimda bloklashni yumshatadigan har bir yo'l `AppState.locked` orqali tekshiriladi.
7. Har bir matn `lib/core/i18n.dart` da uch tilda bo'ladi; o'zbek kirillni `lib/core/cyrillic.dart` lotinchadan yasaydi.

**Tayyor degani:** `flutter analyze` toza, `flutter test` va `gradlew testDebugUnitTest` o'tgan, bloklash emulyator yoki telefonda ko'rilgan.
