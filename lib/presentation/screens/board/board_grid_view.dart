import 'dart:math';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/constants/daily_quotes.dart';
import '../../../core/theme/typography.dart';
import '../../../data/models/models.dart';
import '../../../data/providers/boards_provider.dart';
import '../../../data/providers/shared_board_providers.dart';
import '../../widgets/common/feedback.dart';
import '../../widgets/goal/goal_grid.dart';
import 'activity_text.dart';

class BoardGridView extends ConsumerWidget {
  final Board board;
  final void Function(int position) onOpen;
  final void Function(int position) onToggle;

  const BoardGridView({
    super.key,
    required this.board,
    required this.onOpen,
    required this.onToggle,
  });

  /// On short, wide screens the grid shrinks to show every row, down to this.
  static const _smallestGrid = 320.0;
  static const _spaceBelow = 56.0;

  Future<void> _refresh(BuildContext context, WidgetRef ref) async {
    ref.invalidate(boardActivityProvider(board.id));
    final ok = await ref.read(boardDetailProvider(board.id).notifier).refresh();
    if (!ok && context.mounted) {
      showMessage(context, "Couldn't refresh. Showing the last saved version.");
    }
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    return RefreshIndicator(
      onRefresh: () => _refresh(context, ref),
      child: LayoutBuilder(
        builder: (context, box) => SingleChildScrollView(
          physics: const AlwaysScrollableScrollPhysics(),
          padding: const EdgeInsets.fromLTRB(12, 8, 12, 24),
          child: Column(
            children: [
              ConstrainedBox(
                constraints: BoxConstraints(
                  maxWidth: max(box.maxHeight - _spaceBelow, _smallestGrid),
                ),
                child: GoalGrid(
                  board: board,
                  onCellTap: onOpen,
                  onCellLongPress: onToggle,
                ),
              ),
              const SizedBox(height: 16),
              _Footer(board: board),
            ],
          ),
        ),
      ),
    );
  }
}

class _Footer extends ConsumerWidget {
  final Board board;

  const _Footer({required this.board});

  String get _hint {
    if (board.goalCount == 0) return 'Tap a square to add your first goal.';
    if (board.completedCount == 0) {
      return 'Tap a goal to open it. Press and hold to mark it complete.';
    }
    final open = board.goals.length - board.goalCount;
    final started = board.goals
        .where((g) => !g.isEmpty && !g.isCompleted && g.progress > 0)
        .length;
    return [
      if (started > 0) '$started in progress',
      if (open > 0) open == 1 ? '1 empty square' : '$open empty squares',
    ].join(', ');
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final muted = Theme.of(context).colorScheme.onSurfaceVariant;
    final latest = board.isShared
        ? ref
              .watch(boardActivityProvider(board.id))
              .valueOrNull
              ?.activities
              .firstOrNull
        : null;

    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 12),
      child: Column(
        spacing: 12,
        children: [
          if (_hint.isNotEmpty)
            Text(
              _hint,
              style: AppTypography.bodyMedium.copyWith(color: muted),
              textAlign: TextAlign.center,
            ),
          if (latest != null)
            Text(
              describeActivity(latest, withTime: true),
              style: AppTypography.bodySmall.copyWith(color: muted),
              textAlign: TextAlign.center,
            ),
          if (board.goalCount > 0)
            Text(
              quoteFor(DateTime.now()),
              style: AppTypography.headlineSmall.copyWith(
                fontSize: 15,
                fontStyle: FontStyle.italic,
                color: muted,
                height: 1.4,
              ),
              textAlign: TextAlign.center,
            ),
        ],
      ),
    );
  }
}
