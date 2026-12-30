import 'dart:math';

import 'package:flutter/material.dart';

import 'palette.dart';

/// Layered mountains under a dusk sky (welcome) or a night one (focus session).
class MountainScene extends StatelessWidget {
  const MountainScene({super.key, this.night = false});
  final bool night;

  @override
  Widget build(BuildContext context) => RepaintBoundary(
    child: CustomPaint(size: Size.infinite, painter: _MountainPainter(night)),
  );
}

class _MountainPainter extends CustomPainter {
  const _MountainPainter(this.night);
  final bool night;

  @override
  void paint(Canvas canvas, Size size) {
    final rect = Offset.zero & size;
    final sky = night
        ? const [Color(0xFF0A0D24), Color(0xFF14143C), Color(0xFF2A2468)]
        : const [Color(0xFF14123F), Color(0xFF3D2F86), Color(0xFF8A5AA8), Color(0xFFF4A46E)];
    canvas.drawRect(
      rect,
      Paint()
        ..shader = LinearGradient(
          begin: Alignment.topCenter,
          end: Alignment(0, night ? 1 : 0.42),
          colors: sky,
        ).createShader(rect),
    );
    final random = Random(7);
    for (var i = 0; i < 46; i++) {
      final at = Offset(random.nextDouble() * size.width, random.nextDouble() * size.height * 0.45);
      canvas.drawCircle(at, 0.5 + random.nextDouble(), Paint()..color = Colors.white.withValues(alpha: 0.15 + random.nextDouble() * 0.45));
    }
    if (!night) _sun(canvas, Offset(size.width * 0.78, size.height * 0.6), size.width);

    final layers = night
        ? const [Color(0xFF221E58), Color(0xFF171640), Color(0xFF0D0F2B)]
        : const [Color(0xFF7A5399), Color(0xFF45357F), Color(0xFF241F5A)];
    final heights = night ? const [0.80, 0.86, 0.92] : const [0.62, 0.68, 0.75];
    for (var i = 0; i < layers.length; i++) {
      canvas.drawPath(_ridge(size, heights[i], size.height * 0.055, 11 + i * 5), Paint()..color = layers[i]);
    }
    if (night) {
      _forest(canvas, size);
    } else {
      _summit(canvas, size);
    }
  }

  void _sun(Canvas canvas, Offset at, double width) {
    canvas.drawCircle(
      at,
      width * 0.5,
      Paint()
        ..shader = const RadialGradient(
          colors: [Color(0xCCFFD9A0), Color(0x44FFB37A), Color(0x00FFB37A)],
        ).createShader(Rect.fromCircle(center: at, radius: width * 0.5)),
    );
    canvas.drawCircle(at, width * 0.055, Paint()..color = const Color(0xFFFFF0CF));
  }

  /// A jagged skyline; [seed] keeps each one the same on every frame.
  Path _ridge(Size size, double base, double rough, int seed) {
    final random = Random(seed);
    const steps = 9;
    final path = Path()..moveTo(0, size.height);
    for (var i = 0; i <= steps; i++) {
      final up = i.isEven ? random.nextDouble() : -random.nextDouble() * 0.6;
      path.lineTo(size.width * i / steps, size.height * base - up * rough);
    }
    return path
      ..lineTo(size.width, size.height)
      ..close();
  }

  /// The near peak with a flag on top: the goal, reached.
  void _summit(Canvas canvas, Size size) {
    final w = size.width, h = size.height;
    final dark = Paint()..color = const Color(0xFF0C0E2B);
    final peak = Offset(w * 0.46, h * 0.66);
    canvas.drawPath(
      Path()
        ..moveTo(0, h)
        ..lineTo(0, h * 0.86)
        ..lineTo(w * 0.14, h * 0.80)
        ..lineTo(w * 0.24, h * 0.765)
        ..lineTo(w * 0.32, h * 0.71)
        ..lineTo(w * 0.40, h * 0.69)
        ..lineTo(peak.dx, peak.dy)
        ..lineTo(w * 0.53, h * 0.685)
        ..lineTo(w * 0.60, h * 0.73)
        ..lineTo(w * 0.72, h * 0.77)
        ..lineTo(w * 0.86, h * 0.80)
        ..lineTo(w, h * 0.87)
        ..lineTo(w, h)
        ..close(),
      dark,
    );
    final top = peak - Offset(0, h * 0.085);
    canvas.drawLine(
      peak + const Offset(0, 3),
      top,
      Paint()
        ..color = const Color(0xFF0C0E2B)
        ..strokeWidth = 3
        ..strokeCap = StrokeCap.round,
    );
    canvas.drawPath(
      Path()
        ..moveTo(top.dx, top.dy)
        ..lineTo(top.dx + w * 0.11, top.dy + h * 0.017)
        ..lineTo(top.dx, top.dy + h * 0.036)
        ..close(),
      Paint()..color = mint,
    );
  }

  void _forest(Canvas canvas, Size size) {
    final random = Random(3);
    final paint = Paint()..color = const Color(0xFF070919);
    for (var x = -10.0; x < size.width + 10; x += 15 + random.nextDouble() * 12) {
      // Taller towards the edges, so the controls in the middle stay clear.
      final edge = (x / size.width - 0.5).abs() * 2;
      final tall = size.height * (0.03 + 0.10 * edge * edge) * (0.75 + random.nextDouble() * 0.5) + 14;
      final foot = size.height;
      for (var k = 0; k < 3; k++) {
        final y = foot - tall + tall * 0.24 * k;
        final half = tall * (0.10 + 0.07 * k);
        canvas.drawPath(
          Path()
            ..moveTo(x, y)
            ..lineTo(x - half, y + tall * 0.42)
            ..lineTo(x + half, y + tall * 0.42)
            ..close(),
          paint,
        );
      }
    }
  }

  @override
  bool shouldRepaint(_MountainPainter old) => old.night != night;
}

/// The onboarding picture: one large symbol in the logo's ring with two smaller ones beside it.
class OnboardingArt extends StatelessWidget {
  const OnboardingArt({super.key, required this.main, required this.left, required this.right});

  final IconData main;
  final IconData left;
  final IconData right;

  @override
  Widget build(BuildContext context) => FittedBox(
    child: SizedBox.square(
      dimension: 300,
      child: Stack(
        alignment: Alignment.center,
        children: [
          Container(
            decoration: BoxDecoration(
              shape: BoxShape.circle,
              gradient: RadialGradient(colors: [indigo.withValues(alpha: 0.55), indigo.withValues(alpha: 0)]),
            ),
          ),
          Container(
            width: 176,
            height: 176,
            decoration: const BoxDecoration(
              shape: BoxShape.circle,
              gradient: LinearGradient(
                begin: Alignment.topLeft,
                end: Alignment.bottomRight,
                colors: [Color(0xFF7F74FF), Color(0xFF3D35C9)],
              ),
            ),
            child: Icon(main, size: 88, color: Colors.white),
          ),
          Positioned(left: 8, top: 34, child: _bubble(left, const Color(0xFF7B4DFF))),
          Positioned(right: 8, top: 62, child: _bubble(right, const Color(0xFF0E8F67))),
        ],
      ),
    ),
  );

  Widget _bubble(IconData icon, Color color) => Container(
    width: 68,
    height: 68,
    decoration: BoxDecoration(shape: BoxShape.circle, color: color),
    child: Icon(icon, color: Colors.white, size: 32),
  );
}
