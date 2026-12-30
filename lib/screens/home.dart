import 'package:flutter/cupertino.dart' show CupertinoTimerPicker, CupertinoTimerPickerMode;
import 'package:flutter/material.dart';

import '../core/app_state.dart';
import '../core/i18n.dart';
import '../core/models.dart';
import '../ui/palette.dart';
import '../ui/widgets.dart';
import 'focus.dart';
import 'paywall.dart';
import 'permissions.dart';

class HomeScreen extends StatelessWidget {
  const HomeScreen({super.key, required this.onOpenApps});
  final VoidCallback onOpenApps;

  static const _presets = [25, 60, 120];

  Future<void> _start(BuildContext context) async {
    final app = AppScope.read(context);
    final navigator = Navigator.of(context);
    if (app.session == null) {
      if (app.data.strict) {
        final time = duration(app.data.minutes * 60000);
        final go = await confirm(context, title: t('strictAsk'), body: t('strictAskBody', {'time': time}), yes: t('start'));
        if (!go || !context.mounted) return;
      }
      await guarded(context, app.startSession);
      if (app.session == null) return;
    }
    await navigator.push(MaterialPageRoute<void>(builder: (_) => const FocusScreen()));
  }

  Future<void> _pickMinutes(BuildContext context) async {
    final app = AppScope.read(context);
    final minutes = await showModalBottomSheet<int>(
      context: context,
      isScrollControlled: true,
      builder: (_) => _MinutesSheet(app.data.minutes),
    );
    if (minutes == null || !context.mounted) return;
    await guarded(context, () => app.update(app.data.copyWith(minutes: minutes)));
  }

  Future<void> _pickGoal(BuildContext context) async {
    final app = AppScope.read(context);
    final goal = await choose(context, title: t('currentGoal'), values: goalLabels(), selected: app.data.goal, icons: goalIcons);
    if (goal == null || !context.mounted) return;
    await guarded(context, () => app.update(app.data.copyWith(goal: goal)));
  }

  @override
  Widget build(BuildContext context) {
    final app = AppScope.of(context);
    final data = app.data;
    final idle = app.session == null;
    void set(AppData next) => guarded(context, () => app.update(next));

    return AppPage(
      child: ListView(
        padding: const EdgeInsets.fromLTRB(20, 16, 20, 28),
        children: [
          Text(t('hello'), style: TextStyle(fontSize: 16, color: context.pal.muted)),
          const SizedBox(height: 2),
          Text(
            '${data.name.isEmpty ? t('friend') : data.name} 👋',
            style: const TextStyle(fontSize: 26, fontWeight: FontWeight.w800),
          ),
          const SizedBox(height: 18),
          if (data.enabled && !app.permissions.canBlock)
            _Notice(
              icon: Icons.warning_amber_rounded,
              text: t('permMissing'),
              onTap: () => Navigator.push(context, MaterialPageRoute<void>(builder: (_) => const PermissionsScreen())),
            )
          else if (data.enabled && !data.blockAll && _nothingChosen(app))
            _Notice(icon: Icons.apps_rounded, text: t('noApps'), onTap: onOpenApps),
          SwitchPanel(
            icon: Icons.shield_rounded,
            title: t('focusMode'),
            subtitle: t('focusModeBody'),
            value: data.enabled,
            onChanged: (v) {
              if (!v && blockedByStrict(context)) return;
              set(data.copyWith(enabled: v));
            },
          ),
          const SizedBox(height: 26),
          Center(
            child: SessionTicker(
              builder: (context, left) => _HomeRing(
                progress: idle ? 1 : left / app.session!.totalMs,
                time: hms(idle ? data.minutes * 60000 : left),
                caption: t(idle ? 'timeSet' : (app.session!.paused ? 'paused' : 'timeLeft')),
                running: !idle,
                onTap: () => _start(context),
              ),
            ),
          ),
          const SizedBox(height: 26),
          if (idle) ...[
            Segments<int>(
              values: {
                25: t('minutes', {'n': 25}),
                60: t('hours', {'n': 1}),
                120: t('hours', {'n': 2}),
                0: _presets.contains(data.minutes) ? t('custom') : duration(data.minutes * 60000),
              },
              selected: _presets.contains(data.minutes) ? data.minutes : 0,
              onSelect: (m) => m == 0 ? _pickMinutes(context) : set(data.copyWith(minutes: m)),
            ),
            const SizedBox(height: 14),
            Panel(
              onTap: () => _pickGoal(context),
              child: Line(
                icon: goalIcons[data.goal],
                color: context.pal.good,
                title: t('goal_${data.goal}'),
                subtitle: t('currentGoal'),
                trailing: Icon(Icons.edit_outlined, color: context.pal.muted),
              ),
            ),
            const SizedBox(height: 12),
            SwitchPanel(
              icon: Icons.lock_rounded,
              title: t('strict'),
              subtitle: t('strictBody'),
              value: data.strict,
              onChanged: (v) {
                if (!v && blockedByStrict(context)) return;
                set(data.copyWith(strict: v));
              },
            ),
            const SizedBox(height: 12),
            SwitchPanel(
              icon: Icons.spa_rounded,
              color: context.pal.good,
              title: t('detox'),
              subtitle: t('detoxBody'),
              value: data.blockAll && app.pro,
              badge: app.pro ? null : const ProBadge(),
              onChanged: (v) => app.pro ? set(data.copyWith(blockAll: v)) : openPaywall(context),
            ),
          ],
        ],
      ),
    );
  }

