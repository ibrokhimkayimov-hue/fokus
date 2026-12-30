import 'package:flutter/material.dart';

import '../core/app_state.dart';
import '../core/blocker.dart';
import '../core/i18n.dart';
import '../core/models.dart';
import '../core/stats.dart';
import '../ui/palette.dart';
import '../ui/widgets.dart';
import 'apps.dart';
import 'paywall.dart';
import 'permissions.dart';

enum _Range { day, week, month }

class StatsScreen extends StatefulWidget {
  const StatsScreen({super.key});

  @override
  State<StatsScreen> createState() => _StatsScreenState();
}

class _StatsScreenState extends State<StatsScreen> {
  _Range _range = _Range.week;

  /// 30 days cover every range, and two weeks for the comparison.
  late Future<(UsageReport?, Map<String, String>)> _report = _load();

  Future<(UsageReport?, Map<String, String>)> _load() async {
    final blocker = AppScope.read(context).blocker;
    final report = await blocker.usage(30);
    if (report == null) return (null, const <String, String>{});
    return (report, {for (final a in await blocker.apps()) a.id: a.name});
  }

  @override
  Widget build(BuildContext context) {
    final app = AppScope.of(context);
    return AppPage(
      title: t('tabStats'),
      child: FutureBuilder(
        future: _report,
        builder: (context, snap) {
          if (snap.connectionState != ConnectionState.done) return const Center(child: CircularProgressIndicator());
          final (usage, names) = snap.data ?? (null, const <String, String>{});
          return RefreshIndicator(
            onRefresh: () {
              setState(() => _report = _load());
              return _report;
            },
            child: ListView(
              padding: const EdgeInsets.fromLTRB(20, 4, 20, 28),
              children: [
                Segments<_Range>(
                  values: {_Range.day: t('day'), _Range.week: t('week'), _Range.month: t('month')},
                  selected: _range,
                  onSelect: (r) => r == _Range.month && !app.pro ? openPaywall(context) : setState(() => _range = r),
                ),
                const SizedBox(height: 14),
                if (snap.hasError) ...[
                  Panel(child: Line(icon: Icons.error_outline_rounded, title: t('failed'))),
                  const SizedBox(height: 12),
                ] else if (usage == null && !isIos) ...[
                  Panel(
                    onTap: () => Navigator.push(context, MaterialPageRoute<void>(builder: (_) => const PermissionsScreen())),
                    child: Line(icon: Icons.query_stats_rounded, title: t('noUsageYet'), trailing: const Chevron()),
                  ),
                  const SizedBox(height: 12),
                ],
                ..._body(app, usage, names),
              ],
            ),
          );
        },
      ),
    );
  }

