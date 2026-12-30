import 'dart:async';
import 'dart:convert';

import 'package:flutter/widgets.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'billing.dart';
import 'blocker.dart';
import 'cloud.dart';
import 'i18n.dart';
import 'models.dart';
import 'reminders.dart';

/// The app's single state holder: the user's data, the native session and PRO.
class AppState extends ChangeNotifier with WidgetsBindingObserver {
  AppState(this._prefs, {this.blocker = const Blocker(), this.reminders, this.cloud}) {
    final saved = _prefs.getString(_dataKey);
    if (saved != null) {
      try {
        data = AppData.decode(saved);
      } on FormatException catch (e) {
        // Keep the unreadable text so it can still be rescued; the app starts fresh.
        debugPrint('saved data unreadable: $e');
        _prefs.setString('$_dataKey.broken', saved);
      }
    }
    _bought = _prefs.getBool(_proKey) ?? false;
    language = data.lang;
    cloud
      ?..local = _forCloud
      ..localIsEmpty = _nothingToLose
      ..restore = _fromCloud
      ..addListener(_accountChanged);
    pro = _bought || gifted;
  }

  static const _dataKey = 'data';
  static const _proKey = 'pro';

  final SharedPreferences _prefs;
  final Blocker blocker;
  final Reminders? reminders;

  /// The account and its copy of [data]; null when accounts are not set up.
  final CloudSync? cloud;
  late final billing = Billing(blocker, onChanged: setPro, onError: () => purchaseFailed.value++);

  /// Counts store errors, so the paywall can show each one.
  final purchaseFailed = ValueNotifier(0);

  AppData data = const AppData();

  /// From the store or as a gift; see [_applyPro].
  bool pro = false;
  bool _bought = false;

  /// PRO comes from the administrator and not from a subscription.
  bool get gifted => !_bought && (cloud?.giftUntil ?? 0) > DateTime.now().millisecondsSinceEpoch;
  Permissions permissions = const Permissions();
  NativeSession? session;
  Set<String> exhausted = const {};

  /// iOS: how many apps are in each picker list. Empty on Android.
  Map<String, int> selections = const {};

  /// Set once when a session has just been completed, for the congratulation.
  FocusRecord? justCompleted;

  /// Monotonic time since [session] was read.
  final _sinceSync = Stopwatch();
  Future<void>? _syncing;

