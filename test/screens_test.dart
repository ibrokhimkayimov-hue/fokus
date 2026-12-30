import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:fokus/core/app_state.dart';
import 'package:fokus/core/billing.dart';
import 'package:fokus/core/i18n.dart';
import 'package:fokus/core/models.dart';
import 'package:fokus/main.dart';
import 'package:fokus/screens/badges.dart';
import 'package:fokus/screens/focus.dart';
import 'package:fokus/screens/paywall.dart';
import 'package:fokus/screens/permissions.dart';
import 'package:fokus/screens/plan.dart';
import 'package:fokus/screens/settings.dart';
import 'package:in_app_purchase/in_app_purchase.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'fake_native.dart';

void main() {
  late FakeNative native;
  late AppState app;
  setUp(() => native = FakeNative());
  tearDown(() => language = 'uz');

  Future<void> open(WidgetTester tester, AppData data, {Size size = const Size(390, 844), double text = 1}) async {
    tester.view
      ..physicalSize = size
      ..devicePixelRatio = 1;
    tester.platformDispatcher.textScaleFactorTestValue = text;
    addTearDown(tester.view.reset);
    addTearDown(tester.platformDispatcher.clearAllTestValues);
    SharedPreferences.setMockInitialValues({'data': data.encode()});
    app = AppState(await SharedPreferences.getInstance());
    await app.start(withStore: false);
    await tester.pumpWidget(FokusApp(app));
    await tester.pumpAndSettle();
  }

  AppData sample(String lang, String theme) => AppData(
    name: 'Doniyorbek',
    onboarded: true,
    lang: lang,
    theme: theme,
    blocked: const ['com.instagram.android'],
    limits: const {'com.game': 90},
    plan: [
      PlanItem(id: '1', title: 'Matematika fanidan imtihonga tayyorgarlik', goal: 'study', start: 600, end: 720, date: dayKey(DateTime.now())),
    ],
    history: [FocusRecord(startedAt: DateTime.now().millisecondsSinceEpoch, ms: 3600000, goal: 'study', completed: true)],
  );

  ProductDetails plan(String id, double price) =>
      ProductDetails(id: id, title: id, description: '', price: '${price.round()} soʻm', rawPrice: price, currencyCode: 'UZS', currencySymbol: 'soʻm');
  final plans = {
    for (final p in [plan(monthlyId, 29000), plan('fokus_pro_3months', 60000), plan('fokus_pro_6months', 119000), plan(yearlyId, 199000)]) p.id: p,
  };

  test('plan prices', () {
    final monthly = plans[monthlyId]!;
    expect([for (final id in planMonths.keys) savingPercent(plans[id]!, monthly)], [42, 31, 31, null]);
    expect(savingPercent(plans[yearlyId]!, null), isNull);
    expect(priceShare(plans[yearlyId]!, 12), '16\u00A0583\u00A0soʻm');
    final dollars = ProductDetails(id: yearlyId, title: '', description: '', price: r'$15', rawPrice: 15, currencyCode: 'USD', currencySymbol: r'$');
    expect(priceShare(dollars, 12), '1.25\u00A0\$');
    expect(savingPercent(dollars, monthly), isNull);
  });

  testWidgets('the yearly plan is chosen first, another can be picked', (tester) async {
    for (final (lang, text) in const [('uz', 1.0), ('ru', 1.6), ('uz-Cyrl', 1.6), ('en', 1.0)]) {
      await open(tester, sample(lang, 'dark'), size: const Size(360, 740), text: text);
      final bought = <String>[];
      tester.state<NavigatorState>(find.byType(Navigator).first).push(
        MaterialPageRoute<void>(builder: (_) => Scaffold(body: SingleChildScrollView(child: PlanPicker(plans, onBuy: (p) => bought.add(p.id))))),
      );
      await tester.pumpAndSettle();
      Future<void> buy() async {
        await tester.ensureVisible(find.text(t('subscribe')));
        await tester.tap(find.text(t('subscribe')));
      }

      await buy();
      await tester.ensureVisible(find.text(t('monthly')));
      await tester.tap(find.text(t('monthly')));
      await tester.pumpAndSettle();
      await buy();
      expect(bought, [yearlyId, monthlyId]);
    }
  });

  // A layout overflow fails a widget test, so walking through is the check.
  for (final (lang, theme, size, text) in const [
    ('uz', 'dark', Size(390, 844), 1.0),
    ('ru', 'light', Size(320, 640), 1.0),
    ('ru', 'dark', Size(360, 740), 1.6),
    ('uz-Cyrl', 'dark', Size(320, 640), 1.0),
    ('uz-Cyrl', 'light', Size(360, 740), 1.6),
    ('en', 'light', Size(820, 1180), 1.0),
  ]) {
    testWidgets('every screen fits: $lang $theme ${size.width} x$text', (tester) async {
      await open(tester, sample(lang, theme), size: size, text: text);
      for (final icon in [Icons.grid_view_outlined, Icons.bar_chart_rounded, Icons.event_note_outlined, Icons.person_outline_rounded]) {
        await tester.tap(find.byIcon(icon));
        await tester.pumpAndSettle();
        await tester.drag(find.byType(Scrollable).last, const Offset(0, -600));
        await tester.pumpAndSettle();
      }
      final navigator = tester.state<NavigatorState>(find.byType(Navigator).first);
      for (final screen in [
        const BadgesScreen(),
        const SettingsScreen(),
        const PermissionsScreen(),
        const PaywallScreen(),
        PlanEditor(day: DateTime.now()),
      ]) {
        navigator.push(MaterialPageRoute<void>(builder: (_) => screen));
        await tester.pumpAndSettle();
        await tester.drag(find.byType(Scrollable).last, const Offset(0, -600));
        await tester.pumpAndSettle();
        navigator.pop();
        await tester.pumpAndSettle();
      }
      await app.startSession();
      navigator.push(MaterialPageRoute<void>(builder: (_) => const FocusScreen()));
      await tester.pumpAndSettle();
      expect(tester.takeException(), isNull);
    });
  }

  testWidgets('onboarding leads to the app with the entered name', (tester) async {
    await open(tester, const AppData());
    await tester.tap(find.text(t('start')));
    await tester.pumpAndSettle();
    await tester.tap(find.text(t('skip')));
    await tester.pumpAndSettle();
    await tester.enterText(find.byType(TextField), 'Aziza');
    await tester.tap(find.text(t('continue')));
    await tester.pumpAndSettle();
    await tester.scrollUntilVisible(find.text(t('continue')), 200);
    await tester.tap(find.text(t('continue')));
    await tester.pumpAndSettle();
    expect(find.textContaining('Aziza'), findsOneWidget);
    expect(app.data.onboarded, isTrue);
  });

  testWidgets('starting, pausing and finishing a session', (tester) async {
    await open(tester, sample('uz', 'dark'));
    await tester.tap(find.byIcon(Icons.play_arrow_rounded));
    await tester.pumpAndSettle();
    expect(find.byType(FocusScreen), findsOneWidget);
    await tester.tap(find.byIcon(Icons.pause_rounded));
    await tester.pumpAndSettle();
    expect(app.session!.paused, isTrue);
    native.session = null;
    await app.sync();
    await tester.pumpAndSettle();
    expect(find.text(t('wellDone')), findsOneWidget);
    expect(app.data.history, hasLength(2));
  });

  testWidgets('a strict session shows no way out', (tester) async {
    await open(tester, sample('uz', 'dark').copyWith(strict: true));
    await tester.tap(find.byIcon(Icons.play_arrow_rounded));
    await tester.pumpAndSettle();
    await tester.tap(find.text(t('start')));
    await tester.pumpAndSettle();
    expect(find.text(t('strictRunning')), findsOneWidget);
    expect(find.byIcon(Icons.stop_rounded), findsNothing);
    expect(find.byIcon(Icons.pause_rounded), findsNothing);
  });

  testWidgets('strict mode keeps a blocked app blocked', (tester) async {
    await open(tester, sample('uz', 'dark').copyWith(strict: true));
    await app.startSession();
    await tester.tap(find.byIcon(Icons.grid_view_outlined));
    await tester.pumpAndSettle();
    await tester.tap(find.byType(Switch).first);
    await tester.pumpAndSettle();
    expect(app.data.blocked, ['com.instagram.android']);
    expect(find.text(t('lockedNote')), findsOneWidget);
  });

  testWidgets('a fourth app on the free plan opens the paywall', (tester) async {
    await open(tester, sample('uz', 'dark').copyWith(blocked: ['x', 'y', 'z']));
    await tester.tap(find.byIcon(Icons.grid_view_outlined));
    await tester.pumpAndSettle();
    await tester.tap(find.byType(Switch).first);
    await tester.pumpAndSettle();
    expect(find.byType(PaywallScreen), findsOneWidget);
    expect(app.data.blocked, hasLength(3));
  });

  testWidgets('adding a weekly plan item', (tester) async {
    await open(tester, sample('uz', 'dark').copyWith(plan: []));
    await tester.tap(find.byIcon(Icons.event_note_outlined));
    await tester.pumpAndSettle();
    await tester.tap(find.byType(FloatingActionButton));
    await tester.pumpAndSettle();
    await tester.enterText(find.byType(TextField), 'Kitob');
    await tester.tap(find.text('Ch'));
    await tester.pump();
    await tester.scrollUntilVisible(find.text(t('save')), 200, scrollable: find.byType(Scrollable).first);
    await tester.tap(find.text(t('save')));
    await tester.pumpAndSettle();
    expect(app.data.plan.single.title, 'Kitob');
    expect(app.data.plan.single.days, {3});
    expect(app.data.plan.single.date, isNull);
  });

  test('bundled texts are present', () async {
    TestWidgetsFlutterBinding.ensureInitialized();
    for (final name in ['privacy', 'privacy_ru', 'privacy_en']) {
      expect(await rootBundle.loadString('assets/legal/$name.txt'), contains('FOKUS'));
    }
    expect(await rootBundle.loadString('assets/fonts/OFL.txt'), isNotEmpty);
  });
}
