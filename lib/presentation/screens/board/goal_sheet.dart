import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/theme/typography.dart';
import '../../../core/utils/time_ago.dart';
import '../../../data/models/models.dart';
import '../../../data/providers/boards_provider.dart';
import '../../widgets/common/autosave_field.dart';
import '../../widgets/common/feedback.dart';
import 'goal_approvals.dart';
import 'goal_comments.dart';
import 'goal_journal.dart';
import 'goal_look.dart';
import 'goal_milestones.dart';
import 'goal_perspectives.dart';
import 'goal_photos.dart';

String approvalsNeededText(int count) => count == 1
    ? 'Needs 1 more approval before it can be completed'
    : 'Needs $count more approvals before it can be completed';

/// Runs a change and reports a failure, even if the sheet has closed since.
typedef RunChange = Future<bool> Function(Future<void> Function() change);

/// [onSetCompleted] is called after the sheet has closed, so the mark lands on
/// the board in view. [onError] gets failures that arrive after closing.
Future<void> showGoalSheet(
  BuildContext context, {
  required String boardId,
  required int position,
  required ValueChanged<bool> onSetCompleted,
  required ValueChanged<Object> onError,
}) async {
  final completed = await showModalBottomSheet<bool>(
    context: context,
    isScrollControlled: true,
    useSafeArea: true,
    clipBehavior: Clip.antiAlias,
    builder: (_) => FractionallySizedBox(
      heightFactor: 0.92,
      child: GoalSheet(boardId: boardId, position: position, onError: onError),
    ),
  );
  if (completed != null) onSetCompleted(completed);
}

/// Everything about one goal. Closes with true or false when the user
/// completes or reopens it.
class GoalSheet extends ConsumerStatefulWidget {
  final String boardId;
  final int position;
  final ValueChanged<Object> onError;

  const GoalSheet({
    super.key,
    required this.boardId,
    required this.position,
    required this.onError,
  });

  @override
  ConsumerState<GoalSheet> createState() => _GoalSheetState();
}

class _GoalSheetState extends ConsumerState<GoalSheet> {
  final _messenger = GlobalKey<ScaffoldMessengerState>();

  // Fields save while the sheet is closing, when ref can no longer be used.
  late final BoardActions _actions = ref.read(boardActionsProvider);

  Future<bool> _run(Future<void> Function() change) async {
    try {
      await change();
      return true;
    } catch (e) {
      final messenger = _messenger.currentState;
      if (messenger == null) {
        widget.onError(e);
      } else {
        messenger
          ..hideCurrentSnackBar()
          ..showSnackBar(SnackBar(content: Text(errorMessage(e))));
      }
      return false;
    }
  }

  Future<void> _clear(Goal goal) async {
    final sure = await confirm(
      context,
      title: 'Delete "${goal.title}"?',
      message:
          'Its milestones, notes, photos and comments go too, and the square '
          'becomes empty.',
      action: 'Delete goal',
    );
    if (!sure || !mounted) return;
    Navigator.pop(context);
    await _run(() => _actions.clearGoal(widget.boardId, widget.position));
  }

  /// Ticking the last milestone finishes the goal, so confirm it on the board
  /// to collect its gems.
  void _onMilestonesFinished() {
    if (mounted) Navigator.pop(context, true);
  }

  @override
  void initState() {
    super.initState();
    _actions;
  }

  @override
  Widget build(BuildContext context) {
    final board = ref.watch(boardDetailProvider(widget.boardId)).valueOrNull;
    final goal = board?.goals[widget.position];
    if (board == null || goal == null || goal.isEmpty) {
      return const SizedBox.shrink();
    }

    return ScaffoldMessenger(
      key: _messenger,
      child: Scaffold(
        backgroundColor: Theme.of(context).colorScheme.surface,
        bottomNavigationBar: _CompleteBar(
          goal: goal,
          approvalsNeeded: board.approvalsNeeded(goal),
          onSetCompleted: (completed) => Navigator.pop(context, completed),
        ),
        body: ListView(
          padding: const EdgeInsets.fromLTRB(20, 8, 20, 32),
          keyboardDismissBehavior: ScrollViewKeyboardDismissBehavior.onDrag,
          children: [
            _titleRow(goal),
            ..._sections(board, goal),
            const SizedBox(height: 24),
            TextButton.icon(
              style: TextButton.styleFrom(
                foregroundColor: Theme.of(context).colorScheme.error,
              ),
              onPressed: () => _clear(goal),
              icon: const Icon(Icons.delete_outline, size: 20),
              label: const Text('Delete goal'),
            ),
          ],
        ),
      ),
    );
  }

