import 'dart:convert';

import 'i18n.dart';

/// A day as `yyyy-MM-dd`, the form native code and saved data use.
String dayKey(DateTime d) =>
    '${d.year.toString().padLeft(4, '0')}-${d.month.toString().padLeft(2, '0')}-${d.day.toString().padLeft(2, '0')}';

/// The day of a [dayKey], or null when [key] is not one.
DateTime? parseDay(String key) {
  final d = DateTime.tryParse(key);
  return d != null && dayKey(d) == key ? d : null;
}

/// A moment read from a file. Generous, since a phone's clock may be wrong: 1970 to 9999.
int _checkedTime(int ms) =>
    ms >= 0 && ms < 253402300800000 ? ms : throw const FormatException('time out of range');

int _checkedLength(int ms) => ms >= 0 && ms <= 86400000 ? ms : throw const FormatException('length out of range');

/// Midnight [days] after [d]; safe across daylight saving changes.
DateTime addDays(DateTime d, int days) => DateTime(d.year, d.month, d.day + days);

const freeBlockedApps = 3;
const freeLimits = 1;
const minSessionMinutes = 5;
const maxSessionMinutes = 12 * 60;

/// What the user is focusing on; the key names both the label and the icon.
const goals = ['study', 'reading', 'work', 'sport', 'language', 'family', 'rest', 'other'];

/// An activity in the user's plan: weekly on [days] (1 = Monday), or once on [date].
class PlanItem {
  const PlanItem({
    required this.id,
    required this.title,
    required this.goal,
    required this.start,
    required this.end,
    this.days = const {},
    this.date,
    this.block = true,
    this.remind = true,
    this.done = const {},
  });

  final String id;
  final String title;
  final String goal;

  /// Minutes from midnight. An [end] at or before [start] is on the next day.
  final int start;
  final int end;
  final Set<int> days;
  final String? date;
  final bool block;
  final bool remind;

  /// Day keys on which the item was ticked off.
  final Set<String> done;

  bool occursOn(DateTime day) => days.isEmpty ? date == dayKey(day) : days.contains(day.weekday);

  bool activeAt(DateTime now) {
    final minute = now.hour * 60 + now.minute;
    if (start < end) return occursOn(now) && minute >= start && minute < end;
    return (minute >= start && occursOn(now)) || (minute < end && occursOn(addDays(now, -1)));
  }

  PlanItem toggleDone(DateTime day) {
    final key = dayKey(day);
    return copyWith(done: done.contains(key) ? ({...done}..remove(key)) : {...done, key});
  }

  PlanItem copyWith({Set<String>? done}) => PlanItem(
    id: id,
    title: title,
    goal: goal,
    start: start,
    end: end,
    days: days,
    date: date,
    block: block,
    remind: remind,
    done: done ?? this.done,
  );

  Map<String, dynamic> toJson() => {
    'id': id,
    'title': title,
    'goal': goal,
    'start': start,
    'end': end,
    'days': days.toList()..sort(),
    'date': date,
    'block': block,
    'remind': remind,
    'done': done.toList(),
  };

  factory PlanItem.fromJson(Map<String, dynamic> j) {
    final start = j['start'] as int, end = j['end'] as int;
    final days = {...(j['days'] as List).cast<int>()};
    final date = j['date'] as String?;
    if (date != null && parseDay(date) == null) throw const FormatException('plan date');
    if (start < 0 || start >= 1440 || end < 0 || end > 1440 || days.any((d) => d < 1 || d > 7)) {
      throw const FormatException('plan item out of range');
    }
    return PlanItem(
      id: j['id'] as String,
      title: j['title'] as String,
      goal: goals.contains(j['goal']) ? j['goal'] as String : 'other',
      start: start,
      end: end,
      days: days,
      date: date,
      block: j['block'] as bool,
      remind: j['remind'] as bool,
      done: {...(j['done'] as List).cast<String>()},
    );
  }
}

/// A finished focus session.
class FocusRecord {
  const FocusRecord({required this.startedAt, required this.ms, required this.goal, required this.completed});

  final int startedAt;
  final int ms;
  final String goal;

  /// False when the user stopped before the time was up.
  final bool completed;

  DateTime get start => DateTime.fromMillisecondsSinceEpoch(startedAt);

  Map<String, dynamic> toJson() => {'at': startedAt, 'ms': ms, 'goal': goal, 'ok': completed};

  factory FocusRecord.fromJson(Map<String, dynamic> j) => FocusRecord(
    startedAt: _checkedTime(j['at'] as int),
    ms: _checkedLength(j['ms'] as int),
    goal: j['goal'] as String,
    completed: j['ok'] as bool,
  );
}

/// The session as Dart remembers it, to record the result after native code ended it.
class ActiveSession {
  const ActiveSession({required this.startedAt, required this.totalMs, required this.goal, required this.strict});

  final int startedAt;
  final int totalMs;
  final String goal;
  final bool strict;

