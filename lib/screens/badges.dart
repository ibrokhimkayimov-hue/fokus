import 'package:flutter/material.dart';

import '../core/app_state.dart';
import '../core/i18n.dart';
import '../core/stats.dart';
import '../ui/palette.dart';
import '../ui/widgets.dart';

class BadgesScreen extends StatelessWidget {
  const BadgesScreen({super.key});

  @override
  Widget build(BuildContext context) {
    final history = AppScope.of(context).data.history;
    final streak = currentStreak(history, DateTime.now());
    final best = bestStreak(history);
    final sessions = history.where((r) => r.completed).length;
    final next = streakBadges.where((d) => d > best).firstOrNull;
    return AppPage(
      title: t('badges'),
      child: ListView(
        padding: EdgeInsets.fromLTRB(20, 16, 20, 28 + MediaQuery.paddingOf(context).bottom),
        children: [
          Center(child: Hexagon(earned: streak > 0, size: 150, icon: Icons.local_fire_department_rounded)),
          const SizedBox(height: 18),
          Text(
            t('nDays', {'n': streak}),
            textAlign: TextAlign.center,
            style: const TextStyle(fontSize: 34, fontWeight: FontWeight.w800),
          ),
          Text(t('inARow'), textAlign: TextAlign.center, style: const TextStyle(fontSize: 17)),
          const SizedBox(height: 10),
          Text(
            next == null ? t('allBadges') : t('nextBadge', {'n': next - streak}),
            textAlign: TextAlign.center,
            style: TextStyle(fontSize: 15, color: context.pal.good, fontWeight: FontWeight.w600),
          ),
          const SizedBox(height: 28),
          Wrap(
            alignment: WrapAlignment.center,
            spacing: 12,
            runSpacing: 22,
            children: [
              for (final d in streakBadges) _Badge(label: t('nDays', {'n': d}), earned: best >= d, icon: Icons.local_fire_department_rounded),
              _Badge(
                label: t('master'),
                detail: t('masterBody', {'n': sessions.clamp(0, masterSessions)}),
                earned: sessions >= masterSessions,
                icon: Icons.military_tech_rounded,
              ),
            ],
          ),
          const SizedBox(height: 28),
          Text(t('badgeHow'), textAlign: TextAlign.center, style: TextStyle(fontSize: 15, height: 1.45, color: context.pal.muted)),
        ],
      ),
    );
  }
}

class _Badge extends StatelessWidget {
  const _Badge({required this.label, this.detail, required this.earned, required this.icon});
  final String label;
  final String? detail;
  final bool earned;
  final IconData icon;

  @override
  Widget build(BuildContext context) => Semantics(
    label: '$label ${detail ?? ''}, ${t(earned ? 'earned' : 'notEarned')}',
    excludeSemantics: true,
    child: SizedBox(
      width: 100,
      child: Column(
        children: [
          Hexagon(earned: earned, size: 72, icon: earned ? icon : Icons.lock_rounded),
          const SizedBox(height: 10),
          Text(label, textAlign: TextAlign.center, style: const TextStyle(fontSize: 15, fontWeight: FontWeight.w600)),
          if (detail != null) Text(detail!, textAlign: TextAlign.center, style: TextStyle(fontSize: 13, color: context.pal.muted)),
        ],
      ),
    ),
  );
}

class Hexagon extends StatelessWidget {
  const Hexagon({super.key, required this.earned, required this.size, required this.icon});
  final bool earned;
  final double size;
  final IconData icon;

  @override
  Widget build(BuildContext context) => CustomPaint(
    painter: _HexagonPainter(earned, context.pal),
    child: SizedBox(
      width: size,
      height: size * 1.1,
      child: Icon(icon, size: size * (earned ? 0.5 : 0.36), color: earned ? const Color(0xFFFFF1C9) : context.pal.muted),
    ),
  );
}

class _HexagonPainter extends CustomPainter {
  const _HexagonPainter(this.earned, this.pal);
  final bool earned;
  final Palette pal;

  Path _shape(Rect r) => Path()
    ..moveTo(r.center.dx, r.top)
    ..lineTo(r.right, r.top + r.height * 0.25)
    ..lineTo(r.right, r.bottom - r.height * 0.25)
    ..lineTo(r.center.dx, r.bottom)
    ..lineTo(r.left, r.bottom - r.height * 0.25)
    ..lineTo(r.left, r.top + r.height * 0.25)
    ..close();

  @override
  void paint(Canvas canvas, Size size) {
    final edge = size.width * 0.07;
    final rect = (Offset.zero & size).deflate(edge);
    final rim = Paint()
      ..style = PaintingStyle.stroke
      ..strokeJoin = StrokeJoin.round
      ..strokeWidth = edge
      ..color = earned ? const Color(0xFFFFC65A) : pal.line;
    final fill = Paint()..color = pal.card;
    if (earned) {
      fill.shader = const LinearGradient(
        begin: Alignment.topCenter,
        end: Alignment.bottomCenter,
        colors: [Color(0xFFFF9A2E), Color(0xFFD94F0B)],
      ).createShader(rect);
    }
    canvas
      ..drawPath(_shape(rect), fill)
      ..drawPath(_shape(rect), rim);
  }

  @override
  bool shouldRepaint(_HexagonPainter old) => old.earned != earned || old.pal != pal;
}