  Future<void> start({bool withStore = true}) async {
    WidgetsBinding.instance.addObserver(this);
    try {
      await sync();
      await _pushConfig();
    } on Exception catch (e) {
      debugPrint('start failed: $e'); // the app must open even so
    }
    if (withStore) unawaited(billing.start());
    unawaited(cloud?.sync());
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    billing.dispose();
    cloud?.dispose();
    super.dispose();
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state != AppLifecycleState.resumed) return;
    unawaited(sync());
    _applyPro(); // a gift may have run out
    if (billing.started) unawaited(billing.refresh());
    unawaited(cloud?.sync());
  }

  int get remainingMs {
    final s = session;
    if (s == null) return 0;
    return s.paused ? s.remainingMs : (s.remainingMs - _sinceSync.elapsedMilliseconds).clamp(0, s.totalMs);
  }

  bool get _scheduleActive =>
      data.enabled && (data.blocked.isNotEmpty || (selections['blocked'] ?? 0) > 0) && data.plan.any((p) => p.block && p.activeAt(DateTime.now()));

  /// Strict mode is holding: nothing that would loosen the blocking may change.
  bool get locked =>
      (session?.strict ?? false) || (data.strict && data.enabled && (_scheduleActive || exhausted.isNotEmpty));

  List<String> get activeBlocked => pro ? data.blocked : data.blocked.take(freeBlockedApps).toList();
  Map<String, int> get activeLimits => pro ? data.limits : Map.fromEntries(data.limits.entries.take(freeLimits));

  /// Reads the native side and records a session that ended meanwhile.
  Future<void> sync() => _syncing ??= _sync().whenComplete(() => _syncing = null);

  /// [sync] for after a change: one already under way may have read the state before it.
  Future<void> _resync() async {
    await _syncing;
    await sync();
  }

  Future<void> _sync() async {
    // Taken before the native state: a session started while this runs has not ended.
    final active = data.active;
    permissions = await blocker.permissions();
    final state = await blocker.state();
    session = state.session;
    exhausted = state.exhausted;
    if (isIos) selections = await blocker.selections();
    _sinceSync
      ..reset()
      ..start();
    if (active != null && identical(active, data.active) && session == null) {
      final record = FocusRecord(startedAt: active.startedAt, ms: active.totalMs, goal: active.goal, completed: true);
      justCompleted = record;
      data = data.copyWith(history: [...data.history, record], active: () => null);
      await _save();
    }
    notifyListeners();
  }

  /// Saves [next] and hands it to the native side and the reminders.
  Future<void> update(AppData next) async {
    data = next;
    language = next.lang;
    notifyListeners();
    await _save();
    await _pushConfig();
  }

  Future<void> startSession() async {
    if (session != null) return;
    final d = data;
    final ms = d.minutes * 60000;
    await blocker.startSession(ms: ms, blockAll: d.blockAll && pro, strict: d.strict, goal: t('goal_${d.goal}'));
    final startedAt = DateTime.now().millisecondsSinceEpoch;
    data = d.copyWith(active: () => ActiveSession(startedAt: startedAt, totalMs: ms, goal: d.goal, strict: d.strict));
    await _save();
    await _resync();
    await _remind();
  }

  Future<void> togglePause() async {
    final s = session;
    if (s == null || s.strict) return;
    await (s.paused ? blocker.resumeSession() : blocker.pauseSession());
    await _resync();
    await _remind();
  }

  Future<void> stopSession() async {
    final active = data.active;
    if (session?.strict ?? true) return;
    final spent = session!.totalMs - remainingMs;
    // Forgotten first, so that a sync under way cannot record it as completed.
    data = data.copyWith(active: () => null);
    try {
      await blocker.stopSession();
    } on Exception {
      data = data.copyWith(active: () => active);
      rethrow;
    }
    if (active != null) {
      final record = FocusRecord(startedAt: active.startedAt, ms: spent, goal: active.goal, completed: false);
      // Less than a minute is a misclick, not focus time.
      data = data.copyWith(history: spent < 60000 ? null : [...data.history, record]);
    }
    await _save();
    await _resync();
    await _remind();
  }

  void setPro(bool value) {
    if (value == _bought) return;
    _bought = value;
    unawaited(_prefs.setBool(_proKey, value));
    _applyPro();
    notifyListeners();
  }

  void _accountChanged() {
    _applyPro();
    notifyListeners();
  }

  void _applyPro() {
    final next = _bought || gifted;
    if (next == pro) return;
    pro = next;
    unawaited(_pushConfig());
    notifyListeners();
  }

  /// Restores a backup. The running session and the onboarding stay as they are.
  Future<void> importBackup(String text) {
    final active = data.active;
    return update(AppData.decode(text).copyWith(onboarded: true, active: () => active));
  }

  bool _nothingToLose() =>
      data.history.isEmpty &&
      data.plan.isEmpty &&
      data.blocked.isEmpty &&
      data.limits.isEmpty &&
      !data.strict &&
      data.iosLimitMinutes == 0 &&
      selections.values.every((count) => count == 0);

  /// What the account keeps: all but the running session, which belongs to this phone.
  String _forCloud() => data.copyWith(active: () => null).encode();

  Future<bool> _fromCloud(String text) async {
    if (locked) return false;
    await importBackup(text);
    return true;
  }

  Future<void> _save() async {
    await _prefs.setString(_dataKey, data.encode());
    if (data.onboarded) cloud?.changed();
  }

  Future<void> _pushConfig() async {
    await blocker.applyConfig(nativeConfig());
    await _remind();
  }

  Future<void> _remind() async =>
      reminders?.reschedule(data, iosSessionLeftMs: session == null || session!.paused ? null : remainingMs);

  @visibleForTesting
  String nativeConfig() => jsonEncode({
    'enabled': data.enabled,
    'blocked': activeBlocked,
    'limits': activeLimits,
    'iosLimitMinutes': data.iosLimitMinutes,
    'schedules': [
      for (final p in data.plan.where((p) => p.block))
        {'title': p.title, 'days': p.days.toList()..sort(), 'date': p.date, 'start': p.start, 'end': p.end},
    ],
    'texts': {
      for (final k in const [
        'blockTitle', 'blockButton', 'sessionBody', 'sessionBodyShort', 'scheduleBody', 'limitBody', //
        'doneTitle', 'doneBody', 'guardTitle', 'guardBody',
      ])
        k: t(k),
    },
  });
}

/// Gives the screens the state and rebuilds them when it changes.
class AppScope extends InheritedNotifier<AppState> {
  const AppScope({super.key, required AppState app, required super.child}) : super(notifier: app);

  static AppState of(BuildContext context) => context.dependOnInheritedWidgetOfExactType<AppScope>()!.notifier!;

  /// For callbacks: no rebuild subscription.
  static AppState read(BuildContext context) => context.getInheritedWidgetOfExactType<AppScope>()!.notifier!;
}
