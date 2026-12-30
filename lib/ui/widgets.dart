import 'dart:async';
import 'dart:math';

import 'package:flutter/material.dart';

import '../core/app_state.dart';
import '../core/i18n.dart';
import '../core/models.dart';
import 'palette.dart';

const goalIcons = <String, IconData>{
  'study': Icons.school_rounded,
  'reading': Icons.menu_book_rounded,
  'work': Icons.work_rounded,
  'sport': Icons.fitness_center_rounded,
  'language': Icons.translate_rounded,
  'family': Icons.diversity_1_rounded,
  'rest': Icons.self_improvement_rounded,
  'other': Icons.flag_rounded,
};

/// The page background with a safe area and an optional title row.
class AppPage extends StatelessWidget {
  const AppPage({super.key, this.title, this.action, required this.child, this.floating});

  final String? title;
  final Widget? action;
  final Widget child;
  final Widget? floating;

  @override
  Widget build(BuildContext context) {
    final pal = context.pal;
    // By route: a tab rebuilt under another page must not grow a back arrow.
    final canPop = !(ModalRoute.of(context)?.isFirst ?? true);
    return Scaffold(
      floatingActionButton: floating,
      body: DecoratedBox(
        decoration: BoxDecoration(
          gradient: LinearGradient(
            begin: Alignment.topCenter,
            end: Alignment.bottomCenter,
            stops: const [0, 0.55],
            colors: [pal.top, pal.bottom],
          ),
        ),
        child: SafeArea(
          bottom: false,
          child: Center(
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 560),
              child: Column(
                children: [
                  if (title != null)
                    SizedBox(
                      height: 60,
                      child: NavigationToolbar(
                        leading: canPop
                            ? IconButton(
                                onPressed: () => Navigator.of(context).pop(),
                                tooltip: t('back'),
                                icon: const Icon(Icons.arrow_back_rounded),
                              )
                            : null,
                        middle: Semantics(
                          header: true,
                          child: Text(title!, style: const TextStyle(fontSize: 19, fontWeight: FontWeight.w700)),
                        ),
                        trailing: action,
                      ),
                    ),
                  Expanded(child: child),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}

class Panel extends StatelessWidget {
  const Panel({super.key, required this.child, this.onTap, this.padding = const EdgeInsets.all(16), this.border});

  final Widget child;
  final VoidCallback? onTap;
  final EdgeInsets padding;
  final Color? border;

  @override
  Widget build(BuildContext context) => Material(
    color: context.pal.card,
    shape: RoundedRectangleBorder(
      borderRadius: BorderRadius.circular(20),
      side: BorderSide(color: border ?? context.pal.line),
    ),
    clipBehavior: Clip.antiAlias,
    child: InkWell(
      onTap: onTap,
      child: Padding(padding: padding, child: child),
    ),
  );
}

/// An icon on a soft square of its own colour.
class IconTile extends StatelessWidget {
  const IconTile(this.icon, {super.key, this.color, this.size = 44});

  final IconData icon;
  final Color? color;
  final double size;

  @override
  Widget build(BuildContext context) {
    final c = color ?? context.pal.accent;
    return Container(
      width: size,
      height: size,
      decoration: BoxDecoration(color: c.withValues(alpha: 0.16), borderRadius: BorderRadius.circular(size * 0.3)),
      child: Icon(icon, color: c, size: size * 0.54),
    );
  }
}

/// Icon, title, optional second line and whatever goes at the end.
class Line extends StatelessWidget {
  const Line({super.key, this.icon, this.leading, required this.title, this.subtitle, this.trailing, this.color});

  final IconData? icon;
  final Widget? leading;
  final String title;
  final String? subtitle;
  final Widget? trailing;
  final Color? color;

  @override
  Widget build(BuildContext context) => Row(
    children: [
      if (leading != null || icon != null) ...[leading ?? IconTile(icon!, color: color), const SizedBox(width: 14)],
      Expanded(
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(title, style: const TextStyle(fontSize: 16, fontWeight: FontWeight.w600, height: 1.3)),
            if (subtitle != null)
              Padding(
                padding: const EdgeInsets.only(top: 2),
                child: Text(subtitle!, style: TextStyle(fontSize: 14, color: context.pal.muted, height: 1.35)),
              ),
          ],
        ),
      ),
      if (trailing != null) ...[
        const SizedBox(width: 12),
        ConstrainedBox(
          constraints: BoxConstraints(maxWidth: MediaQuery.sizeOf(context).width * 0.42),
          child: trailing,
        ),
      ],
    ],
  );
}

class Chevron extends StatelessWidget {
  const Chevron({super.key, this.label});
  final String? label;

  @override
  Widget build(BuildContext context) => Row(
    mainAxisSize: MainAxisSize.min,
    children: [
      if (label != null)
        Flexible(
          child: Text(label!, textAlign: TextAlign.end, style: TextStyle(fontSize: 15, color: context.pal.muted)),
        ),
      Icon(Icons.chevron_right_rounded, color: context.pal.muted),
    ],
  );
}

/// A whole row that acts as one switch for touch and for screen readers.
class SwitchPanel extends StatelessWidget {
  const SwitchPanel({
    super.key,
    this.icon,
    this.color,
    required this.title,
    this.subtitle,
    required this.value,
    required this.onChanged,
    this.badge,
  });

  final IconData? icon;
  final Color? color;
  final String title;
  final String? subtitle;
  final bool value;
  final ValueChanged<bool>? onChanged;
  final Widget? badge;

  @override
  Widget build(BuildContext context) => MergeSemantics(
    child: Panel(
      padding: const EdgeInsets.fromLTRB(16, 12, 12, 12),
      onTap: onChanged == null ? null : () => onChanged!(!value),
      child: Line(
        icon: icon,
        color: color,
        title: title,
        subtitle: subtitle,
        trailing: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            if (badge != null) ...[badge!, const SizedBox(width: 6)],
            Switch(value: value, onChanged: onChanged),
          ],
        ),
      ),
    ),
  );
}

class ProBadge extends StatelessWidget {
  const ProBadge({super.key});

  @override
  Widget build(BuildContext context) => Container(
    padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
    decoration: BoxDecoration(color: amber, borderRadius: BorderRadius.circular(8)),
    child: const Text('PRO', style: TextStyle(fontSize: 11, fontWeight: FontWeight.w800, color: navy)),
  );
}

class BigButton extends StatelessWidget {
  const BigButton(this.label, {super.key, required this.onPressed, this.icon, this.light = false});

  final String label;
  final VoidCallback? onPressed;
  final IconData? icon;

  /// White, for use over a picture.
  final bool light;

  @override
  Widget build(BuildContext context) => SizedBox(
    width: double.infinity,
    child: FilledButton(
      onPressed: onPressed,
      style: FilledButton.styleFrom(
        minimumSize: const Size(0, 56),
        padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 14),
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(28)),
        backgroundColor: light ? Colors.white : indigo,
        foregroundColor: light ? navy : Colors.white,
        textStyle: const TextStyle(fontFamily: 'Inter', fontSize: 17, fontWeight: FontWeight.w700),
      ),
      child: Row(
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          Flexible(child: Text(label, textAlign: TextAlign.center)),
          if (icon != null) ...[const SizedBox(width: 8), Icon(icon, size: 21)],
        ],
      ),
    ),
  );
}

