import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:fokus/core/account.dart';
import 'package:fokus/core/app_state.dart';
import 'package:fokus/core/cloud.dart';
import 'package:fokus/core/i18n.dart';
import 'package:fokus/core/models.dart';
import 'package:fokus/main.dart';
import 'package:fokus/screens/account.dart';
import 'package:fokus/screens/auth.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'fake_account.dart';
import 'fake_native.dart';

void main() {
  late FakeAuth auth;
  late FakeCloud server;
  late AppState app;
  setUp(() {
    FakeNative();
    auth = FakeAuth();
    server = FakeCloud();
  });
  tearDown(() => language = 'uz');

  Future<NavigatorState> open(WidgetTester tester, AppData data, {Size size = const Size(390, 1000), double text = 1}) async {
    tester.view
      ..physicalSize = size
      ..devicePixelRatio = 1;
    tester.platformDispatcher.textScaleFactorTestValue = text;
    addTearDown(tester.view.reset);
    addTearDown(tester.platformDispatcher.clearAllTestValues);
    SharedPreferences.setMockInitialValues({'data': data.encode()});
    final prefs = await SharedPreferences.getInstance();
    app = AppState(prefs, cloud: CloudSync(prefs, auth, server));
    await app.start(withStore: false);
    await tester.pumpWidget(FokusApp(app));
    await tester.pumpAndSettle();
    return tester.state<NavigatorState>(find.byType(Navigator).first);
  }

  /// Lets the delayed sending run, so that no timer outlives the test.
  Future<void> settle(WidgetTester tester) async {
    await tester.pump(const Duration(seconds: 5));
    await tester.pumpAndSettle();
  }

  Future<void> tapText(WidgetTester tester, String key) async {
    await tester.ensureVisible(find.text(t(key)).last);
    await tester.tap(find.text(t(key)).last);
    await tester.pumpAndSettle();
  }

  for (final (lang, theme, size, text) in const [
    ('uz', 'dark', Size(390, 844), 1.0),
    ('ru', 'light', Size(320, 640), 1.0),
    ('uz-Cyrl', 'dark', Size(320, 640), 1.0),
    ('ru', 'dark', Size(360, 740), 1.6),
  ]) {
    testWidgets('account screens fit: $lang ${size.width} x$text', (tester) async {
      auth.current = const Account(uid: 'u', email: 'juda.uzun.pochta.manzili@example-company.uz', verified: false, hasPassword: true);
      final navigator = await open(tester, AppData(onboarded: true, lang: lang, theme: theme), size: size, text: text);
      for (final screen in const [AuthScreen(skippable: true), AuthScreen(signUp: false), ResetScreen(), AccountScreen()]) {
        navigator.push(MaterialPageRoute<void>(builder: (_) => screen));
        await tester.pumpAndSettle();
        await tester.drag(find.byType(Scrollable).first, const Offset(0, -500));
        await tester.pumpAndSettle();
        navigator.pop();
        await tester.pumpAndSettle();
      }
      await settle(tester);
    });
  }

  testWidgets('sign-up checks the input, then closes with an account', (tester) async {
    final navigator = await open(tester, const AppData(onboarded: true));
    navigator.push(MaterialPageRoute<void>(builder: (_) => const AuthScreen()));
    await tester.pumpAndSettle();
    await tester.enterText(find.byType(TextFormField).first, 'ali@');
    await tester.enterText(find.byType(TextFormField).last, '1234567');
    await tapText(tester, 'signUp');
    expect(find.text(t('authEmail')), findsOneWidget);
    expect(find.text(t('authWeak')), findsOneWidget);
    expect(auth.calls, isEmpty);
    await tester.enterText(find.byType(TextFormField).first, ' ali@example.com ');
    await tester.enterText(find.byType(TextFormField).last, '12345678');
    await tapText(tester, 'signUp');
    expect(auth.calls, ['signUp ali@example.com']);
    expect(find.byType(AuthScreen), findsNothing);
    await settle(tester);
  });

  testWidgets('a wrong password is explained and the page stays', (tester) async {
    auth.failure = 'authWrong';
    final navigator = await open(tester, const AppData(onboarded: true));
    navigator.push(MaterialPageRoute<void>(builder: (_) => const AuthScreen(signUp: false)));
    await tester.pumpAndSettle();
    await tester.enterText(find.byType(TextFormField).first, 'ali@example.com');
    await tester.enterText(find.byType(TextFormField).last, 'x');
    await tapText(tester, 'signIn');
    expect(find.text(t('authWrong')), findsOneWidget);
  });

  testWidgets('a cancelled Google sheet leaves the page without a complaint', (tester) async {
    auth.cancelled = true;
    final navigator = await open(tester, const AppData(onboarded: true));
    navigator.push(MaterialPageRoute<void>(builder: (_) => const AuthScreen()));
    await tester.pumpAndSettle();
    await tapText(tester, 'withGoogle');
    expect(find.byType(AuthScreen), findsOneWidget);
    expect(find.byType(CircularProgressIndicator), findsNothing);
  });

  testWidgets('a forgotten password: the address is carried over, a mail goes out', (tester) async {
    final navigator = await open(tester, const AppData(onboarded: true));
    navigator.push(MaterialPageRoute<void>(builder: (_) => const AuthScreen(signUp: false)));
    await tester.pumpAndSettle();
    await tester.enterText(find.byType(TextFormField).first, 'ali@example.com');
    await tapText(tester, 'forgot');
    await tapText(tester, 'sendLink');
    expect(auth.calls, ['reset ali@example.com']);
    expect(find.textContaining('ali@example.com'), findsWidgets);
    expect(find.text(t('sendAgain')), findsOneWidget);
  });

  testWidgets('a new user may go on without an account', (tester) async {
    await open(tester, const AppData());
    await tapText(tester, 'start');
    for (var i = 0; i < 5 && find.byType(AuthScreen).evaluate().isEmpty; i++) {
      final next = find.text(t('continue'));
      await tester.tap(next.last);
      await tester.pumpAndSettle();
    }
    expect(find.byType(AuthScreen), findsOneWidget);
    await tapText(tester, 'withoutAccount');
    expect(find.byType(AuthScreen), findsNothing);
    expect(auth.calls, isEmpty);
  });

  testWidgets('deleting the account asks for the password first', (tester) async {
    auth.current = const Account(uid: 'u', email: 'ali@example.com', hasPassword: true);
    final navigator = await open(tester, const AppData(onboarded: true, name: 'Ali'));
    navigator.push(MaterialPageRoute<void>(builder: (_) => const AccountScreen()));
    await tester.pumpAndSettle();
    await tapText(tester, 'deleteAccount');
    await tapText(tester, 'delete');
    await tester.enterText(find.byType(TextField), 'parolim');
    await tapText(tester, 'continue');
    expect(auth.calls, containsAllInOrder(['confirm parolim', 'delete']));
    expect(server.copies, isEmpty);
    expect(app.data.name, 'Ali');
    expect(find.byType(AccountScreen), findsNothing);
    await settle(tester);
  });
}
