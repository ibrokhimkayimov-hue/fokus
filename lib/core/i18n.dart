import 'cyrillic.dart';

/// A key of [languages]; set by AppState.
String language = 'uz';

const languages = {'uz': 'O‘zbekcha', 'uz-Cyrl': 'Ўзбекча', 'ru': 'Русский', 'en': 'English'};

/// The text for [key] in the current [language]; `{name}` parts are filled from [args].
String t(String key, [Map<String, Object> args = const {}]) {
  if (language == 'uz-Cyrl') return _fill(_cyrillic[key] ??= _abbreviations[key] ?? toCyrillic(texts[key]?[0] ?? key), args);
  final row = texts[key];
  assert(row != null, 'missing text: $key');
  return _fill(row?[const {'uz': 0, 'ru': 1, 'en': 2}[language] ?? 0] ?? key, args);
}

final _cyrillic = <String, String>{};

/// Short forms follow the Cyrillic words, not the Latin letters.
const _abbreviations = {
  'days': 'Ду Се Чо Па Жу Ша Як',
  'months': 'янв фев мар апр май июн июл авг сен окт ноя дек',
};

String _fill(String text, Map<String, Object> args) =>
    args.entries.fold(text, (out, e) => out.replaceAll('{${e.key}}', '${e.value}'));

/// A text that comes in Uzbek Latin from elsewhere, in the alphabet the user chose.
String inScript(String text) => language == 'uz-Cyrl' ? toCyrillic(text) : text;

/// Flutter and Firebase know the language only, not the alphabet.
String get languageCode => language.split('-').first;

/// `1 soat 25 daqiqa`; anything under a minute is `0 daqiqa`.
String duration(int ms) {
  final minutes = ms ~/ 60000;
  final h = minutes ~/ 60, m = minutes % 60;
  return [if (h > 0) t('hours', {'n': h}), if (m > 0 || h == 0) t('minutes', {'n': m})].join(' ');
}

/// `01:25:00`, rounded up so a countdown reaches zero only at the end.
String hms(int ms) {
  final s = (ms + 999) ~/ 1000;
  return [s ~/ 3600, s ~/ 60 % 60, s % 60].map((v) => v.toString().padLeft(2, '0')).join(':');
}

String clock(int minutes) =>
    '${(minutes ~/ 60 % 24).toString().padLeft(2, '0')}:${(minutes % 60).toString().padLeft(2, '0')}';

String weekday(int day) => t('days').split(' ')[day - 1];
String dayMonth(DateTime d) => '${d.day}-${t('months').split(' ')[d.month - 1]}';