/// One choice out of a few.
class Segments<T> extends StatelessWidget {
  const Segments({super.key, required this.values, required this.selected, required this.onSelect});

  final Map<T, String> values;
  final T selected;
  final ValueChanged<T> onSelect;

  @override
  Widget build(BuildContext context) => Row(
    children: [
      for (final (i, e) in values.entries.indexed) ...[
        if (i > 0) const SizedBox(width: 8),
        Expanded(child: _segment(context, e.key, e.value)),
      ],
    ],
  );

  Widget _segment(BuildContext context, T value, String label) {
    final on = value == selected;
    return Semantics(
      button: true,
      selected: on,
      child: Material(
        color: on ? indigo : context.pal.card,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(14),
          side: BorderSide(color: on ? indigo : context.pal.line),
        ),
        clipBehavior: Clip.antiAlias,
        child: InkWell(
          onTap: () => onSelect(value),
          child: ConstrainedBox(
            constraints: const BoxConstraints(minHeight: 48),
            child: Center(
              child: Padding(
                padding: const EdgeInsets.symmetric(horizontal: 4, vertical: 8),
                child: Text(
                  label,
                  textAlign: TextAlign.center,
                  maxLines: 2,
                  style: TextStyle(fontSize: 14, fontWeight: FontWeight.w600, color: on ? Colors.white : context.pal.text),
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}

/// The logo's ring as a timer: mint for the time left, running into indigo.
class TimerRing extends StatelessWidget {
  const TimerRing({super.key, required this.progress, required this.child, this.size = 260});

  /// 1 is full.
  final double progress;
  final Widget child;
  final double size;

  @override
  Widget build(BuildContext context) => SizedBox.square(
    dimension: size,
    child: CustomPaint(
      painter: _RingPainter(progress, context.pal),
      child: Padding(
        padding: EdgeInsets.all(size * 0.13),
        child: FittedBox(
          fit: BoxFit.scaleDown,
          child: SizedBox(width: size * 0.74, child: child),
        ),
      ),
    ),
  );
}

class _RingPainter extends CustomPainter {
  const _RingPainter(this.progress, this.pal);
  final double progress;
  final Palette pal;

  @override
  void paint(Canvas canvas, Size size) {
    const width = 14.0;
    final rect = (Offset.zero & size).deflate(width / 2 + 4);
    final track = Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = width
      ..color = pal.line.withValues(alpha: 0.7);
    canvas.drawArc(rect, 0, 2 * pi, false, track);
    if (progress <= 0) return;
    final sweep = 2 * pi * progress.clamp(0.0, 1.0);
    final arc = Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = width
      ..strokeCap = StrokeCap.round
      ..shader = const SweepGradient(
        transform: GradientRotation(-pi / 2 - 0.12),
        colors: [mint, Color(0xFF3AD8D8), indigo, Color(0xFF8E7BFF), Color(0xFF8E7BFF)],
        stops: [0, 0.3, 0.6, 0.97, 1],
      ).createShader(rect);
    canvas.drawArc(rect, -pi / 2, sweep, false, arc);
  }

  @override
  bool shouldRepaint(_RingPainter old) => old.progress != progress || old.pal != pal;
}

/// Rebuilds every second while a session runs, and reads the native state once it is over.
class SessionTicker extends StatefulWidget {
  const SessionTicker({super.key, required this.builder});
  final Widget Function(BuildContext context, int remainingMs) builder;

  @override
  State<SessionTicker> createState() => _SessionTickerState();
}

class _SessionTickerState extends State<SessionTicker> {
  late final Timer _timer = Timer.periodic(const Duration(seconds: 1), (_) => _tick());

  @override
  void initState() {
    super.initState();
    _timer.isActive; // starts the late timer
  }

  void _tick() {
    final app = AppScope.read(context);
    if (app.session == null) return;
    if (app.remainingMs == 0) unawaited(app.sync());
    setState(() {});
  }

  @override
  void dispose() {
    _timer.cancel();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => widget.builder(context, AppScope.of(context).remainingMs);
}

/// Vertical bars; tapping one shows its value above the chart.
class BarChart extends StatefulWidget {
  const BarChart({super.key, required this.values, required this.labels, required this.names});

  final List<int> values;

  /// Under the bars; an empty string leaves a gap.
  final List<String> labels;

  /// Full names for the read-out and for screen readers.
  final List<String> names;

  @override
  State<BarChart> createState() => _BarChartState();
}

class _BarChartState extends State<BarChart> {
  int? _picked;

  @override
  void didUpdateWidget(BarChart old) {
    super.didUpdateWidget(old);
    if (old.values.length != widget.values.length) _picked = null;
  }

  @override
  Widget build(BuildContext context) {
    final pal = context.pal;
    final n = widget.values.length;
    final top = max(1, widget.values.fold(0, max));
    final picked = _picked ?? n - 1;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          '${widget.names[picked]}: ${duration(widget.values[picked])}',
          style: TextStyle(fontSize: 14, color: pal.muted, fontWeight: FontWeight.w500),
        ),
        const SizedBox(height: 12),
        SizedBox(
          height: 150,
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              for (var i = 0; i < n; i++)
                Expanded(
                  child: Semantics(
                    button: true,
                    label: '${widget.names[i]}: ${duration(widget.values[i])}',
                    child: GestureDetector(
                      behavior: HitTestBehavior.opaque,
                      onTap: () => setState(() => _picked = i),
                      child: Align(
                        alignment: Alignment.bottomCenter,
                        child: FractionallySizedBox(
                          widthFactor: n > 7 ? 0.7 : 0.5,
                          child: Container(
                            height: max(4, 150 * widget.values[i] / top),
                            decoration: BoxDecoration(
                              color: i == picked ? pal.good : indigo.withValues(alpha: pal.dark ? 0.85 : 0.7),
                              borderRadius: BorderRadius.circular(n > 7 ? 3 : 8),
                            ),
                          ),
                        ),
                      ),
                    ),
                  ),
                ),
            ],
          ),
        ),
        const SizedBox(height: 8),
        ExcludeSemantics(
          child: Row(
            children: [
              for (final label in widget.labels)
                Expanded(
                  child: Text(
                    label,
                    textAlign: TextAlign.center,
                    maxLines: 1,
                    softWrap: false,
                    overflow: TextOverflow.visible,
                    textScaler: TextScaler.noScaling,
                    style: TextStyle(fontSize: 12, color: pal.muted),
                  ),
                ),
            ],
          ),
        ),
      ],
    );
  }
}

void showNote(BuildContext context, String text) => ScaffoldMessenger.of(context)
  ..hideCurrentSnackBar()
  ..showSnackBar(SnackBar(content: Text(text)));

/// Runs [action]; a native failure becomes a message instead of a silent nothing.
Future<void> guarded(BuildContext context, Future<void> Function() action) async {
  try {
    await action();
  } on Exception catch (e) {
    debugPrint('action failed: $e');
    if (context.mounted) showNote(context, t('failed'));
  }
}

/// True when strict mode forbids the change; tells the user why.
bool blockedByStrict(BuildContext context) {
  if (!AppScope.read(context).locked) return false;
  showNote(context, t('lockedNote'));
  return true;
}

Future<bool> confirm(BuildContext context, {required String title, required String body, required String yes, bool danger = false}) async =>
    await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: Text(title, style: const TextStyle(fontSize: 20, fontWeight: FontWeight.w700)),
        content: Text(body, style: TextStyle(fontSize: 16, height: 1.45, color: context.pal.muted)),
        actions: [
          TextButton(onPressed: () => Navigator.pop(context, false), child: Text(t('cancel'))),
          TextButton(
            onPressed: () => Navigator.pop(context, true),
            style: TextButton.styleFrom(foregroundColor: danger ? context.pal.danger : context.pal.accent),
            child: Text(yes, style: const TextStyle(fontWeight: FontWeight.w700)),
          ),
        ],
      ),
    ) ??
    false;

/// A bottom sheet with one tappable row per value.
Future<T?> choose<T>(
  BuildContext context, {
  required String title,
  required Map<T, String> values,
  T? selected,
  Map<T, IconData> icons = const {},
}) => showModalBottomSheet<T>(
  context: context,
  isScrollControlled: true,
  useSafeArea: true,
  builder: (context) => SafeArea(
    child: SingleChildScrollView(
      padding: const EdgeInsets.fromLTRB(12, 0, 12, 16),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Padding(
            padding: const EdgeInsets.fromLTRB(12, 0, 12, 12),
            child: Text(title, style: const TextStyle(fontSize: 19, fontWeight: FontWeight.w700)),
          ),
          for (final e in values.entries)
            ListTile(
              shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
              leading: icons[e.key] == null ? null : Icon(icons[e.key], color: context.pal.accent),
              title: Text(e.value, style: const TextStyle(fontSize: 16, fontWeight: FontWeight.w500)),
              trailing: e.key == selected ? Icon(Icons.check_rounded, color: context.pal.good) : null,
              selected: e.key == selected,
              selectedColor: context.pal.text,
              selectedTileColor: indigo.withValues(alpha: 0.14),
              onTap: () => Navigator.pop(context, e.key),
            ),
        ],
      ),
    ),
  ),
);

Map<String, String> goalLabels() => {for (final g in goals) g: t('goal_$g')};
