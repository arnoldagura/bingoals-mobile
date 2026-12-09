import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../data/models/models.dart';
import '../../../data/providers/boards_provider.dart';
import '../../../data/providers/shared_board_providers.dart';
import 'goal_section.dart';
import 'goal_sheet.dart';

class GoalApprovals extends ConsumerWidget {
  final Board board;
  final Goal goal;
  final RunChange run;

  const GoalApprovals({
    super.key,
    required this.board,
    required this.goal,
    required this.run,
  });

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final votes = ref.watch(goalVotesProvider(goal.id)).valueOrNull ?? const [];
    final names = votes.map((v) => v.user?.displayLabel ?? 'Someone').join(', ');

    return GoalSection(
      title: 'Approvals',
      trailing: Text('${goal.voteCount} of ${board.approvalsRequired}'),
      children: [
        if (names.isNotEmpty)
          Padding(
            padding: const EdgeInsets.only(bottom: 8),
            child: Text('Approved by $names'),
          ),
        if (!goal.isCompleted)
          OutlinedButton.icon(
            onPressed: () => run(
              () => ref.read(boardActionsProvider).toggleVote(board.id, goal),
            ),
            icon: Icon(
              goal.userVoted ? Icons.undo : Icons.thumb_up_outlined,
              size: 18,
            ),
            label: Text(goal.userVoted ? 'Withdraw my approval' : 'Approve'),
          ),
      ],
    );
  }
}