/// key: [uz, ru, en]
const texts = <String, List<String>>{
  // General
  'tagline': ['Vaqtingizni nazorat qiling,\nmaqsadlaringizga yeting!', 'Управляйте временем,\nдостигайте целей!', 'Take control of your time,\nreach your goals!'],
  'hours': ['{n} soat', '{n} ч', '{n} h'],
  'minutes': ['{n} daqiqa', '{n} мин', '{n} min'],
  'days': ['Du Se Ch Pa Ju Sh Ya', 'Пн Вт Ср Чт Пт Сб Вс', 'Mo Tu We Th Fr Sa Su'],
  'months': ['yan fev mar apr may iyn iyl avg sen okt noy dek', 'янв фев мар апр мая июн июл авг сен окт ноя дек', 'Jan Feb Mar Apr May Jun Jul Aug Sep Oct Nov Dec'],
  'today': ['Bugun', 'Сегодня', 'Today'],
  'save': ['Saqlash', 'Сохранить', 'Save'],
  'cancel': ['Bekor qilish', 'Отмена', 'Cancel'],
  'delete': ['O‘chirish', 'Удалить', 'Delete'],
  'continue': ['Davom etish', 'Продолжить', 'Continue'],
  'back': ['Orqaga', 'Назад', 'Back'],
  'ok': ['Tushunarli', 'Понятно', 'Got it'],
  'failed': ['Amal bajarilmadi. Qayta urinib ko‘ring.', 'Не получилось. Попробуйте ещё раз.', 'That didn’t work. Please try again.'],
  'lockedNote': ['Qattiq rejim yoqilgan. Belgilangan vaqt tugagach o‘zgartira olasiz.', 'Включён строгий режим. Изменить можно, когда время закончится.', 'Strict mode is on. You can change this once the time is up.'],

  // Welcome and onboarding
  'start': ['Boshlash', 'Начать', 'Start'],
  'restoreBackup': ['Zaxira nusxadan tiklash', 'Восстановить из копии', 'Restore from a backup'],
  'skip': ['O‘tkazib yuborish', 'Пропустить', 'Skip'],
  'ob1Title': ['O‘zingizga vaqt ajrating', 'Найдите время для себя', 'Make time for yourself'],
  'ob1Body': ['Dars o‘qing, kitob mutolaa qiling, oilangiz davrasida bo‘ling. Telefon kutib turadi.', 'Учитесь, читайте, будьте с семьёй. Телефон подождёт.', 'Study, read, be with your family. The phone can wait.'],
  'ob2Title': ['Vaqtni o‘zingiz belgilaysiz', 'Время задаёте вы', 'You set the time'],
  'ob2Body': ['Tanlagan ilovalaringiz belgilangan vaqt tugamaguncha ochilmaydi. Qo‘ng‘iroq va SMS doim ishlaydi.', 'Выбранные приложения не откроются, пока время не выйдет. Звонки и SMS работают всегда.', 'The apps you pick stay closed until the time is up. Calls and SMS always work.'],
  'ob3Title': ['Natijani ko‘rib boring', 'Следите за результатом', 'See your progress'],
  'ob3Body': ['Statistika va yutuqlar odatni mustahkamlashga yordam beradi. Reklama yo‘q.', 'Статистика и награды помогут закрепить привычку. Никакой рекламы.', 'Statistics and badges help the habit stick. No ads.'],
  'nameTitle': ['Ismingiz nima?', 'Как вас зовут?', 'What’s your name?'],
  'nameHint': ['Ismingiz', 'Ваше имя', 'Your name'],

  // Account
  'account': ['Hisob', 'Аккаунт', 'Account'],
  'signUp': ['Ro‘yxatdan o‘tish', 'Регистрация', 'Sign up'],
  'signIn': ['Kirish', 'Вход', 'Sign in'],
  'signUpOrIn': ['Kirish yoki ro‘yxatdan o‘tish', 'Войти или зарегистрироваться', 'Sign in or sign up'],
  'signUpHead': ['Hisob yarating', 'Создайте аккаунт', 'Create your account'],
  'signInHead': ['Xush kelibsiz!', 'С возвращением!', 'Welcome back!'],
  'authWhy': ['Rejangiz va natijalaringiz hisobda saqlanadi, telefon almashsa ham yo‘qolmaydi.', 'План и результаты хранятся в аккаунте и не пропадут при смене телефона.', 'Your plan and results are kept in your account, even when you change phones.'],
  'withGoogle': ['Google bilan davom etish', 'Продолжить с Google', 'Continue with Google'],
  'withApple': ['Apple bilan davom etish', 'Продолжить с Apple', 'Continue with Apple'],
  'or': ['yoki', 'или', 'or'],
  'email': ['Email', 'Эл. почта', 'Email'],
  'password': ['Parol', 'Пароль', 'Password'],
  'passwordRule': ['Kamida 8 ta belgi', 'Не менее 8 символов', 'At least 8 characters'],
  'passwordEmpty': ['Parolni kiriting', 'Введите пароль', 'Enter your password'],
  'passwordAsk': ['Parolingizni kiriting', 'Введите ваш пароль', 'Enter your password'],
  'showPassword': ['Parolni ko‘rsatish', 'Показать пароль', 'Show password'],
  'hidePassword': ['Parolni yashirish', 'Скрыть пароль', 'Hide password'],
  'forgot': ['Parolni unutdingizmi?', 'Забыли пароль?', 'Forgot password?'],
  'haveAccount': ['Hisobingiz bormi? Kirish', 'Уже есть аккаунт? Войти', 'Have an account? Sign in'],
  'noAccount': ['Hisobingiz yo‘qmi? Ro‘yxatdan o‘ting', 'Нет аккаунта? Зарегистрируйтесь', 'No account? Sign up'],
  'withoutAccount': ['Hisobsiz davom etish', 'Продолжить без аккаунта', 'Continue without an account'],
  'resetTitle': ['Parolni tiklash', 'Восстановление пароля', 'Reset password'],
  'resetBody': ['Emailingizni yozing. Yangi parol qo‘yish uchun havola yuboramiz.', 'Введите почту. Мы пришлём ссылку для нового пароля.', 'Enter your email. We’ll send a link to set a new password.'],
  'resetSent': ['{email} manzilida hisob bo‘lsa, xat yubordik. Xatdagi havola orqali yangi parol qo‘ying. Xat ko‘rinmasa, spam papkasini tekshiring.', 'Если для {email} есть аккаунт, мы отправили письмо. Задайте новый пароль по ссылке. Нет письма? Проверьте спам.', 'If {email} has an account, we’ve sent a mail. Set a new password with its link. Can’t see it? Check spam.'],
  'sendLink': ['Havola yuborish', 'Отправить ссылку', 'Send link'],
  'sendAgain': ['Qayta yuborish', 'Отправить ещё раз', 'Send again'],
  'backToSignIn': ['Kirishga qaytish', 'Вернуться ко входу', 'Back to sign in'],
  'verified': ['Email tasdiqlangan', 'Почта подтверждена', 'Email confirmed'],
  'notVerified': ['Email tasdiqlanmagan', 'Почта не подтверждена', 'Email not confirmed'],
  'verifyTitle': ['Emailni tasdiqlang', 'Подтвердите почту', 'Confirm your email'],
  'verifyBody': ['Xatdagi havolani oching, keyin shu yerga bosing. Xat kelmagan bo‘lsa, qayta yuboramiz.', 'Откройте ссылку из письма и нажмите сюда. Если письма нет, отправим ещё раз.', 'Open the link in the mail, then tap here. If there’s no mail, we’ll send it again.'],
  'verifySent': ['{email} manziliga tasdiqlash xati yuborildi', 'Письмо отправлено на {email}', 'Confirmation mail sent to {email}'],
  'appleAccount': ['Apple hisobi', 'Аккаунт Apple', 'Apple account'],
  'cloudTitle': ['Ma’lumotlar hisobda', 'Данные в аккаунте', 'Data in your account'],
  'cloud_saved': ['Saqlangan', 'Сохранены', 'Saved'],
  'cloud_saving': ['Saqlanmoqda…', 'Сохраняются…', 'Saving…'],
  'cloud_waiting': ['Internet kutilmoqda. Qayta urinish uchun bosing.', 'Ждём интернет. Нажмите, чтобы повторить.', 'Waiting for internet. Tap to try again.'],
  'copyAsk': ['Qaysi ma’lumot qolsin?', 'Какие данные оставить?', 'Which data should stay?'],
  'copyAccount': ['Hisobdagi (telefondagi almashtiriladi)', 'Из аккаунта (на телефоне заменятся)', 'From the account (replaces this phone’s)'],
  'copyPhone': ['Shu telefondagi (hisobdagi almashtiriladi)', 'С этого телефона (в аккаунте заменятся)', 'From this phone (replaces the account’s)'],
  'copyWaiting': ['Hisob va telefondagi ma’lumot har xil. Tanlash uchun bosing.', 'Данные в аккаунте и на телефоне разные. Нажмите, чтобы выбрать.', 'The account and this phone differ. Tap to choose.'],
  'changePassword': ['Parolni almashtirish', 'Сменить пароль', 'Change password'],
  'changePasswordBody': ['{email} manziliga yangi parol qo‘yish havolasi yuboriladi.', 'На {email} придёт ссылка для нового пароля.', 'A link to set a new password goes to {email}.'],
  'signOut': ['Hisobdan chiqish', 'Выйти из аккаунта', 'Sign out'],
  'signOutBody': ['Ma’lumotlaringiz telefonda ham, hisobda ham qoladi.', 'Данные останутся и на телефоне, и в аккаунте.', 'Your data stays on the phone and in the account.'],
  'signOutUnsent': ['Oxirgi o‘zgarishlar hisobga yuborilmadi. Chiqsangiz, ular faqat shu telefonda qoladi.', 'Последние изменения не отправлены в аккаунт. Если выйти, они останутся только на этом телефоне.', 'Your latest changes haven’t reached the account. If you sign out, they stay on this phone only.'],
  'deleteAccount': ['Hisobni o‘chirish', 'Удалить аккаунт', 'Delete account'],
  'deleteAccountBody': ['Hisob va undagi ma’lumot butunlay o‘chadi, qaytarib bo‘lmaydi. Telefondagi ma’lumot qoladi. Obunani do‘kondan alohida bekor qiling.', 'Аккаунт и данные в нём удалятся навсегда. Данные на телефоне останутся. Подписку отмените отдельно в магазине.', 'The account and its data are deleted for good. This phone’s data stays. Cancel a subscription separately in the store.'],
  'accountDeleted': ['Hisob o‘chirildi', 'Аккаунт удалён', 'Account deleted'],
  'authWrong': ['Email yoki parol noto‘g‘ri', 'Неверная почта или пароль', 'Wrong email or password'],
  'authTaken': ['Bu email bilan hisob bor. Kiring yoki parolni tiklang.', 'Аккаунт с этой почтой уже есть. Войдите или восстановите пароль.', 'This email already has an account. Sign in or reset the password.'],
  'authOther': ['Bu email boshqa usul bilan ro‘yxatdan o‘tgan. O‘sha usul bilan kiring.', 'Эта почта зарегистрирована другим способом. Войдите им.', 'This email is registered another way. Sign in that way.'],
  'authEmail': ['Email manzilini to‘g‘ri yozing', 'Введите правильный адрес почты', 'Enter a valid email address'],
  'authWeak': ['Parol kamida 8 ta belgidan iborat bo‘lsin', 'Пароль должен быть не короче 8 символов', 'Use a password of at least 8 characters'],
  'authDisabled': ['Bu hisob o‘chirib qo‘yilgan', 'Этот аккаунт отключён', 'This account is disabled'],
  'authMany': ['Urinishlar ko‘payib ketdi. Birozdan keyin qayta urinib ko‘ring.', 'Слишком много попыток. Попробуйте позже.', 'Too many tries. Please wait a little.'],
  'authNetwork': ['Internet aloqasini tekshiring', 'Проверьте интернет', 'Check your internet connection'],
  'authGoogle': ['Google orqali kirib bo‘lmadi. Qayta urining yoki email bilan kiring.', 'Не удалось войти через Google. Попробуйте ещё раз или войдите по почте.', 'Google sign-in didn’t work. Try again or use your email.'],

  // Permissions
  'permTitle': ['Bloklash uchun ruxsatlar', 'Разрешения для блокировки', 'Permissions for blocking'],
  'permBody': ['FOKUS qaysi ilova ochiqligini faqat bloklash va statistika uchun ko‘radi. Bu ma’lumot telefoningizdan chiqmaydi.', 'FOKUS видит, какое приложение открыто, только для блокировки и статистики. Эти данные не покидают телефон.', 'FOKUS sees which app is open only to block it and to show statistics. This data never leaves your phone.'],
  'permUsage': ['Foydalanish ma’lumotlari', 'Доступ к истории использования', 'Usage access'],
  'permUsageBody': ['Qaysi ilova ochilganini va unda qancha vaqt o‘tganini bilish uchun', 'Чтобы знать, какое приложение открыто и сколько времени в нём проведено', 'To know which app is open and how long it was used'],
  'permOverlay': ['Boshqa ilovalar ustida ko‘rsatish', 'Поверх других приложений', 'Display over other apps'],
  'permOverlayBody': ['Bloklangan ilova ustida FOKUS oynasini chiqarish uchun', 'Чтобы показать экран FOKUS поверх заблокированного приложения', 'To show the FOKUS screen over a blocked app'],
  'permNotify': ['Bildirishnomalar', 'Уведомления', 'Notifications'],
  'permNotifyBody': ['Reja eslatmalari va sessiya tugagani haqida xabar uchun', 'Для напоминаний о плане и сообщения о конце сессии', 'For plan reminders and the end of a session'],
  'permScreenTime': ['Ekran vaqti (Screen Time)', 'Экранное время', 'Screen Time'],
  'permScreenTimeBody': ['Tanlagan ilovalaringizni Apple’ning o‘z tizimi orqali yopish uchun', 'Чтобы закрывать выбранные приложения средствами Apple', 'To close the apps you pick with Apple’s own system'],
  'permApp': ['Batareya va avtomatik ishga tushish', 'Батарея и автозапуск', 'Battery and autostart'],
  'permAppBody': ['Xiaomi, Oppo, Vivo telefonlarida cheklovni olib tashlang, aks holda tizim FOKUS’ni to‘xtatib qo‘yishi mumkin', 'На Xiaomi, Oppo, Vivo снимите ограничения, иначе система может остановить FOKUS', 'On Xiaomi, Oppo and Vivo phones remove the limits, or the system may stop FOKUS'],
  'allow': ['Ruxsat berish', 'Разрешить', 'Allow'],
  'allowed': ['Berilgan', 'Разрешено', 'Allowed'],
  'open': ['Ochish', 'Открыть', 'Open'],
  'permMissing': ['Bloklash ishlashi uchun ruxsat bering', 'Дайте разрешение, чтобы блокировка работала', 'Allow access so that blocking works'],

  // Tabs
  'tabHome': ['Bosh sahifa', 'Главная', 'Home'],
  'tabApps': ['Ilovalar', 'Приложения', 'Apps'],
  'tabStats': ['Statistika', 'Статистика', 'Stats'],
  'tabPlan': ['Reja', 'План', 'Plan'],
  'tabProfile': ['Profil', 'Профиль', 'Profile'],

  // Home and session
  'hello': ['Assalomu alaykum,', 'Здравствуйте,', 'Hello,'],
  'friend': ['do‘stim', 'друг', 'friend'],
  'focusMode': ['Fokus rejimi', 'Режим фокуса', 'Focus mode'],
  'focusModeBody': ['Diqqatni jamlang va chalg‘ituvchilarni cheklang', 'Сосредоточьтесь и ограничьте отвлекающее', 'Concentrate and limit distractions'],
  'session': ['Fokus sessiyasi', 'Сессия фокуса', 'Focus session'],
  'timeLeft': ['Qolgan vaqt', 'Осталось', 'Time left'],
  'timeSet': ['Belgilangan vaqt', 'Заданное время', 'Time set'],
  'paused': ['Pauza', 'Пауза', 'Paused'],
  'custom': ['Maxsus', 'Своё', 'Custom'],
  'customTitle': ['Qancha vaqt fokusda bo‘lasiz?', 'Сколько времени в фокусе?', 'How long will you focus?'],
  'currentGoal': ['Hozirgi maqsad', 'Текущая цель', 'Current goal'],
  'goal_study': ['Dars o‘qish', 'Учёба', 'Study'],
  'goal_reading': ['Kitob o‘qish', 'Чтение', 'Reading'],
  'goal_work': ['Ish', 'Работа', 'Work'],
  'goal_sport': ['Sport', 'Спорт', 'Sport'],
  'goal_language': ['Til o‘rganish', 'Изучение языка', 'Learn a language'],
  'goal_family': ['Oila davrasida', 'Время с семьёй', 'Family time'],
  'goal_rest': ['Dam olish', 'Отдых', 'Rest'],
  'goal_other': ['Boshqa ish', 'Другое дело', 'Something else'],
  'strict': ['Qattiq rejim', 'Строгий режим', 'Strict mode'],
  'strictBody': ['Vaqt tugamaguncha to‘xtatib bo‘lmaydi', 'Нельзя остановить до конца времени', 'Can’t be stopped until the time is up'],
  'strictAsk': ['Qattiq rejimda boshlaysizmi?', 'Начать в строгом режиме?', 'Start in strict mode?'],
  'strictAskBody': ['{time} davomida sessiyani to‘xtatib yoki bloklashni o‘chirib bo‘lmaydi. Qo‘ng‘iroq va SMS ishlayveradi.', 'В течение {time} нельзя остановить сессию или снять блокировку. Звонки и SMS продолжат работать.', 'For {time} you can’t stop the session or lift the blocking. Calls and SMS keep working.'],
  'detox': ['To‘liq detoks', 'Полный детокс', 'Full detox'],
  'detoxBody': ['Qo‘ng‘iroq va SMS’dan boshqa hammasi yopiladi', 'Закрывается всё, кроме звонков и SMS', 'Everything closes except calls and SMS'],
  'noApps': ['Qaysi ilovalar bloklanishini tanlang', 'Выберите, что блокировать', 'Choose which apps to block'],
  'strictRunning': ['Qattiq rejim: vaqt tugaguncha ochilmaydi', 'Строгий режим: закрыто до конца времени', 'Strict mode: closed until the time is up'],
  'focusOn': ['Fokus rejimi faol', 'Режим фокуса активен', 'Focus mode is on'],
  'pause': ['Pauza', 'Пауза', 'Pause'],
  'resume': ['Davom ettirish', 'Продолжить', 'Resume'],
  'stop': ['To‘xtatish', 'Остановить', 'Stop'],
  'stopAsk': ['Sessiyani to‘xtatasizmi?', 'Остановить сессию?', 'Stop the session?'],
  'stopAskBody': ['Bu sessiya ketma-ketlikka qo‘shilmaydi.', 'Эта сессия не войдёт в серию.', 'This session won’t count towards your streak.'],
  'wellDone': ['Barakalla!', 'Отлично!', 'Well done!'],
  'wellDoneBody': ['{time} fokusda bo‘ldingiz', 'Вы были в фокусе {time}', 'You stayed focused for {time}'],
  'streakNow': ['Ketma-ket {n} kun', 'Дней подряд: {n}', '{n} days in a row'],
  'close': ['Yopish', 'Закрыть', 'Close'],

  // Native block screen and notifications
  'blockTitle': ['Bu ilova hozir yopiq', 'Приложение сейчас закрыто', 'This app is closed for now'],
  'blockButton': ['Bosh ekranga qaytish', 'На главный экран', 'Back to the home screen'],
  'sessionBody': ['Fokus sessiyasi davom etmoqda.\nQolgan vaqt: {time}', 'Идёт сессия фокуса.\nОсталось: {time}', 'A focus session is running.\nTime left: {time}'],
  'sessionBodyShort': ['Fokus sessiyasi davom etmoqda.', 'Идёт сессия фокуса.', 'A focus session is running.'],
  'scheduleBody': ['Hozir rejangizdagi ish vaqti.', 'Сейчас время дела из вашего плана.', 'It’s time for something in your plan.'],
  'limitBody': ['Bugungi limit tugadi. Ertaga yana ochiladi.', 'Лимит на сегодня исчерпан. Откроется завтра.', 'Today’s limit is used up. It opens again tomorrow.'],
  'doneTitle': ['Sessiya tugadi, barakalla!', 'Сессия завершена, отлично!', 'Session complete, well done!'],
  'doneBody': ['Natijangizni FOKUS’da ko‘ring.', 'Посмотрите результат в FOKUS.', 'See your result in FOKUS.'],
  'guardTitle': ['FOKUS yoqilgan', 'FOKUS включён', 'FOKUS is on'],
  'guardBody': ['Tanlangan ilovalar cheklangan', 'Выбранные приложения ограничены', 'The chosen apps are limited'],
  'reminders': ['Eslatmalar', 'Напоминания', 'Reminders'],
  'planStarts': ['Rejangizdagi vaqt keldi.', 'Пора начинать дело из плана.', 'It’s time for your plan.'],
  'quote1': ['Kamroq scroll, ko‘proq hayot!', 'Меньше скролла, больше жизни!', 'Less scrolling, more living!'],
  'quote2': ['Bugungi bir soat ertangi natijaga aylanadi.', 'Один час сегодня станет результатом завтра.', 'One hour today becomes tomorrow’s result.'],
  'quote3': ['Kitobning bir sahifasi ham oldinga qadam.', 'Даже одна страница книги — шаг вперёд.', 'Even one page of a book is a step forward.'],
  'quote4': ['Yaqinlaringiz ekrandan muhimroq.', 'Близкие важнее экрана.', 'Your people matter more than a screen.'],
  'quote5': ['Boshlash eng qiyin qism. Qolgani osonroq.', 'Труднее всего начать. Дальше легче.', 'Starting is the hardest part. The rest is easier.'],
  'quote6': ['Intizom har kuni kichik tanlovdan quriladi.', 'Дисциплина строится из маленьких решений.', 'Discipline is built from small daily choices.'],
  'quote7': ['Vaqtingizni o‘zingiz boshqaring.', 'Управляйте своим временем сами.', 'Be the one who runs your time.'],

  // Apps
  'appsTitle': ['Ilovalarni bloklash', 'Блокировка приложений', 'Block apps'],
  'recommended': ['Tavsiya etilgan', 'Рекомендуемые', 'Recommended'],
  'all': ['Barchasi', 'Все', 'All'],
  'searchApps': ['Ilova qidirish', 'Найти приложение', 'Search apps'],
  'noAppsFound': ['Ilova topilmadi', 'Ничего не найдено', 'No apps found'],
  'noLimit': ['Limit yo‘q', 'Без лимита', 'No limit'],
  'perDay': ['Kuniga {time}', '{time} в день', '{time} a day'],
  'limitUsed': ['Bugungi limit tugadi', 'Лимит на сегодня исчерпан', 'Today’s limit is used up'],
  'setLimit': ['Kunlik limit', 'Дневной лимит', 'Daily limit'],
  'limitFor': ['{app}: kunlik limit', '{app}: дневной лимит', '{app}: daily limit'],
  'appsHint': ['Yoqilgan ilovalar fokus vaqtida ochilmaydi. Limit qo‘yish uchun ilova ustiga bosing.', 'Включённые приложения не откроются во время фокуса. Нажмите на приложение, чтобы задать лимит.', 'Apps switched on won’t open during focus. Tap an app to set a daily limit.'],
  'iosTooMany': [
    'Ko‘pi bilan 50 ta ilova tanlang. Ko‘proq kerak bo‘lsa, butun toifani tanlang.',
    'Выберите не более 50 приложений. Если нужно больше, выберите целую категорию.',
    'Choose at most 50 apps. For more, choose a whole category.',
  ],
  'freeApps': ['Bepul tarifda 3 tagacha ilova', 'Бесплатно — до 3 приложений', 'Up to 3 apps on the free plan'],
  'iosBlocked': ['Fokusda yopiladigan ilovalar', 'Закрыты во время фокуса', 'Closed during focus'],
  'iosBlockedBody': ['Sessiya va reja vaqtida ochilmaydi', 'Не откроются во время сессии и плана', 'Won’t open during sessions and plans'],
  'iosLimited': ['Kunlik limitli ilovalar', 'Приложения с дневным лимитом', 'Apps with a daily limit'],
  'iosLimitedBody': ['Birgalikda sarflangan vaqt limitga yetsa, ertagacha yopiladi', 'Закроются до завтра, когда общее время достигнет лимита', 'They close until tomorrow once their combined time hits the limit'],
  'iosAllowed': ['Detoksda ochiq qoladiganlar', 'Открыты во время детокса', 'Open during a detox'],
  'iosAllowedBody': ['Telefon va Xabarlar ilovasini shu yerda belgilang', 'Отметьте здесь «Телефон» и «Сообщения»', 'Pick Phone and Messages here'],
  'chosen': ['Tanlangan: {n}', 'Выбрано: {n}', 'Chosen: {n}'],
  'choose': ['Tanlash', 'Выбрать', 'Choose'],

  // Stats
  'day': ['Kun', 'День', 'Day'],
  'week': ['Hafta', 'Неделя', 'Week'],
  'month': ['Oy', 'Месяц', 'Month'],
  'phoneTime': ['Telefon foydalanish vaqti', 'Время в телефоне', 'Phone use'],
  'focusTime': ['Fokus vaqti', 'Время в фокусе', 'Focus time'],
  'vsLastWeek': ['o‘tgan haftaga nisbatan', 'к прошлой неделе', 'vs last week'],
  'savedTime': ['Tejalgan vaqt', 'Сэкономлено', 'Time saved'],
  'sessionsCount': ['Fokus sessiyalar', 'Сессии фокуса', 'Focus sessions'],
  'times': ['{n} ta', '{n}', '{n}'],
  'topApps': ['Ko‘p ishlatilgan ilovalar', 'Чаще всего', 'Most used apps'],
  'noUsageYet': ['Statistika uchun ruxsat kerak', 'Для статистики нужно разрешение', 'Statistics need your permission'],
  'emptyStats': ['Hali ma’lumot yo‘q. Birinchi sessiyani boshlang.', 'Пока нет данных. Начните первую сессию.', 'Nothing yet. Start your first session.'],

  // Plan
  'planTitle': ['Mening rejam', 'Мой план', 'My plan'],
  'addPlan': ['Reja qo‘shish', 'Добавить дело', 'Add to plan'],
  'editPlan': ['Rejani tahrirlash', 'Изменить дело', 'Edit'],
  'emptyPlan': ['Bu kun uchun reja yo‘q', 'На этот день планов нет', 'Nothing planned for this day'],
  'emptyPlanBody': ['Dars, kitob yoki sport uchun vaqt belgilang. Shu vaqtda ilovalar o‘zi yopiladi.', 'Задайте время для учёбы, чтения или спорта. Приложения закроются сами.', 'Set a time to study, read or work out. Apps close by themselves.'],
  'planName': ['Nomi', 'Название', 'Name'],
  'from': ['Boshlanishi', 'Начало', 'Starts'],
  'to': ['Tugashi', 'Конец', 'Ends'],
  'repeat': ['Takrorlanadigan kunlar', 'Повторять по дням', 'Repeat on'],
  'onceNote': ['Kun tanlanmasa, faqat {date} kuni bo‘ladi', 'Если дни не выбраны — только {date}', 'With no days picked it happens only on {date}'],
  'blockNow': ['Shu vaqtda ilovalarni bloklash', 'Блокировать приложения', 'Block apps during this time'],
  'remindMe': ['Boshlanishida eslatish', 'Напомнить о начале', 'Remind me at the start'],
  'sameTime': ['Boshlanish va tugash vaqti bir xil bo‘lmasin', 'Начало и конец не должны совпадать', 'Start and end can’t be the same'],
  'deleteAsk': ['Rejadan o‘chirasizmi?', 'Удалить из плана?', 'Delete from your plan?'],
  'deleteAskBody': ['“{name}” barcha kunlardan o‘chadi.', '«{name}» исчезнет со всех дней.', '“{name}” will be removed from every day.'],

  // Achievements
  'badges': ['Yutuqlar', 'Награды', 'Achievements'],
  'nDays': ['{n} kun', '{n} дн.', '{n} days'],
  'inARow': ['ketma-ket fokus', 'фокуса подряд', 'of focus in a row'],
  'master': ['Intizom ustasi', 'Мастер дисциплины', 'Discipline master'],
  'masterBody': ['{n} / 100 sessiya', '{n} / 100 сессий', '{n} / 100 sessions'],
  'nextBadge': ['Keyingi nishongacha {n} kun', 'До следующей награды: {n} дн.', '{n} days to the next badge'],
  'allBadges': ['Barcha nishonlar olindi', 'Все награды получены', 'You have every badge'],
  'earned': ['olingan', 'получено', 'earned'],
  'notEarned': ['hali olinmagan', 'ещё не получено', 'not earned yet'],
  'badgeHow': ['Har kuni kamida bitta sessiyani oxirigacha yetkazing.', 'Доводите до конца хотя бы одну сессию в день.', 'Finish at least one session every day.'],

  // Settings
  'settings': ['Sozlamalar', 'Настройки', 'Settings'],
  'permissions': ['Ruxsatlar', 'Разрешения', 'Permissions'],
  'motivation': ['Motivatsion xabarlar', 'Мотивация', 'Motivational messages'],
  'motivationBody': ['Har kuni soat 9:00 da', 'Каждый день в 9:00', 'Every day at 9:00'],
  'lang': ['Til', 'Язык', 'Language'],
  'theme': ['Mavzu', 'Тема', 'Theme'],
  'theme_dark': ['Qorong‘i', 'Тёмная', 'Dark'],
  'theme_light': ['Yorug‘', 'Светлая', 'Light'],
  'theme_system': ['Tizim bo‘yicha', 'Как в системе', 'Same as system'],
  'backup': ['Ma’lumotlar zaxirasi', 'Резервная копия', 'Backup'],
  'backupSave': ['Faylga saqlash', 'Сохранить в файл', 'Save to a file'],
  'backupLoad': ['Fayldan tiklash', 'Восстановить из файла', 'Restore from a file'],
  'backupSaved': ['Zaxira nusxa saqlandi', 'Копия сохранена', 'Backup saved'],
  'backupLoaded': ['Ma’lumotlar tiklandi', 'Данные восстановлены', 'Your data is back'],
  'backupBad': ['Bu FOKUS zaxira fayli emas', 'Это не файл копии FOKUS', 'This is not a FOKUS backup file'],
  'backupAsk': ['Fayldan tiklaysizmi?', 'Восстановить из файла?', 'Restore from a file?'],
  'backupAskBody': ['Hozirgi reja, sozlama va tarix fayldagisi bilan almashadi.', 'Текущие план, настройки и история будут заменены.', 'Your current plan, settings and history will be replaced.'],
  'privacy': ['Maxfiylik siyosati', 'Политика конфиденциальности', 'Privacy policy'],
  'terms': ['Foydalanish shartlari', 'Условия использования', 'Terms of use'],

  // Profile and PRO
  'editName': ['Ismni o‘zgartirish', 'Изменить имя', 'Edit name'],
  'totalFocus': ['Jami fokus', 'Всего в фокусе', 'Total focus'],
  'streak': ['Ketma-ketlik', 'Серия', 'Streak'],
  'proTitle': ['FOKUS PRO', 'FOKUS PRO', 'FOKUS PRO'],
  'proActive': ['PRO faol. Obunani boshqarish', 'PRO активен. Управлять подпиской', 'PRO is active. Manage subscription'],
  'proGift': ['Sizga sovg‘a qilingan', 'Вам подарили PRO', 'A gift for you'],
  'proGiftUntil': ['Sizga {date} gacha sovg‘a qilingan', 'Вам подарили PRO до {date}', 'A gift for you until {date}'],
  'proTeaser': ['Cheksiz ilova, limit va to‘liq detoks', 'Без ограничений и с полным детоксом', 'Unlimited apps, limits and full detox'],
  'proHead': ['Chalg‘ituvchilarni butunlay yoping', 'Закройте всё, что отвлекает', 'Shut out every distraction'],
  'pro1': ['Cheksiz ilovani bloklash', 'Блокировка без ограничений', 'Block as many apps as you like'],
  'pro2': ['Har bir ilovaga kunlik limit', 'Дневной лимит для каждого приложения', 'A daily limit for every app'],
  'pro3': ['To‘liq raqamli detoks', 'Полный цифровой детокс', 'Full digital detox'],
  'pro4': ['Oylik statistika', 'Статистика за месяц', 'Monthly statistics'],
  'monthly': ['Oylik', 'Месячная', 'Monthly'],
  'yearly': ['Yillik', 'Годовая', 'Yearly'],
  'nMonths': ['{n} oylik', '{n} мес.', '{n} months'],
  'perMonth': ['{price} / oy', '{price} / месяц', '{price} / month'],
  'saves': ['{n}% tejaysiz', 'Выгода {n}%', 'Save {n}%'],
  'bestPlan': ['Eng foydali', 'Самый выгодный', 'Best value'],
  'aDay': ['Kuniga atigi {price}', 'Всего {price} в день', 'Only {price} a day'],
  'proWeek': ['Oxirgi 7 kunda telefonda {time} o‘tdi', 'За последние 7 дней вы провели в телефоне {time}', 'You spent {time} on your phone in the last 7 days'],
  'proYear': ['Shu tezlikda bir yilda {n} kunu tun ketadi', 'В таком темпе за год уйдёт {n} полных суток', 'At this pace that is {n} full days a year'],
  'free': ['Bepul', 'Бесплатно', 'Free'],
  'nudgeTitle': ['Yaxshi boshladingiz!', 'Отличное начало!', 'Great start!'],
  'nudgeBody': ['PRO bilan hamma chalg‘ituvchi ilovani yoping', 'С PRO можно закрыть все отвлекающие приложения', 'With PRO you can close every distracting app'],
  'subscribe': ['Obuna bo‘lish', 'Подписаться', 'Subscribe'],
  'renews': ['Obuna avtomatik yangilanadi. Muddat tugashidan kamida 24 soat oldin do‘kon sozlamalarida bekor qilishingiz mumkin.', 'Подписка продлевается автоматически. Отменить можно в настройках магазина не позднее чем за 24 часа до конца периода.', 'The subscription renews automatically. Cancel in your store settings at least 24 hours before the period ends.'],
  'restore': ['Xaridni tiklash', 'Восстановить покупку', 'Restore purchase'],
  'restored': ['PRO tiklandi', 'PRO восстановлен', 'PRO is restored'],
  'nothingToRestore': ['Faol obuna topilmadi', 'Активная подписка не найдена', 'No active subscription found'],
  'storeDown': ['Do‘kon hozir javob bermayapti. Internetni tekshirib, qayta urinib ko‘ring.', 'Магазин сейчас не отвечает. Проверьте интернет и попробуйте снова.', 'The store isn’t answering. Check your connection and try again.'],
  'retry': ['Qayta urinish', 'Повторить', 'Try again'],
  'purchaseFailed': ['To‘lov amalga oshmadi. Pul yechilmagan bo‘lsa, qayta urinib ko‘ring.', 'Оплата не прошла. Если деньги не списаны, попробуйте снова.', 'The payment didn’t go through. If you weren’t charged, try again.'],
};