  Map<String, dynamic> toJson() => {'at': startedAt, 'ms': totalMs, 'goal': goal, 'strict': strict};

  factory ActiveSession.fromJson(Map<String, dynamic> j) => ActiveSession(
    startedAt: _checkedTime(j['at'] as int),
    totalMs: _checkedLength(j['ms'] as int),
    goal: j['goal'] as String,
    strict: j['strict'] as bool,
  );
}

/// Everything the user owns. Saved as one JSON text, which is also the backup file.
class AppData {
  const AppData({
    this.name = '',
    this.onboarded = false,
    this.lang = 'uz',
    this.theme = 'dark',
    this.enabled = true,
    this.strict = false,
    this.motivation = true,
    this.goal = 'study',
    this.minutes = 60,
    this.blockAll = false,
    this.blocked = const [],
    this.limits = const {},
    this.iosLimitMinutes = 0,
    this.plan = const [],
    this.history = const [],
    this.active,
  });

  final String name;
  final bool onboarded;
  final String lang;

  /// `dark`, `light` or `system`.
  final String theme;

  /// The master switch: off means sessions are a plain timer.
  final bool enabled;
  final bool strict;
  final bool motivation;
  final String goal;
  final int minutes;

  /// Full detox: a session blocks every app except calls, SMS and settings.
  final bool blockAll;

  /// Android package names, in the order chosen. On iOS the system keeps the choice.
  final List<String> blocked;

  /// Daily minutes per Android package.
  final Map<String, int> limits;

  /// Daily minutes for the one iOS limit group; 0 is off.
  final int iosLimitMinutes;
  final List<PlanItem> plan;
  final List<FocusRecord> history;
  final ActiveSession? active;

  AppData copyWith({
    String? name,
    bool? onboarded,
    String? lang,
    String? theme,
    bool? enabled,
    bool? strict,
    bool? motivation,
    String? goal,
    int? minutes,
    bool? blockAll,
    List<String>? blocked,
    Map<String, int>? limits,
    int? iosLimitMinutes,
    List<PlanItem>? plan,
    List<FocusRecord>? history,
    ActiveSession? Function()? active,
  }) => AppData(
    name: name ?? this.name,
    onboarded: onboarded ?? this.onboarded,
    lang: lang ?? this.lang,
    theme: theme ?? this.theme,
    enabled: enabled ?? this.enabled,
    strict: strict ?? this.strict,
    motivation: motivation ?? this.motivation,
    goal: goal ?? this.goal,
    minutes: minutes ?? this.minutes,
    blockAll: blockAll ?? this.blockAll,
    blocked: blocked ?? this.blocked,
    limits: limits ?? this.limits,
    iosLimitMinutes: iosLimitMinutes ?? this.iosLimitMinutes,
    plan: plan ?? this.plan,
    history: history ?? this.history,
    active: active == null ? this.active : active(),
  );

  String encode() => jsonEncode({
    'version': 1,
    'name': name,
    'onboarded': onboarded,
    'lang': lang,
    'theme': theme,
    'enabled': enabled,
    'strict': strict,
    'motivation': motivation,
    'goal': goal,
    'minutes': minutes,
    'blockAll': blockAll,
    'blocked': blocked,
    'limits': limits,
    'iosLimitMinutes': iosLimitMinutes,
    'plan': [for (final p in plan) p.toJson()],
    'history': [for (final r in history) r.toJson()],
    'active': active?.toJson(),
  });

  /// Throws [FormatException] for anything that is not a FOKUS file.
  factory AppData.decode(String text) {
    try {
      final j = jsonDecode(text) as Map<String, dynamic>;
      if (j['version'] != 1) throw const FormatException('unknown version');
      final limits = (j['limits'] as Map).cast<String, int>();
      if (limits.values.any((m) => m < 1 || m > 1440)) throw const FormatException('limit out of range');
      return AppData(
        name: j['name'] as String,
        onboarded: j['onboarded'] as bool,
        lang: languages.containsKey(j['lang']) ? j['lang'] as String : 'uz',
        theme: j['theme'] as String,
        enabled: j['enabled'] as bool,
        strict: j['strict'] as bool,
        motivation: j['motivation'] as bool,
        goal: goals.contains(j['goal']) ? j['goal'] as String : 'other',
        minutes: (j['minutes'] as int).clamp(minSessionMinutes, maxSessionMinutes),
        blockAll: j['blockAll'] as bool,
        blocked: (j['blocked'] as List).cast<String>().toList(),
        limits: {...limits},
        iosLimitMinutes: (j['iosLimitMinutes'] as int).clamp(0, 1440),
        plan: [for (final p in j['plan'] as List) PlanItem.fromJson(p as Map<String, dynamic>)],
        history: [for (final r in j['history'] as List) FocusRecord.fromJson(r as Map<String, dynamic>)],
        active: j['active'] == null ? null : ActiveSession.fromJson(j['active'] as Map<String, dynamic>),
      );
    } on TypeError catch (e) {
      throw FormatException('not a FOKUS file: $e');
    }
  }
}