  bool _nothingChosen(AppState app) => app.selections.isEmpty ? app.data.blocked.isEmpty : app.selections['blocked'] == 0;
}

class _HomeRing extends StatelessWidget {
  const _HomeRing({required this.progress, required this.time, required this.caption, required this.running, required this.onTap});

  final double progress;
  final String time;
  final String caption;
  final bool running;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) => TimerRing(
    progress: progress,
    size: 272,
    child: Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        Text(t('session'), style: const TextStyle(fontSize: 16, fontWeight: FontWeight.w500)),
        const SizedBox(height: 4),
        Text(
          time,
          style: const TextStyle(fontSize: 42, fontWeight: FontWeight.w800, fontFeatures: [FontFeature.tabularFigures()]),
        ),
        Text(caption, style: TextStyle(fontSize: 14, color: context.pal.muted)),
        const SizedBox(height: 12),
        IconButton.filled(
          onPressed: onTap,
          tooltip: t(running ? 'open' : 'start'),
          iconSize: 32,
          style: IconButton.styleFrom(minimumSize: const Size(60, 60), backgroundColor: indigo, foregroundColor: Colors.white),
          icon: Icon(running ? Icons.open_in_full_rounded : Icons.play_arrow_rounded),
        ),
      ],
    ),
  );
}

class _Notice extends StatelessWidget {
  const _Notice({required this.icon, required this.text, required this.onTap});
  final IconData icon;
  final String text;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.only(bottom: 12),
    child: Panel(
      border: amber.withValues(alpha: 0.6),
      onTap: onTap,
      child: Line(
        leading: Icon(icon, color: context.pal.dark ? amber : const Color(0xFF9A6200)),
        title: text,
        trailing: const Chevron(),
      ),
    ),
  );
}

class _MinutesSheet extends StatefulWidget {
  const _MinutesSheet(this.minutes);
  final int minutes;

  @override
  State<_MinutesSheet> createState() => _MinutesSheetState();
}

class _MinutesSheetState extends State<_MinutesSheet> {
  late int _minutes = widget.minutes - widget.minutes % 5;

  @override
  Widget build(BuildContext context) => SafeArea(
    child: Padding(
      padding: const EdgeInsets.fromLTRB(20, 0, 20, 20),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          Text(t('customTitle'), textAlign: TextAlign.center, style: const TextStyle(fontSize: 19, fontWeight: FontWeight.w700)),
          SizedBox(
            height: 200,
            child: CupertinoTimerPicker(
              mode: CupertinoTimerPickerMode.hm,
              minuteInterval: 5,
              initialTimerDuration: Duration(minutes: _minutes),
              onTimerDurationChanged: (d) => setState(() => _minutes = d.inMinutes),
            ),
          ),
          const SizedBox(height: 12),
          BigButton(
            '${t('save')}: ${duration(_minutes.clamp(minSessionMinutes, maxSessionMinutes) * 60000)}',
            onPressed: () => Navigator.pop(context, _minutes.clamp(minSessionMinutes, maxSessionMinutes)),
          ),
        ],
      ),
    ),
  );
}
