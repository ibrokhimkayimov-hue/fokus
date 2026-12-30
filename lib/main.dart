import 'package:firebase_core/firebase_core.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'core/account.dart';
import 'core/app_state.dart';
import 'core/cloud.dart';
import 'core/firebase_config.dart';
import 'core/i18n.dart';
import 'core/reminders.dart';
import 'screens/shell.dart';
import 'screens/welcome.dart';
import 'ui/palette.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  await SystemChrome.setPreferredOrientations([DeviceOrientation.portraitUp]);
  LicenseRegistry.addLicense(() async* {
    yield LicenseEntryWithLineBreaks(['Inter'], await rootBundle.loadString('assets/fonts/OFL.txt'));
  });
  final reminders = Reminders();
  await reminders.init();
  final prefs = await SharedPreferences.getInstance();
  final app = AppState(prefs, reminders: reminders, cloud: await _accounts(prefs));
  await app.start();
  runApp(FokusApp(app));
}

Future<CloudSync?> _accounts(SharedPreferences prefs) async {
  if (!accountsAvailable) return null;
  try {
    await Firebase.initializeApp(options: firebaseOptions);
    final auth = FirebaseAccounts();
    return CloudSync(prefs, auth, CloudStore(auth.token));
  } on Exception catch (e) {
    debugPrint('accounts are off: $e'); // blocking works without them
    return null;
  }
}

class FokusApp extends StatelessWidget {
  const FokusApp(this.app, {super.key});
  final AppState app;

  @override
  Widget build(BuildContext context) => AppScope(
    app: app,
    child: Builder(
      builder: (context) {
        final data = AppScope.of(context).data;
        return MaterialApp(
          title: 'FOKUS',
          debugShowCheckedModeBanner: false,
          theme: themeOf(Palette.day),
          darkTheme: themeOf(Palette.night),
          themeMode: switch (data.theme) {
            'light' => ThemeMode.light,
            'system' => ThemeMode.system,
            _ => ThemeMode.dark,
          },
          locale: Locale(languageCode),
          supportedLocales: const [Locale('uz'), Locale('ru'), Locale('en')],
          localizationsDelegates: GlobalMaterialLocalizations.delegates,
          builder: (context, child) => AnnotatedRegion<SystemUiOverlayStyle>(
            value: (context.pal.dark ? SystemUiOverlayStyle.light : SystemUiOverlayStyle.dark).copyWith(
              statusBarColor: Colors.transparent,
              systemNavigationBarColor: Colors.transparent,
            ),
            child: child!,
          ),
          home: data.onboarded ? const Shell() : const WelcomeScreen(),
        );
      },
    ),
  );
}
