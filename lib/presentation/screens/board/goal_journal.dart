import 'package:flutter/material.dart';

import '../../../data/models/models.dart';
import '../../../data/providers/boards_provider.dart';
import '../../widgets/common/autosave_field.dart';
import 'goal_section.dart';
import 'goal_sheet.dart';

class GoalJournal extends StatelessWidget {
  final String boardId;
  final Goal goal;
  final BoardActions actions;
  final RunChange run;

  const GoalJournal({
    super.key,
    required this.boardId,
    required this.goal,
    required this.actions,
    required this.run,
  });

  @override
  Widget build(BuildContext context) {
    final entry = goal.reflection;
    return GoalSection(
      title: 'Journal',
      children: [
        Column(
          spacing: 12,
          children: [
            AutosaveField(
              value: entry?.notes ?? '',
              minLines: 2,
              decoration: const InputDecoration(labelText: 'Notes'),
              onSave: (text) => run(
                () => actions.upsertReflection(
                  boardId,
                  goal.position,
                  notes: text,
                ),
              ),
            ),
            AutosaveField(
              value: entry?.victories ?? '',
              decoration: const InputDecoration(labelText: 'What went well'),
              onSave: (text) => run(
                () => actions.upsertReflection(
                  boardId,
                  goal.position,
                  victories: text,
                ),
              ),
            ),
            AutosaveField(
              value: entry?.obstacles ?? '',
              decoration: const InputDecoration(
                labelText: 'What got in the way',
              ),
              onSave: (text) => run(
                () => actions.upsertReflection(
                  boardId,
                  goal.position,
                  obstacles: text,
                ),
              ),
            ),
          ],
        ),
      ],
    );
  }
}