  Widget _titleRow(Goal goal) => Row(
    crossAxisAlignment: CrossAxisAlignment.start,
    children: [
      Expanded(
        child: AutosaveField(
          value: goal.title!,
          required: true,
          maxLength: 100,
          onSave: (title) => _run(
            () =>
                _actions.updateGoalTitle(widget.boardId, widget.position, title),
          ),
          style: AppTypography.headlineLarge.copyWith(
            color: Theme.of(context).colorScheme.onSurface,
            height: 1.25,
          ),
          decoration: const InputDecoration(
            hintText: 'Goal',
            filled: false,
            border: InputBorder.none,
            enabledBorder: InputBorder.none,
            focusedBorder: UnderlineInputBorder(),
            contentPadding: EdgeInsets.symmetric(vertical: 12),
          ),
        ),
      ),
      IconButton(
        onPressed: () => Navigator.pop(context),
        icon: const Icon(Icons.close),
        tooltip: 'Close',
      ),
    ],
  );

  List<Widget> _sections(Board board, Goal goal) {
    final id = widget.boardId;
    return [
      if (board.requireVotes && board.members.length > 1)
        GoalApprovals(board: board, goal: goal, run: _run),
      GoalMilestones(
        boardId: id,
        goal: goal,
        canComplete: board.approvalsNeeded(goal) == 0,
        run: _run,
        onFinished: _onMilestonesFinished,
      ),
      GoalPhotos(boardId: id, goal: goal, run: _run),
      GoalJournal(boardId: id, goal: goal, actions: _actions, run: _run),
      if (board.isShared) GoalComments(goalId: goal.id, run: _run),
      if (board.isShared && goal.isCompleted)
        GoalPerspectives(goalId: goal.id, run: _run),
      GoalLook(boardId: id, goal: goal, run: _run),
    ];
  }
}

/// The one thing people come here to do, always within reach of a thumb.
class _CompleteBar extends StatelessWidget {
  final Goal goal;
  final int approvalsNeeded;
  final ValueChanged<bool> onSetCompleted;

  const _CompleteBar({
    required this.goal,
    required this.approvalsNeeded,
    required this.onSetCompleted,
  });

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    return DecoratedBox(
      decoration: BoxDecoration(
        color: scheme.surface,
        border: Border(top: BorderSide(color: scheme.outline)),
      ),
      child: SafeArea(
        top: false,
        child: Padding(
          padding: const EdgeInsets.fromLTRB(20, 12, 20, 12),
          child: _action(),
        ),
      ),
    );
  }

  Widget _action() {
    if (goal.isCompleted) {
      final date = goal.completedAt;
      return Row(
        children: [
          const Icon(Icons.check_circle_outline),
          const SizedBox(width: 8),
          Expanded(
            child: Text(
              date == null ? 'Completed' : 'Completed ${shortDate(date)}',
            ),
          ),
          OutlinedButton(
            onPressed: () => onSetCompleted(false),
            child: const Text('Reopen'),
          ),
        ],
      );
    }
    if (approvalsNeeded > 0) {
      return Text(
        approvalsNeededText(approvalsNeeded),
        textAlign: TextAlign.center,
      );
    }
    return SizedBox(
      width: double.infinity,
      height: 52,
      child: ElevatedButton.icon(
        onPressed: () => onSetCompleted(true),
        icon: const Icon(Icons.check),
        label: const Text('Mark complete'),
      ),
    );
  }
}
