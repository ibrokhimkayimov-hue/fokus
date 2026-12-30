# FOKUS

Telefondan o'zi belgilagan vaqtga cheklanish ilovasi. Android va iOS.

- [Tezis va spetsifikatsiya](docs/SPEC.md)
- [Master prompt](docs/PROMPT.md)
- [Hisobni yoqish: Google, email, parolni tiklash](docs/HISOB.md)
- [Do'konlarga chiqarish](docs/STORE.md)
- Sayt: `site/`, manzil https://fokus.chustone.uz. Maxfiylik matni o'zgarsa: `python tool/make_site.py`

```
flutter pub get
flutter run
flutter analyze && flutter test
cd android && ./gradlew :app:testDebugUnitTest
```

iOS'ni birinchi marta yig'ishdan oldin: `ruby ios/scripts/setup_ios.rb`.
Ikonkalar `logo.png` asosida: `python tool/make_icons.py`.
