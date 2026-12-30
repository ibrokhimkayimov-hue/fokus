import 'models.dart';

/// Days in a row with a completed session, ending today, or yesterday while today is still open.
int currentStreak(List<FocusRecord> history, DateTime now) {
  final days = _completedDays(history);
  var day = days.contains(dayKey(now)) ? addDays(now, 0) : addDays(now, -1);
  var count = 0;
  while (days.contains(dayKey(day))) {
    count++;
    day = addDays(day, -1);
  }
  return count;
}

int bestStreak(List<FocusRecord> history) {
  final days = _completedDays(history);
  var best = 0;
  for (final key in days) {
    var day = DateTime.parse(key);
    if (days.contains(dayKey(addDays(day, -1)))) continue; // not the first day of a run
    var count = 0;
    while (days.contains(dayKey(day))) {
      count++;
      day = addDays(day, 1);
    }
    if (count > best) best = count;
  }
  return best;
}

Set<String> _completedDays(List<FocusRecord> history) => {
  for (final r in history)
    if (r.completed) dayKey(r.start),
};

/// Focus time for each of the last [days] days, oldest first.
List<int> focusPerDay(List<FocusRecord> history, DateTime now, int days) {
  final byDay = <String, int>{};
  for (final r in history) {
    byDay.update(dayKey(r.start), (v) => v + r.ms, ifAbsent: () => r.ms);
  }
  return [for (var i = days - 1; i >= 0; i--) byDay[dayKey(addDays(now, -i))] ?? 0];
}

/// Focus time for each hour the sessions of [now]'s day started in.
List<int> focusPerHour(List<FocusRecord> history, DateTime now) {
  final hours = List.filled(24, 0);
  for (final r in history.where((r) => dayKey(r.start) == dayKey(now))) {
    hours[r.start.hour] += r.ms;
  }
  return hours;
}

/// Change in percent from [before] to [after]; null when there is nothing to compare with.
int? changePercent(int before, int after) => before == 0 ? null : ((after - before) * 100 / before).round();

/// Streak badges in days, then the "master of discipline" badge for completed sessions.
const streakBadges = [3, 7, 14, 30, 90];
const masterSessions = 100;
