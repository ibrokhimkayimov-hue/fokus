import 'dart:io';
import 'dart:ui' as ui;

import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:fokus/core/app_state.dart';
import 'package:fokus/core/models.dart';
import 'package:fokus/main.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'fake_native.dart';

const _out = String.fromEnvironment('SHOTS');

/// Pictures of the real screens for the site: flutter test test/site_shots_test.dart --dart-define=SHOTS=build/shots
void main() {
  testWidgets('screens for the site', (tester) async {
    final icons = File('${Platform.environment['FLUTTER_ROOT']}/bin/cache/artifacts/material_fonts/MaterialIcons-Regular.otf');
    await tester.runAsync(() async {
      final bytes = await icons.readAsBytes();
      await (FontLoader('MaterialIcons')..addFont(Future.value(ByteData.sublistView(bytes)))).load();
    });
    tester.view
      ..physicalSize = const Size(780, 1688)
      ..devicePixelRatio = 2;
    addTearDown(tester.view.reset);
    final now = DateTime.now();
    final data = AppData(
      name: 'Aziza',
      onboarded: true,
      blocked: const ['com.instagram.android', 'com.google.android.youtube'],
      limits: const {'com.instagram.android': 30},
      plan: [
        PlanItem(id: '1', title: 'Dars o‘qish', goal: 'study', start: 9 * 60, end: 11 * 60, days: const {1, 2, 3, 4, 5, 6, 7}),
        PlanItem(id: '2', title: 'Kitob mutolaasi', goal: 'reading', start: 20 * 60, end: 21 * 60, days: const {1, 2, 3, 4, 5, 6, 7}),
      ],
      history: [
        for (var i = 0; i < 6; i++)
          FocusRecord(startedAt: addDays(now, -i).millisecondsSinceEpoch, ms: (40 + i * 12) * 60000, goal: 'study', completed: true),
      ],
    );
    FakeNative();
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
        final image = await (edge.currentContext!.findRenderObject()! as RenderRepaintBoundary).toImage(pixelRatio: 2);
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
  }, skip: _out == '');
}
