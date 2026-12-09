import 'package:flutter/material.dart';

import '../../../core/utils/bingo_lines.dart';
import '../../../data/models/models.dart';
import 'goal_cell.dart';

class GoalGrid extends StatelessWidget {
  final Board board;
  final void Function(int position)? onCellTap;
  final void Function(int position)? onCellLongPress;

  const GoalGrid({
    super.key,
    required this.board,
    this.onCellTap,
    this.onCellLongPress,
  });

  static const _gap = 5.0;

  @override
  Widget build(BuildContext context) {
    final size = board.gridSize;
    final inLine = completedLinePositions({
      for (final g in board.goals)
        if (g.isCompleted && !g.isEmpty) g.position,
    }, size);

    return AspectRatio(
      aspectRatio: 1,
      child: Column(
        spacing: _gap,
        children: [
          for (var row = 0; row < size; row++)
            Expanded(
              child: Row(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                spacing: _gap,
                children: [
                  for (var col = 0; col < size; col++)
                    Expanded(child: _cell(row * size + col, inLine)),
                ],
              ),
            ),
        ],
      ),
    );
  }

  Widget _cell(int position, Set<int> inLine) {
    final goal = board.goals[position];
    return GoalCell(
      goal: goal,
      isInLine: inLine.contains(position),
      approvalsNeeded: goal.isEmpty ? 0 : board.approvalsNeeded(goal),
      onTap: onCellTap == null ? null : () => onCellTap!(position),
      onLongPress: onCellLongPress == null
          ? null
          : () => onCellLongPress!(position),
    );
  }
}
