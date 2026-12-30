import 'package:flutter_local_notifications/flutter_local_notifications.dart';
import 'package:timezone/data/latest_10y.dart' as tzdata;
import 'package:timezone/timezone.dart' as tz;

import 'blocker.dart';
import 'i18n.dart';
import 'models.dart';

/// Plan reminders, the daily motivation line and, on iOS, the end of a session
/// (on Android the focus service announces it).
class Reminders {
  final _plugin = FlutterLocalNotificationsPlugin();

  static const _sessionEndId = 1;
  static const _motivationHour = 9;
  static const _motivationCount = 7;

  /// iOS keeps at most 64 pending notifications.
  static const _maxPlan = 50;

  Future<void> init() async {
    tzdata.initializeTimeZones();
    await _plugin.initialize(
      settings: const InitializationSettings(
        android: AndroidInitializationSettings('ic_stat_fokus'),
        iOS: DarwinInitializationSettings(
          requestAlertPermission: false,
          requestBadgePermission: false,
          requestSoundPermission: false,
        ),
      ),
    );
  }

  /// Replaces everything scheduled with what [data] asks for.
  Future<void> reschedule(AppData data, {int? iosSessionLeftMs}) async {
    await _plugin.cancelAllPendingNotifications();
    final now = DateTime.now();
    if (isIos && iosSessionLeftMs != null) {
      await _schedule(_sessionEndId, now.add(Duration(milliseconds: iosSessionLeftMs)), t('doneTitle'), t('doneBody'));
    }
    if (data.motivation) {
      for (var i = 0; i < _motivationCount; i++) {
        final day = addDays(now, i);
        final at = DateTime(day.year, day.month, day.day, _motivationHour);
        await _schedule(10 + i, at.isAfter(now) ? at : at.add(const Duration(days: 7)), 'FOKUS', t('quote${i + 1}'), weekly: true);
      }
    }
    var id = 100;
    for (final item in data.plan.where((p) => p.remind)) {
      for (var i = 0; i <= 7; i++) {
        final day = addDays(now, i);
        final at = DateTime(day.year, day.month, day.day, item.start ~/ 60, item.start % 60);
        // The eighth day only covers an item whose time today has already passed.
        if (!item.occursOn(day) || !at.isAfter(now) || (i == 7 && !_passedToday(item, now))) continue;
        if (id >= 100 + _maxPlan) return;
        await _schedule(id++, at, item.title, t('planStarts'), weekly: item.days.isNotEmpty);
      }
      if (item.days.isEmpty && item.date != null) {
        final day = DateTime.parse(item.date!);
        final at = DateTime(day.year, day.month, day.day, item.start ~/ 60, item.start % 60);
        if (day.isAfter(addDays(now, 7)) && id < 100 + _maxPlan) await _schedule(id++, at, item.title, t('planStarts'));
      }
    }
  }

  bool _passedToday(PlanItem item, DateTime now) =>
      item.occursOn(now) && item.start <= now.hour * 60 + now.minute;

  // shortcut: weekly repeats are kept in UTC, so where clocks change they move by
  // an hour until the app is opened again; use a local time zone if that matters.
  Future<void> _schedule(int id, DateTime at, String title, String body, {bool weekly = false}) => _plugin.zonedSchedule(
    id: id,
    scheduledDate: tz.TZDateTime.from(at, tz.UTC),
    title: title,
    body: body,
    notificationDetails: NotificationDetails(
      android: AndroidNotificationDetails(
        'fokus_reminders',
        t('reminders'),
        importance: Importance.high,
        priority: Priority.high,
      ),
      iOS: const DarwinNotificationDetails(),
    ),
    androidScheduleMode: AndroidScheduleMode.inexactAllowWhileIdle,
    matchDateTimeComponents: weekly ? DateTimeComponents.dayOfWeekAndTime : null,
  );
}
