import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../data/api/boards_api.dart';
import '../../../data/providers/auth_provider.dart';
import '../../../data/providers/shared_board_providers.dart';
import '../../widgets/common/autosave_field.dart';
import 'goal_section.dart';
import 'goal_sheet.dart';
import 'member_message.dart';

/// How each member looks back on a completed goal.
class GoalPerspectives extends ConsumerStatefulWidget {
  final String goalId;
  final RunChange run;

  const GoalPerspectives({super.key, required this.goalId, required this.run});

  @override
  ConsumerState<GoalPerspectives> createState() => _GoalPerspectivesState();
}

class _GoalPerspectivesState extends ConsumerState<GoalPerspectives> {
  // Kept because the field also saves while the sheet is closing.
  late final BoardsApi _api;

  @override
  void initState() {
    super.initState();
    _api = ref.read(boardsApiProvider);
  }

  Future<bool> _save(String text) => widget.run(() async {
    await _api.upsertPerspective(widget.goalId, text);
    if (mounted) ref.invalidate(goalPerspectivesProvider(widget.goalId));
  });

  @override
  Widget build(BuildContext context) {
    final userId = ref.watch(authProvider.select((auth) => auth.user?.id));
    final list = ref
        .watch(goalPerspectivesProvider(widget.goalId))
        .valueOrNull;
    if (list == null) return const SizedBox.shrink();
    final mine = list.where((p) => p.userId == userId).firstOrNull;

    return GoalSection(
      title: 'Looking back together',
      children: [
        for (final p in list)
          if (p.userId != userId)
            MemberMessage(user: p.user, text: p.text, date: p.createdAt),
        const SizedBox(height: 8),
        AutosaveField(
          value: mine?.text ?? '',
          required: true,
          minLines: 2,
          decoration: const InputDecoration(
            labelText: 'How was it for you?',
            helperText: 'Everyone on this board can read this',
          ),
          onSave: _save,
        ),
      ],
    );
  }
}
