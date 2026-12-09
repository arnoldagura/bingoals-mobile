import 'package:flutter/material.dart';

import '../../../core/theme/theme_presets.dart';
import '../../../core/utils/bingo_lines.dart';
import '../../../data/models/models.dart';

/// The whole board at a glance: an ink dot for every completed square, darker
/// along finished lines.
class MiniBoard extends StatelessWidget {
  final BoardSummary board;
  final double size;

  const MiniBoard({super.key, required this.board, required this.size});

  @override
  Widget build(BuildContext context) => ExcludeSemantics(
    child: CustomPaint(
      size: Size.square(size),
      painter: _MiniBoardPainter(
        gridSize: board.gridSize,
        completed: board.completedPositions.toSet(),
        ink: BoardColors.of(context).ink,
        line: Theme.of(context).colorScheme.outline,
      ),
    ),
  );
}

class _MiniBoardPainter extends CustomPainter {
  final int gridSize;
  final Set<int> completed;
  final Color ink;
  final Color line;

  const _MiniBoardPainter({
    required this.gridSize,
    required this.completed,
    required this.ink,
    required this.line,
  });

  @override
  void paint(Canvas canvas, Size size) {
    final step = size.width / gridSize;
    final inLine = completedLinePositions(completed, gridSize);
    final square = Paint()
      ..color = line
      ..style = PaintingStyle.stroke;

    for (var i = 0; i < gridSize * gridSize; i++) {
      final cell = Rect.fromLTWH(
        (i % gridSize) * step,
        (i ~/ gridSize) * step,
        step,
        step,
      ).deflate(step * 0.07);
      canvas.drawRRect(
        RRect.fromRectAndRadius(cell, Radius.circular(step * 0.14)),
        square,
      );
      if (!completed.contains(i)) continue;
      canvas.drawCircle(
        cell.center,
        cell.width * 0.4,
        Paint()..color = ink.withValues(alpha: inLine.contains(i) ? 1 : 0.5),
      );
    }
  }

  @override
  bool shouldRepaint(_MiniBoardPainter old) =>
      old.gridSize != gridSize ||
      old.ink != ink ||
      old.line != line ||
      old.completed.length != completed.length ||
      !old.completed.containsAll(completed);
}
