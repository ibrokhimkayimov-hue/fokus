import 'package:flutter/material.dart';

import '../core/app_state.dart';
import '../core/i18n.dart';
import '../core/models.dart';
import '../core/stats.dart';
import '../ui/palette.dart';
import '../ui/scenes.dart';
import '../ui/widgets.dart';
import 'paywall.dart';

/// The running session, then the congratulation. Always dark: it is meant to calm.
class FocusScreen extends StatefulWidget {
  const FocusScreen({super.key});

  @override
  State<FocusScreen> createState() => _FocusScreenState();
}

class _FocusScreenState extends State<FocusScreen> {
  /// Kept here because [AppState.justCompleted] is only shown once.
  FocusRecord? _completed;

  Future<void> _stop() async {
    final app = AppScope.read(context);
    final navigator = Navigator.of(context);
    if (!await confirm(context, title: t('stopAsk'), body: t('stopAskBody'), yes: t('stop'), danger: true) || !mounted) return;
    await guarded(context, app.stopSession);
    if (app.session == null && mounted) navigator.pop();
  }

  @override
  Widget build(BuildContext context) {
    final app = AppScope.of(context);
    if (app.session == null && app.justCompleted != null) {
      _completed = app.justCompleted;
      app.justCompleted = null;
    }
    return Theme(
      data: themeOf(Palette.night),
      child: Scaffold(
        backgroundColor: Palette.night.bottom,
        body: Stack(
          fit: StackFit.expand,
          children: [
            const MountainScene(night: true),
            SafeArea(
              child: DefaultTextStyle.merge(
                style: const TextStyle(color: Colors.white),
                child: Column(
                  children: [
                    Align(
                      alignment: Alignment.centerLeft,
                      child: IconButton(
                        onPressed: () => Navigator.pop(context),
                        tooltip: t('back'),
                        color: Colors.white,
                        icon: const Icon(Icons.arrow_back_rounded),
                      ),
                    ),
                    Expanded(
                      child: Center(
                        child: SingleChildScrollView(
                          padding: const EdgeInsets.fromLTRB(24, 0, 24, 90),
                          child: app.session == null ? _done(app) : _running(app),
                        ),
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _running(AppState app) {
    final session = app.session!;
    final goal = app.data.active?.goal ?? app.data.goal;
    return Column(
      children: [
        SessionTicker(
          builder: (context, left) => TimerRing(
            progress: left / session.totalMs,
            size: 300,
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                Icon(goalIcons[goal], size: 40, color: Palette.night.accent),
                const SizedBox(height: 8),
                Text(t('goal_$goal'), style: const TextStyle(fontSize: 18, fontWeight: FontWeight.w600)),
                Text(
                  hms(left),
                  style: const TextStyle(fontSize: 46, fontWeight: FontWeight.w800, fontFeatures: [FontFeature.tabularFigures()]),
                ),
                Text(t(session.paused ? 'paused' : 'focusOn'), style: TextStyle(fontSize: 15, color: Palette.night.muted)),
              ],
            ),
          ),
        ),
        const SizedBox(height: 40),
        if (session.strict)
          Row(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              const Icon(Icons.lock_rounded, color: mint, size: 20),
              const SizedBox(width: 10),
              Flexible(child: Text(t('strictRunning'), style: const TextStyle(fontSize: 16, height: 1.4))),
            ],
          )
        else
          Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Expanded(
                child: _RoundButton(
                  icon: session.paused ? Icons.play_arrow_rounded : Icons.pause_rounded,
                  label: t(session.paused ? 'resume' : 'pause'),
                  color: indigo,
                  onPressed: () => guarded(context, app.togglePause),
                ),
              ),
              Expanded(
                child: _RoundButton(icon: Icons.stop_rounded, label: t('stop'), color: const Color(0xFF3A3D6B), onPressed: _stop),
              ),
            ],
          ),
      ],
    );
  }

  /// After the first completed session and then every fifth: often enough to be seen, not to annoy.
  bool _worthAsking(AppState app) {
    final done = app.data.history.where((r) => r.completed).length;
    return done == 1 || (done > 0 && done % 5 == 0);
  }

  Widget _done(AppState app) {
    final record = _completed;
    if (record == null) return const SizedBox.shrink();
    return Column(
      children: [
        TimerRing(progress: 1, size: 220, child: const Icon(Icons.check_rounded, size: 120, color: mint)),
        const SizedBox(height: 28),
        Text(t('wellDone'), style: const TextStyle(fontSize: 30, fontWeight: FontWeight.w800)),
        const SizedBox(height: 8),
        Text(
          t('wellDoneBody', {'time': duration(record.ms)}),
          textAlign: TextAlign.center,
          style: const TextStyle(fontSize: 18, height: 1.4),
        ),
        const SizedBox(height: 6),
        Text(
          t('streakNow', {'n': currentStreak(app.data.history, DateTime.now())}),
          style: const TextStyle(fontSize: 16, color: mint, fontWeight: FontWeight.w600),
        ),
        if (!app.pro && _worthAsking(app)) ...[
          const SizedBox(height: 24),
          Panel(
            onTap: () => openPaywall(context),
            child: Line(title: t('nudgeTitle'), subtitle: t('nudgeBody'), trailing: const ProBadge()),
          ),
        ],
        const SizedBox(height: 32),
        BigButton(t('close'), light: true, onPressed: () => Navigator.pop(context)),
      ],
    );
  }
}

class _RoundButton extends StatelessWidget {
  const _RoundButton({required this.icon, required this.label, required this.color, required this.onPressed});
  final IconData icon;
  final String label;
  final Color color;
  final VoidCallback onPressed;

  @override
  Widget build(BuildContext context) => MergeSemantics(
    child: Column(
      children: [
        IconButton.filled(
          onPressed: onPressed,
          iconSize: 34,
          style: IconButton.styleFrom(minimumSize: const Size(72, 72), backgroundColor: color, foregroundColor: Colors.white),
          icon: Icon(icon),
        ),
        const SizedBox(height: 8),
        Text(label, textAlign: TextAlign.center, style: const TextStyle(fontSize: 14, fontWeight: FontWeight.w500)),
      ],
    ),
  );
}
