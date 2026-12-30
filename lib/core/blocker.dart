import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';

class InstalledApp {
  const InstalledApp(this.id, this.name, this.category);
  final String id;
  final String name;
  final String category;
}

class Permissions {
  const Permissions({this.usage = false, this.overlay = false, this.notifications = false, this.screenTime = false});

  final bool usage;
  final bool overlay;
  final bool notifications;

  /// iOS: Family Controls.
  final bool screenTime;

  bool get canBlock => isIos ? screenTime : usage && overlay;
}

class NativeSession {
  const NativeSession({
    required this.startedAt,
    required this.totalMs,
    required this.remainingMs,
    required this.paused,
    required this.strict,
  });

  final int startedAt;
  final int totalMs;
  final int remainingMs;
  final bool paused;
  final bool strict;
}

class NativeState {
  const NativeState(this.session, this.exhausted);
  final NativeSession? session;

  /// Apps (or the iOS limit group) whose daily limit is used up.
  final Set<String> exhausted;
}

class DayUsage {
  const DayUsage(this.date, this.apps);
  final String date;
  final Map<String, int> apps;
  int get total => apps.values.fold(0, (a, b) => a + b);
}

class UsageReport {
  const UsageReport(this.days, this.hours);
  final List<DayUsage> days;
  final List<int> hours;
}

bool get isIos => defaultTargetPlatform == TargetPlatform.iOS;

/// The native enforcement: MainActivity.kt on Android, BlockerChannel.swift on iOS.
class Blocker {
  const Blocker();

  static const _channel = MethodChannel('uz.fokus/blocker');

  Future<Permissions> permissions() async {
    final m = await _channel.invokeMapMethod<String, bool>('permissions') ?? const {};
    return Permissions(
      usage: m['usage'] ?? false,
      overlay: m['overlay'] ?? false,
      notifications: m['notifications'] ?? false,
      screenTime: m['screenTime'] ?? false,
    );
  }

  /// `usage`, `overlay`, `notifications`, `app` (the app's own settings page) or `screenTime`.
  Future<void> requestPermission(String kind) => _channel.invokeMethod('requestPermission', {'kind': kind});

  Future<void> applyConfig(String json) => _channel.invokeMethod('applyConfig', {'config': json});

  Future<void> startSession({required int ms, required bool blockAll, required bool strict, required String goal}) =>
      _channel.invokeMethod('startSession', {'ms': ms, 'blockAll': blockAll, 'strict': strict, 'goal': goal});

  Future<void> pauseSession() => _channel.invokeMethod('pauseSession');
  Future<void> resumeSession() => _channel.invokeMethod('resumeSession');
  Future<void> stopSession() => _channel.invokeMethod('stopSession');

  Future<NativeState> state() async {
    final m = await _channel.invokeMapMethod<String, dynamic>('state') ?? const {};
    final s = (m['session'] as Map?)?.cast<String, dynamic>();
    return NativeState(
      s == null
          ? null
          : NativeSession(
              startedAt: s['startedAt'] as int,
              totalMs: s['totalMs'] as int,
              remainingMs: s['remainingMs'] as int,
              paused: s['paused'] as bool,
              strict: s['strict'] as bool,
            ),
      {...((m['exhausted'] as List?) ?? const []).cast<String>()},
    );
  }

  /// Android only: iOS never tells an app what is installed.
  Future<List<InstalledApp>> apps() async {
    final list = await _channel.invokeListMethod<Map>('apps') ?? const [];
    return [for (final a in list) InstalledApp(a['id'] as String, a['name'] as String, a['category'] as String)];
  }

  Future<Uint8List?> icon(String id) => _channel.invokeMethod<Uint8List>('icon', {'id': id});

  /// Null when the system does not share usage (iOS, or no permission yet).
  Future<UsageReport?> usage(int days) async {
    if (isIos) return null;
    final m = await _channel.invokeMapMethod<String, dynamic>('usage', {'days': days});
    if (m == null) return null;
    return UsageReport([
      for (final d in (m['days'] as List).cast<Map>())
        DayUsage(d['date'] as String, (d['apps'] as Map).cast<String, int>()),
    ], (m['hours'] as List).cast<int>());
  }

  /// iOS: opens Apple's picker for `blocked`, `limited` or `allowed` apps.
  /// Returns how many were chosen, or -1 when the choice exceeded [max] and was not saved.
  Future<int> pickApps(String kind, {required String title, required String done, required String cancel, int? max}) async =>
      await _channel.invokeMethod<int>('pickApps', {'kind': kind, 'title': title, 'done': done, 'cancel': cancel, 'max': max}) ?? 0;

  /// iOS: how many apps each picker list holds.
  Future<Map<String, int>> selections() async =>
      await _channel.invokeMapMethod<String, int>('selections') ?? const {};

  /// iOS: whether StoreKit reports a paid subscription right now.
  Future<bool> hasStoreKitSubscription(Set<String> ids) async =>
      await _channel.invokeMethod<bool>('subscribed', {'ids': ids.toList()}) ?? false;
}
