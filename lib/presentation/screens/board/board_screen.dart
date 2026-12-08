import 'package:confetti/confetti.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../core/theme/colors.dart';
import '../../../data/models/models.dart';
import '../../../data/providers/boards_provider.dart';
import '../../widgets/common/feedback.dart';
import '../../widgets/common/gradient_mesh_background.dart';
import '../../widgets/common/styled_bottom_sheet.dart';
import '../../widgets/goal/board_completion_sheet.dart';
import 'add_goal_sheet.dart';
import 'board_grid_view.dart';
import 'board_header.dart';
import 'board_live_updates.dart';
import 'goal_sheet.dart';
import 'vision_view.dart';

class BoardScreen extends ConsumerStatefulWidget {
  final String boardId;

  const BoardScreen({super.key, required this.boardId});

  @override
  ConsumerState<BoardScreen> createState() => _BoardScreenState();
}

class _BoardScreenState extends ConsumerState<BoardScreen> {
  final _confetti = ConfettiController(duration: const Duration(seconds: 2));
  BoardView _view = BoardView.grid;

  static const _maxWidth = 680.0;

  @override
  void dispose() {
    _confetti.dispose();
    super.dispose();
  }

  Board? get _board => ref.read(boardDetailProvider(widget.boardId)).valueOrNull;

  void _openGoal(int position) {
    final board = _board;
    if (board == null) return;
    if (board.goals[position].isEmpty) {
      showStyledBottomSheet<void>(
        context: context,
        builder: (_) =>
            AddGoalSheet(boardId: widget.boardId, position: position),
      );
      return;
    }
    showGoalSheet(
      context,
      boardId: widget.boardId,
      position: position,
      onSetCompleted: (completed) => _setCompleted(position, completed),
      onError: (error) {
        if (mounted) showError(context, error);
      },
    );
  }

  void _toggle(int position) {
    final board = _board;
    if (board == null) return;
    final goal = board.goals[position];
    final needed = board.approvalsNeeded(goal);
    if (!goal.isCompleted && needed > 0) {
      showMessage(context, approvalsNeededText(needed));
      return;
    }
    _setCompleted(position, !goal.isCompleted);
  }

  Future<void> _setCompleted(int position, bool completed) async {
    completed ? HapticFeedback.heavyImpact() : HapticFeedback.lightImpact();
    final title = _board?.goals[position].title ?? 'Goal';
    final undo = SnackBarAction(
      label: 'Undo',
      onPressed: () => _setCompleted(position, !completed),
    );
    showMessage(
      context,
      completed ? 'Completed "$title"' : 'Reopened "$title"',
      action: undo,
    );
    try {
      final result = await ref
          .read(boardActionsProvider)
          .setGoalCompleted(widget.boardId, position, completed);
      if (mounted && completed) _celebrate(result, undo);
    } catch (e) {
      if (mounted) showError(context, e);
    }
  }

  void _celebrate(Map<String, dynamic> result, SnackBarAction undo) {
    final lines = (result['milestones'] as List?)?.cast<String>() ?? const [];
    if (lines.isEmpty) return;
    if (!MediaQuery.disableAnimationsOf(context)) _confetti.play();

    final board = _board;
    if (lines.contains('blackout') && board != null) {
      showModalBottomSheet<void>(
        context: context,
        isScrollControlled: true,
        backgroundColor: Colors.transparent,
        builder: (_) => BoardCompletionSheet(
          boardTitle: board.title,
          goalCount: board.goalCount,
        ),
      );
      return;
    }
    final gems = result['gemsAwarded'] as int? ?? 0;
    final names = lines.map((l) => _lineNames[l] ?? l).join(' and ');
    showMessage(
      context,
      'Bingo! $names${gems > 0 ? ', +$gems gems' : ''}',
      action: undo,
    );
  }

  static const _lineNames = {
    'row': 'Full row',
    'column': 'Full column',
    'diagonal': 'Full diagonal',
    'anti-diagonal': 'Full diagonal',
    'corners': 'Four corners',
  };

  @override
  Widget build(BuildContext context) {
    final board = ref.watch(boardDetailProvider(widget.boardId));
    return board.when(
      skipLoadingOnReload: true,
      loading: () => const GradientMeshScaffold(
        body: Center(child: CircularProgressIndicator()),
      ),
      error: (_, _) => _LoadError(
        onRetry: () => ref.invalidate(boardDetailProvider(widget.boardId)),
      ),
      data: _content,
    );
  }

  Widget _content(Board board) {
    final body = SafeArea(
      child: Column(
        children: [
          BoardHeader(
            board: board,
            view: _view,
            onViewChanged: (view) => setState(() => _view = view),
          ),
          Expanded(
            child: _view == BoardView.grid
                ? BoardGridView(
                    board: board,
                    onOpen: _openGoal,
                    onToggle: _toggle,
                  )
                : VisionView(board: board, onOpen: _openGoal),
          ),
        ],
      ),
    );
    final centered = Align(
      alignment: Alignment.topCenter,
      child: ConstrainedBox(
        constraints: const BoxConstraints(maxWidth: _maxWidth),
        child: body,
      ),
    );
    return GradientMeshScaffold(
      body: Stack(
        children: [
          if (board.isShared)
            BoardLiveUpdates(boardId: board.id, child: centered)
          else
            centered,
          Align(
            alignment: Alignment.topCenter,
            child: ConfettiWidget(
              confettiController: _confetti,
              blastDirectionality: BlastDirectionality.explosive,
              numberOfParticles: 20,
              colors: AppColors.confettiColors,
            ),
          ),
        ],
      ),
    );
  }
}

class _LoadError extends StatelessWidget {
  final VoidCallback onRetry;

  const _LoadError({required this.onRetry});

  @override
  Widget build(BuildContext context) => GradientMeshScaffold(
    body: Center(
      child: Padding(
        padding: const EdgeInsets.all(32),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          spacing: 16,
          children: [
            const Icon(Icons.cloud_off_outlined, size: 48),
            const Text(
              "This board didn't load. Check your connection, or it may have "
              'been deleted.',
              textAlign: TextAlign.center,
            ),
            ElevatedButton(onPressed: onRetry, child: const Text('Try again')),
            TextButton(
              onPressed: () => context.go('/'),
              child: const Text('Back to my boards'),
            ),
          ],
        ),
      ),
    ),
  );
}
