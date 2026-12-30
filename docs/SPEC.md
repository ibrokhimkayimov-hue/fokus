# FOKUS: tezis va texnik spetsifikatsiya

## Tezis

Odamlar telefonda rejalashtirmagan vaqtini o'tkazadi. Iroda kuchi yetarli emas, chunki chalg'ituvchi ilova bir bosishda ochiladi. FOKUS qarorni oldindan, xotirjam paytda qabul qildiradi: foydalanuvchi vaqtni o'zi belgilaydi, keyin telefon shu qarorga amal qiladi. Belgilangan vaqt tugamaguncha tanlangan ilovalar ochilmaydi, qo'ng'iroq va SMS esa doim ishlaydi.

Shior: **"Kamroq scroll, ko'proq hayot!"**

## Asosiy imkoniyatlar

| Imkoniyat | Ishlashi |
|---|---|
| Fokus sessiyasi | 25 daqiqa, 1 soat, 2 soat yoki 5 daqiqadan 12 soatgacha. Tanlangan ilovalar yopiladi |
| Qattiq rejim | Sessiya tugamaguncha pauza, to'xtatish va bloklash sozlamalarini yumshatish mumkin emas |
| To'liq detoks (PRO) | Qo'ng'iroq, SMS, sozlamalar va bosh ekrandan boshqa hamma ilova yopiladi |
| Kunlik limit | Masalan, Instagram kuniga 30 daqiqa. Limit tugagach ilova ertagacha yopiladi |
| Reja va jadval | Dars, kitob, sport. Vaqti kelganda bloklash o'zi yoqiladi va eslatma keladi |
| Statistika | Kun, hafta, oy (PRO). O'tgan haftaga nisbatan foiz |
| Yutuqlar | 3, 7, 14, 30, 90 kun ketma-ket fokus va "Intizom ustasi" (100 sessiya) |
| Hisob | Google, Apple (iOS), email. Parolni tiklash, emailni tasdiqlash, chiqish, hisobni o'chirish. Hisobsiz ham ishlaydi |
| Sozlamalar | Til (o'zbek lotin, o'zbek kirill, rus, ingliz), mavzu, motivatsion xabarlar, zaxira nusxa |

Bepul: 3 ta bloklangan ilova, 1 ta kunlik limit, cheksiz sessiya, qattiq rejim, reja. PRO: cheksiz ilova va limit, to'liq detoks, oylik statistika.

## Arxitektura

- **Flutter** interfeysi, holati va mantig'i bitta kodda. Hisob ixtiyoriy: Google, Apple (iOS) yoki email orqali, parolni xat bilan tiklash. Hisob bo'lsa, reja, sozlama va fokus tarixi Firebase'da nusxalanadi ([HISOB.md](HISOB.md)). O'z serverimiz yo'q.
- **Haqiqat manbai native tomonda.** Bloklash Flutter yopiq bo'lganda ham ishlaydi. Dart faqat konfiguratsiya yuboradi va holatni o'qiydi (`uz.fokus/blocker` kanali).
- **Android:** foreground service `UsageStatsManager` orqali old plandagi ilovani kuzatadi va ustidan to'liq ekranli oyna chiqaradi. `AccessibilityService` ishlatilmaydi.
- **iOS 16+:** Family Controls (individual), ManagedSettings shield, DeviceActivity monitor. Shield'ni tizim ushlab turadi, ilova yopiq bo'lsa ham.
- Sessiya vaqti Android'da `elapsedRealtime` bilan o'lchanadi, ya'ni soatni oldinga surish sessiyani tugatmaydi.

## Platforma chegaralari

1. **Qattiq rejimni 100% yengib bo'lmas qilish mumkin emas.** Android'da foydalanuvchi tizim sozlamalaridan ruxsatni olib tashlashi yoki ilovani o'chirishi mumkin. Buni to'sish Google Play qoidasiga zid. iOS'da qattiq sessiya paytida ilovani o'chirish taqiqlanadi, ammo Screen Time ruxsatini sozlamalardan bekor qilish mumkin.
2. **iOS ilovalar ro'yxatini bermaydi.** Foydalanuvchi ilovalarni Apple'ning o'z tanlash oynasidan belgilaydi. Shu sabab ekran Android'dagidan farq qiladi.
3. **iOS foydalanish vaqtini ilovaga bermaydi.** iOS statistikasi fokus vaqtini ko'rsatadi.
4. **Click va Payme Google Play'dagi versiyada raqamli obuna uchun mumkin emas.** Ular faqat saytdan tarqatiladigan alohida APK uchun, server bilan qo'shiladi.

## Dizayn

Asos: berilgan maket va `logo.png`. Ranglar logotipdan: to'q ko'k `#031244`, indigo `#6058FE`, yashil `#4AF3B7`. Shrift: Inter. Qorong'i mavzu asosiy, yorug' mavzu ham bor.

- Indigo: harakat va tanlov. Yashil: yoqilgan yoki bajarilgan. Boshqa ma'noda ishlatilmaydi.
- Eng kichik bosish maydoni 48 dp, matn tizim shrift o'lchamiga moslashadi.
