import 'dart:io';
import 'dart:ui' as ui;

import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:fokus/core/app_state.dart';
import 'package:fokus/core/models.dart';
import 'package:fokus/main.dart';
import 'package:fokus/screens/paywall.dart';
import 'package:in_app_purchase/in_app_purchase.dart';
// ignore: depend_on_referenced_packages
import 'package:in_app_purchase_platform_interface/in_app_purchase_platform_interface.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'fake_native.dart';

const _out = String.fromEnvironment('SHOTS');
const _ios = bool.fromEnvironment('IOS');
const _ipad = bool.fromEnvironment('IPAD');

/// Answers with the App Store prices of docs/STORE.md, for the picture Apple's review asks for.
class _FakeStore extends InAppPurchasePlatform {
  @override
  Future<bool> isAvailable() async => true;

  @override
  Future<ProductDetailsResponse> queryProductDetails(Set<String> identifiers) async => ProductDetailsResponse(
    notFoundIDs: const [],
    productDetails: [
      for (final (id, price) in const [
        ('fokus_pro_monthly', 2.39),
        ('fokus_pro_3months', 4.89),
        ('fokus_pro_6months', 9.69),
        ('fokus_pro_yearly', 16.0),
      ])
        ProductDetails(
          id: id,
          title: id,
          description: id,
          price: '\$${price.toStringAsFixed(2)}',
          rawPrice: price,
          currencyCode: 'USD',
          currencySymbol: r'$',
        ),
    ],
  );
}

/// Pictures of the real screens for the site: flutter test test/site_shots_test.dart --dart-define=SHOTS=build/shots
/// For the App Store add --dart-define=IOS=true (and --dart-define=IPAD=true for iPad) and another folder.
void main() {
  testWidgets('screens for the site', (tester) async {
    final icons = File('${Platform.environment['FLUTTER_ROOT']}/bin/cache/artifacts/material_fonts/MaterialIcons-Regular.otf');
    await tester.runAsync(() async {
      final bytes = await icons.readAsBytes();
      await (FontLoader('MaterialIcons')..addFont(Future.value(ByteData.sublistView(bytes)))).load();
    });
    tester.view
      ..physicalSize = _ipad ? const Size(2064, 2752) : (_ios ? const Size(1290, 2796) : const Size(780, 1688))
      ..devicePixelRatio = _ios && !_ipad ? 3 : 2;
    addTearDown(tester.view.reset);
    if (_ios) debugDefaultTargetPlatformOverride = TargetPlatform.iOS;
    final now = DateTime.now();
    final data = AppData(
      name: 'Aziza',
      onboarded: true,
      blocked: const ['com.instagram.android', 'com.google.android.youtube'],
      limits: const {'com.instagram.android': 30},
      iosLimitMinutes: 30,
      plan: [
        PlanItem(id: '1', title: 'Dars o‘qish', goal: 'study', start: 9 * 60, end: 11 * 60, days: const {1, 2, 3, 4, 5, 6, 7}),
        PlanItem(id: '2', title: 'Kitob mutolaasi', goal: 'reading', start: 20 * 60, end: 21 * 60, days: const {1, 2, 3, 4, 5, 6, 7}),
      ],
      history: [
        for (var i = 0; i < 6; i++)
          FocusRecord(startedAt: addDays(now, -i).millisecondsSinceEpoch, ms: (40 + i * 12) * 60000, goal: 'study', completed: true),
      ],
    );
    FakeNative(ios: _ios);
    SharedPreferences.setMockInitialValues({'data': data.encode()});
    final app = AppState(await SharedPreferences.getInstance());
    await app.start(withStore: false);
    final edge = GlobalKey();
    await tester.pumpWidget(RepaintBoundary(key: edge, child: FokusApp(app)));

    Future<void> shoot(String name) async {
      await tester.runAsync(() async {
        for (final e in find.byType(Image).evaluate()) {
          await precacheImage((e.widget as Image).image, e);
        }
      });
      await tester.pumpAndSettle();
      await tester.runAsync(() async {
        final image = await (edge.currentContext!.findRenderObject()! as RenderRepaintBoundary).toImage(pixelRatio: tester.view.devicePixelRatio);
        final png = await image.toByteData(format: ui.ImageByteFormat.png);
        File('$_out/$name.png')
          ..createSync(recursive: true)
          ..writeAsBytesSync(png!.buffer.asUint8List());
      });
    }

    await shoot('home');
    for (final (icon, name) in [(Icons.grid_view_outlined, 'apps'), (Icons.bar_chart_rounded, 'stats'), (Icons.event_note_outlined, 'plan')]) {
      await tester.tap(find.byIcon(icon).last);
      await tester.pumpAndSettle();
      await shoot(name);
    }
    if (_ios) {
      InAppPurchase.instance;
      InAppPurchasePlatform.instance = _FakeStore();
      tester.state<NavigatorState>(find.byType(Navigator).first).push(MaterialPageRoute<void>(builder: (_) => const PaywallScreen()));
      await tester.pumpAndSettle();
      await shoot('paywall');
    }
    debugDefaultTargetPlatformOverride = null;
  }, skip: _out == '');
}
