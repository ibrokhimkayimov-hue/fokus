import 'dart:async';
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:fokus/core/app_state.dart';
import 'package:fokus/core/i18n.dart';
import 'package:fokus/core/models.dart';
import 'package:fokus/core/stats.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'fake_native.dart';

FocusRecord record(DateTime at, {int minutes = 60, bool completed = true}) =>
    FocusRecord(startedAt: at.millisecondsSinceEpoch, ms: minutes * 60000, goal: 'study', completed: completed);

PlanItem item({int start = 600, int end = 720, Set<int> days = const {3}, String? date, bool block = true}) =>
    PlanItem(id: 'a', title: 'Dars', goal: 'study', start: start, end: end, days: days, date: date, block: block);

/// An item that is running whenever the test runs.
final always = item(start: 0, end: 1440, days: {1, 2, 3, 4, 5, 6, 7});

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  final now = DateTime(2026, 12, 30, 12); // a Wednesday

  group('plan', () {
    test('runs on its weekdays between start and end', () {
      expect(item().activeAt(DateTime(2026, 12, 30, 10)), isTrue);
      expect(item().activeAt(DateTime(2026, 12, 30, 12)), isFalse);
      expect(item().activeAt(DateTime(2026, 12, 31, 10)), isFalse);
    });

    test('an item past midnight continues the next morning', () {
      final night = item(start: 23 * 60, end: 7 * 60);
      expect(night.activeAt(DateTime(2026, 12, 31, 6)), isTrue);
      expect(night.activeAt(DateTime(2026, 12, 30, 6)), isFalse);
    });

    test('a one-time item runs on its date only', () {
      final once = item(days: {}, date: '2026-12-30');
      expect(once.occursOn(now), isTrue);
      expect(once.occursOn(addDays(now, 7)), isFalse);
    });
  });

  group('statistics', () {
    test('streak counts completed days and survives an unfinished today', () {
      final history = [for (var i = 1; i <= 3; i++) record(addDays(now, -i))];
      expect(currentStreak(history, now), 3);
      expect(currentStreak([...history, record(now)], now), 4);
      expect(currentStreak(history, addDays(now, 1)), 0);
    });

    test('stopped sessions do not count, two in a day count once', () {
      expect(currentStreak([record(now, completed: false)], now), 0);
      expect(currentStreak([record(now), record(now)], now), 1);
    });

    test('best streak is the longest run, also across months', () {
      final history = [for (var i = 0; i < 5; i++) record(DateTime(2026, 11, 28 + i)), record(now)];
      expect(bestStreak(history), 5);
      expect(bestStreak(const []), 0);
    });

    test('focus per day is oldest first', () {
      expect(focusPerDay([record(now), record(addDays(now, -1), minutes: 30)], now, 3), [0, 1800000, 3600000]);
    });

    test('change needs something to compare with', () {
      expect(changePercent(0, 5), isNull);
      expect(changePercent(100, 63), -37);
    });
  });

  group('saved data', () {
    test('survives a round trip', () {
      final data = AppData(
        name: 'Doniyorbek',
        blocked: const ['a'],
        limits: const {'a': 30},
        plan: [item()],
        history: [record(now)],
        active: const ActiveSession(startedAt: 1, totalMs: 2, goal: 'work', strict: true),
      );
      expect(AppData.decode(data.encode()).encode(), data.encode());
    });

    test('a foreign or damaged file is refused', () {
      for (final text in ['', '[]', '{}', '{"version":1}', const AppData().encode().replaceFirst('"minutes":60', '"minutes":"x"')]) {
        expect(() => AppData.decode(text), throwsFormatException, reason: text);
      }
      final badLimit = const AppData(limits: {'a': 30}).encode().replaceFirst('"a":30', '"a":-5');
      expect(() => AppData.decode(badLimit), throwsFormatException);
      for (final date in ['x', '2026-02-31', '']) {
        final badDate = AppData(plan: [item(days: {}, date: date)]).encode();
        expect(() => AppData.decode(badDate), throwsFormatException, reason: date);
      }
      const badTime = AppData(history: [FocusRecord(startedAt: 9000000000000000, ms: 1, goal: 'work', completed: true)]);
      expect(() => AppData.decode(badTime.encode()), throwsFormatException);
    });
  });

  group('app state', () {
    late FakeNative native;

    Future<AppState> open([AppData data = const AppData()]) async {
      SharedPreferences.setMockInitialValues({'data': data.encode()});
      final app = AppState(await SharedPreferences.getInstance());
      await app.start(withStore: false);
      return app;
    }

    setUp(() => native = FakeNative());

    test('a session that ended while the app was closed is recorded once', () async {
      final app = await open(const AppData(active: ActiveSession(startedAt: 5, totalMs: 3600000, goal: 'work', strict: false)));
      expect(app.data.history.single.completed, isTrue);
      expect(app.data.active, isNull);
      expect(app.justCompleted, isNotNull);
      await app.sync();
      expect(app.data.history, hasLength(1));
    });

    test('parallel syncs record a finished session once', () async {
      final app = await open();
      await app.startSession();
      native.session = null;
      await Future.wait([app.sync(), app.sync(), app.sync()]);
      expect(app.data.history, hasLength(1));
    });

    test('a sync under way when a session starts does not count it as finished', () async {
      final app = await open();
      final gate = Completer<void>();
      native.stateGate = gate.future;
      final early = app.sync();
      final starting = app.startSession();
      await pumpEventQueue();
      gate.complete();
      await Future.wait([early, starting]);
      expect(app.data.history, isEmpty);
      expect(app.session, isNotNull);
      expect(app.data.active, isNotNull);
    });

    test('a strict session cannot be paused or stopped and locks changes', () async {
      final app = await open(const AppData(strict: true));
      await app.startSession();
      await app.togglePause();
      await app.stopSession();
      expect(app.session, isNotNull);
      expect(native.calls, isNot(contains('stopSession')));
      expect(native.calls, isNot(contains('pauseSession')));
      expect(app.locked, isTrue);
    });

    test('strict mode also locks during a plan item and after a used-up limit', () async {
      final planned = await open(AppData(strict: true, blocked: const ['a'], plan: [always]));
      expect(planned.locked, isTrue);
      native.exhausted = ['a'];
      expect((await open(const AppData(strict: true))).locked, isTrue);
      expect((await open()).locked, isFalse);
    });

    test('stopping early keeps the time but not as completed', () async {
      final app = await open();
      await app.startSession();
      native.session = {...native.session!, 'remainingMs': 60 * 60000 - 120000, 'paused': true};
      await app.sync();
      await app.stopSession();
      expect(app.data.history.single.completed, isFalse);
      expect(app.data.history.single.ms, 120000);
    });

    test('a start the system refuses leaves no session behind', () async {
      final app = await open();
      native.failStart = true;
      await expectLater(app.startSession(), throwsException);
      expect(app.data.active, isNull);
      await app.sync();
      expect(app.data.history, isEmpty);
    });

    test('the free plan enforces three apps and one limit, PRO all', () async {
      final app = await open(const AppData(blocked: ['a', 'b', 'c', 'd'], limits: {'a': 5, 'b': 5}));
      expect(native.config['blocked'], ['a', 'b', 'c']);
      expect(native.config['limits'], {'a': 5});
      app.setPro(true);
      await pumpEventQueue();
      expect(native.config['blocked'], hasLength(4));
      expect(native.config['limits'], hasLength(2));
    });

    test('only blocking plan items reach the native side', () async {
      await open(AppData(plan: [item(), item(block: false)]));
      expect(native.config['schedules'], hasLength(1));
    });

    test('unreadable saved data is kept aside, not lost', () async {
      SharedPreferences.setMockInitialValues({'data': 'oops'});
      final prefs = await SharedPreferences.getInstance();
      AppState(prefs);
      await pumpEventQueue();
      expect(prefs.getString('data.broken'), 'oops');
    });
  });

  group('texts', () {
    tearDown(() => language = 'uz');

    test('every key has three languages with the same parts', () {
      final part = RegExp(r'\{\w+\}');
      texts.forEach((key, row) {
        expect(row, hasLength(3), reason: key);
        expect(row.any((s) => s.trim().isEmpty), isFalse, reason: key);
        final parts = row.map((s) => (part.allMatches(s).map((m) => m[0]).toList()..sort()).join()).toSet();
        expect(parts, hasLength(1), reason: key);
      });
    });

    test('Uzbek Cyrillic', () {
      language = 'uz-Cyrl';
      expect(t('noAccount'), 'Ҳисобингиз йўқми? Рўйхатдан ўтинг');
      expect(t('blockButton'), 'Бош экранга қайтиш');
      expect(t('email'), 'Имейл');
      expect(t('copyAsk'), 'Қайси маълумот қолсин?');
      expect(t('minutes', {'n': 5}), '5 дақиқа');
      expect(t('limitFor', {'app': 'Chess'}), 'Chess: кунлик лимит');
      expect(t('doneBody'), 'Натижангизни FOKUS’да кўринг.');
      expect(const AppData(lang: 'uz-Cyrl').encode(), contains('uz-Cyrl'));
      expect(AppData.decode(const AppData(lang: 'uz-Cyrl').encode()).lang, 'uz-Cyrl');
      final names = RegExp(r'FOKUS|PRO|SMS|Google|Apple|Screen Time|Xiaomi|Oppo|Vivo|\{\w+\}');
      for (final key in texts.keys) {
        expect(t(key).replaceAll(names, ''), isNot(matches(RegExp('[a-zA-Z‘]'))), reason: key);
      }
    });

    test('every key used in the code exists', () {
      final use = RegExp(r"\bt\(\s*'([^'$]+)'");
      for (final file in Directory('lib').listSync(recursive: true).whereType<File>()) {
        for (final m in use.allMatches(file.readAsStringSync())) {
          expect(texts, contains(m[1]), reason: file.path);
        }
      }
    });

    test('durations and clocks', () {
      expect(duration(85 * 60000), '1 soat 25 daqiqa');
      expect(duration(0), '0 daqiqa');
      expect(hms(3600000), '01:00:00');
      expect(hms(1), '00:00:01');
      expect(clock(1440), '00:00');
    });
  });
}
