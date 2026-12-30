import 'dart:convert';

import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';

/// Stands in for MainActivity.kt: remembers the calls and answers with [session] and friends.
class FakeNative {
  FakeNative({this.ios = false}) {
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger.setMockMethodCallHandler(
      const MethodChannel('uz.fokus/blocker'),
      _handle,
    );
  }

  /// Answers like BlockerChannel.swift: Screen Time permission, picker counts, no usage numbers.
  final bool ios;
  final calls = <String>[];
  Map<String, dynamic>? session;
  Map<String, dynamic> config = {};
  List<String> exhausted = [];
  bool granted = true;
  bool failStart = false;

  /// Holds the answer to `state` back, to run something meanwhile.
  Future<void>? stateGate;

  Future<Object?> _handle(MethodCall call) async {
    calls.add(call.method);
    switch (call.method) {
      case 'permissions':
        return {'usage': granted, 'overlay': granted, 'notifications': granted, if (ios) 'screenTime': granted};
      case 'applyConfig':
        config = jsonDecode((call.arguments as Map)['config'] as String) as Map<String, dynamic>;
      case 'startSession':
        if (failStart) throw PlatformException(code: 'native');
        final a = call.arguments as Map;
        session = {'startedAt': 0, 'totalMs': a['ms'], 'remainingMs': a['ms'], 'paused': false, 'strict': a['strict']};
      case 'pauseSession':
        session = {...session!, 'paused': true};
      case 'resumeSession':
        session = {...session!, 'paused': false};
      case 'stopSession':
        session = null;
      case 'state':
        final answer = {'session': session, 'exhausted': exhausted};
        await stateGate;
        return answer;
      case 'selections':
        return {'blocked': 3, 'limited': 1, 'allowed': 0};
      case 'apps':
        return [
          {'id': 'com.instagram.android', 'name': 'Instagram', 'category': 'social'},
          {'id': 'com.google.android.youtube', 'name': 'YouTube', 'category': 'video'},
          {'id': 'org.telegram.messenger', 'name': 'Telegram', 'category': 'other'},
          {'id': 'com.game', 'name': 'Juda uzun nomli qiziqarli o‘yin ilovasi', 'category': 'game'},
          {'id': 'com.bank', 'name': 'Bank', 'category': 'other'},
        ];
      case 'usage':
        if (ios) return null;
        final now = DateTime.now();
        return {
          'days': [
            for (var i = 29; i >= 0; i--)
              {
                'date': DateTime(now.year, now.month, now.day - i).toIso8601String().substring(0, 10),
                'apps': {'com.instagram.android': 3600000 + i * 100000, 'com.google.android.youtube': 1800000},
              },
          ],
          'hours': [for (var h = 0; h < 24; h++) h * 60000],
        };
    }
    return null;
  }
}