  List<Widget> _body(AppState app, UsageReport? usage, Map<String, String> names) {
    final now = DateTime.now();
    final history = app.data.history;
    final days = switch (_range) {
      _Range.day => 1,
      _Range.week => 7,
      _Range.month => 30,
    };
    final focus = focusPerDay(history, now, days).fold(0, (a, b) => a + b);
    final since = addDays(now, 1 - days);
    final sessions = history.where((r) => !r.start.isBefore(since)).length;
    // Without the system's numbers (iOS, or no permission) the chart shows focus time.
    final perDay = usage == null ? focusPerDay(history, now, 30) : [for (final d in usage.days) d.total];
    final values = _range == _Range.day ? (usage?.hours ?? focusPerHour(history, now)) : perDay.sublist(30 - days);
    final change = _range == _Range.week
        ? changePercent(perDay.sublist(16, 23).fold(0, (a, b) => a + b), perDay.sublist(23).fold(0, (a, b) => a + b))
        : null;

    return [
      Panel(
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(t(usage == null ? 'focusTime' : 'phoneTime'), style: TextStyle(fontSize: 15, color: context.pal.muted)),
            const SizedBox(height: 4),
            Text(duration(values.fold(0, (a, b) => a + b)), style: const TextStyle(fontSize: 26, fontWeight: FontWeight.w800)),
            // Less phone time is good news, less focus time is not.
            if (change != null) _Change(change, good: usage == null ? change >= 0 : change <= 0),
            const SizedBox(height: 18),
            BarChart(key: ValueKey(_range), values: values, labels: _labels(now, days), names: _names(now, days)),
          ],
        ),
      ),
      const SizedBox(height: 12),
      Panel(child: Line(icon: Icons.spa_rounded, color: context.pal.good, title: duration(focus), subtitle: t('savedTime'))),
      const SizedBox(height: 12),
      Panel(child: Line(icon: Icons.timer_outlined, title: t('times', {'n': sessions}), subtitle: t('sessionsCount'))),
      if (usage != null) ..._topApps(usage, names, days),
      if (usage == null && history.isEmpty)
        Padding(
          padding: const EdgeInsets.all(24),
          child: Text(t('emptyStats'), textAlign: TextAlign.center, style: TextStyle(fontSize: 15, color: context.pal.muted)),
        ),
    ];
  }

  List<String> _labels(DateTime now, int days) => switch (_range) {
    _Range.day => [for (var h = 0; h < 24; h++) h % 6 == 0 ? '$h' : ''],
    _Range.week => [for (var i = 6; i >= 0; i--) weekday(addDays(now, -i).weekday)],
    _Range.month => [for (var i = 29; i >= 0; i--) i % 7 == 1 ? '${addDays(now, -i).day}' : ''],
  };

  List<String> _names(DateTime now, int days) => _range == _Range.day
      ? [for (var h = 0; h < 24; h++) '${clock(h * 60)}–${clock((h + 1) * 60)}']
      : [for (var i = days - 1; i >= 0; i--) i == 0 ? t('today') : dayMonth(addDays(now, -i))];

  List<Widget> _topApps(UsageReport usage, Map<String, String> names, int days) {
    final totals = <String, int>{};
    for (final d in usage.days.sublist(30 - days)) {
      d.apps.forEach((id, ms) => totals.update(id, (v) => v + ms, ifAbsent: () => ms));
    }
    // An app without a name has been removed or has no icon: nothing the user could act on.
    final top = (totals.entries.where((e) => names.containsKey(e.key) && e.value >= 60000).toList()
          ..sort((a, b) => b.value.compareTo(a.value)))
        .take(5)
        .toList();
    if (top.isEmpty) return const [];
    return [
      Padding(
        padding: const EdgeInsets.fromLTRB(4, 24, 4, 12),
        child: Text(t('topApps'), style: const TextStyle(fontSize: 18, fontWeight: FontWeight.w700)),
      ),
      Panel(
        child: Column(
          children: [
            for (final (i, e) in top.indexed) ...[
              if (i > 0) const SizedBox(height: 16),
              Line(
                leading: AppIcon(e.key),
                title: names[e.key]!,
                trailing: Text(duration(e.value), style: TextStyle(fontSize: 14, color: context.pal.muted)),
              ),
            ],
          ],
        ),
      ),
    ];
  }
}

class _Change extends StatelessWidget {
  const _Change(this.percent, {required this.good});
  final int percent;
  final bool good;

  @override
  Widget build(BuildContext context) {
    final color = good ? context.pal.good : context.pal.danger;
    return Padding(
      padding: const EdgeInsets.only(top: 4),
      child: Row(
        children: [
          Icon(percent > 0 ? Icons.arrow_upward_rounded : Icons.arrow_downward_rounded, size: 17, color: color),
          Text(' ${percent.abs()}% ', style: TextStyle(fontSize: 15, fontWeight: FontWeight.w700, color: color)),
          Flexible(child: Text(t('vsLastWeek'), style: TextStyle(fontSize: 14, color: context.pal.muted))),
        ],
      ),
    );
  }
}
