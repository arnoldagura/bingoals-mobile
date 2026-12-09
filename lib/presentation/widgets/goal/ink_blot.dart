import 'dart:math';

import 'package:flutter/material.dart';

/// The mark a bingo dauber leaves: a slightly uneven, see-through circle.
/// The same [seed] always gives the same shape.
class InkBlot extends StatelessWidget {
  final Color color;
  final int seed;

  const InkBlot({super.key, required this.color, this.seed = 0});

  @override
  Widget build(BuildContext context) =>
      CustomPaint(painter: _InkBlotPainter(color, seed), size: Size.infinite);
}

class _InkBlotPainter extends CustomPainter {
  final Color color;
  final int seed;

  const _InkBlotPainter(this.color, this.seed);

  @override
  void paint(Canvas canvas, Size size) {
    final random = Random(seed * 7919 + 13);
    final radius = size.shortestSide * 0.43;
    final center =
        size.center(Offset.zero) +
        Offset(
          (random.nextDouble() - 0.5) * radius * 0.08,
          (random.nextDouble() - 0.5) * radius * 0.08,
        );
    final phases = List.generate(3, (_) => random.nextDouble() * 2 * pi);

    final path = Path();
    const steps = 72;
    for (var i = 0; i <= steps; i++) {
      final angle = 2 * pi * i / steps;
      final wobble =
          0.022 * sin(2 * angle + phases[0]) +
          0.014 * sin(3 * angle + phases[1]) +
          0.006 * sin(5 * angle + phases[2]);
      final point = center + Offset.fromDirection(angle, radius * (1 + wobble));
      i == 0
          ? path.moveTo(point.dx, point.dy)
          : path.lineTo(point.dx, point.dy);
    }
    path.close();

    canvas.drawPath(path, Paint()..color = color.withValues(alpha: 0.34));
    // Ink pools at the edge.
    canvas.drawPath(
      path,
      Paint()
        ..color = color.withValues(alpha: 0.4)
        ..style = PaintingStyle.stroke
        ..strokeWidth = radius * 0.07,
    );
  }

  @override
  bool shouldRepaint(_InkBlotPainter old) =>
      old.color != color || old.seed != seed;
}
