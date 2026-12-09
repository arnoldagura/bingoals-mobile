import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/theme/goal_colors.dart';
import '../../../core/theme/typography.dart';
import '../../../data/models/models.dart';
import '../../../data/providers/boards_provider.dart';
import '../../widgets/common/photo.dart';
import 'goal_section.dart';
import 'goal_sheet.dart';
import 'milestone_edit_dialog.dart';

class GoalMilestones extends ConsumerStatefulWidget {
  final String boardId;
  final Goal goal;
  final bool canComplete;
  final RunChange run;

  /// The last milestone was ticked and the goal is complete.
  final VoidCallback onFinished;

  const GoalMilestones({
    super.key,
    required this.boardId,
    required this.goal,
    required this.canComplete,
    required this.run,
    required this.onFinished,
  });

  @override
  ConsumerState<GoalMilestones> createState() => _GoalMilestonesState();
}

class _GoalMilestonesState extends ConsumerState<GoalMilestones> {
  final _controller = TextEditingController();
  final _focus = FocusNode();

  Goal get _goal => widget.goal;
  BoardActions get _actions => ref.read(boardActionsProvider);

  @override
  void dispose() {
    _controller.dispose();
    _focus.dispose();
    super.dispose();
  }

  Future<void> _add() async {
    final title = _controller.text.trim();
    if (title.isEmpty) return;
    _controller.clear();
    _focus.requestFocus();
    final ok = await widget.run(
      () => _actions.createMiniGoal(
        widget.boardId,
        _goal.position,
        title: title,
      ),
    );
    if (!ok && mounted && _controller.text.isEmpty) _controller.text = title;
  }

  Future<void> _toggle(MiniGoal milestone) async {
    final finishes =
        widget.canComplete &&
        _goal
            .withMilestone(milestone.id, (m) => m.copyWith(isComplete: true))
            .isCompleted &&
        !milestone.isComplete;
    final ok = await widget.run(
      () => _actions.toggleMiniGoal(widget.boardId, _goal.position, milestone),
    );
    if (ok && finishes && mounted) widget.onFinished();
  }

  Future<void> _onMenu(MiniGoal milestone, _MilestoneAction action) async {
    final position = _goal.position;
    switch (action) {
      case _MilestoneAction.edit:
        final edited = await showMilestoneDialog(
          context,
          milestone: milestone,
          all: _goal.miniGoals,
        );
        if (edited == null) return;
        await widget.run(
          () => _actions.updateMiniGoal(
            widget.boardId,
            position,
            milestone.id,
            title: edited.title,
            percentage: edited.percentage,
          ),
        );
      case _MilestoneAction.photo:
        final photo = await pickPhoto(context);
        if (photo == null) return;
        await widget.run(() async {
          final url = await _actions.uploadImage(photo.path);
          await _actions.updateMilestoneImage(
            widget.boardId,
            position,
            milestone.id,
            url,
          );
        });
      case _MilestoneAction.delete:
        await widget.run(
          () => _actions.deleteMiniGoal(widget.boardId, position, milestone.id),
        );
    }
  }

  @override
  Widget build(BuildContext context) {
    final milestones = _goal.miniGoals;
    final locked = _goal.isCompleted;
    if (locked && milestones.isEmpty) return const SizedBox.shrink();
    final ink = goalInk(context, _goal);

    return GoalSection(
      title: 'Milestones',
      trailing: milestones.isEmpty ? null : Text('${_goal.progress}%'),
      children: [
        if (milestones.isEmpty)
          Text(
            'Break a big goal into steps and tick them off as you go.',
            style: AppTypography.bodyMedium.copyWith(
              color: Theme.of(context).colorScheme.onSurfaceVariant,
            ),
          )
        else
          ExcludeSemantics(
            child: LinearProgressIndicator(
              value: _goal.progress / 100,
              minHeight: 6,
              borderRadius: BorderRadius.circular(3),
              color: ink,
              backgroundColor: ink.withValues(alpha: 0.18),
            ),
          ),
        const SizedBox(height: 4),
        for (final milestone in milestones)
          _MilestoneRow(
            milestone: milestone,
            locked: locked,
            onToggle: () => _toggle(milestone),
            onMenu: (action) => _onMenu(milestone, action),
          ),
        if (!locked) _addField(),
      ],
    );
  }

  Widget _addField() => Padding(
    padding: const EdgeInsets.only(top: 8),
    child: TextField(
      controller: _controller,
      focusNode: _focus,
      maxLength: 100,
      textCapitalization: TextCapitalization.sentences,
      textInputAction: TextInputAction.done,
      onSubmitted: (_) => _add(),
      decoration: InputDecoration(
        hintText: 'Add a milestone',
        counterText: '',
        suffixIcon: IconButton(
          onPressed: _add,
          icon: const Icon(Icons.add),
          tooltip: 'Add milestone',
        ),
      ),
    ),
  );
}

enum _MilestoneAction { edit, photo, delete }

class _MilestoneRow extends StatelessWidget {
  final MiniGoal milestone;
  final bool locked;
  final VoidCallback onToggle;
  final ValueChanged<_MilestoneAction> onMenu;

  const _MilestoneRow({
    required this.milestone,
    required this.locked,
    required this.onToggle,
    required this.onMenu,
  });

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final photo = milestone.imageUrl ?? '';
    final busy = milestone.isDraft;

    return Row(
      children: [
        Expanded(
          child: CheckboxListTile(
            contentPadding: EdgeInsets.zero,
            controlAffinity: ListTileControlAffinity.leading,
            value: milestone.isComplete,
            onChanged: locked || busy ? null : (_) => onToggle(),
            title: Text(
              milestone.title,
              style: AppTypography.bodyLarge.copyWith(
                color: milestone.isComplete
                    ? scheme.onSurfaceVariant
                    : scheme.onSurface,
              ),
            ),
            subtitle: milestone.percentage == null
                ? null
                : Text('${milestone.percentage}% of the goal'),
          ),
        ),
        if (photo.isNotEmpty)
          ClipRRect(
            borderRadius: BorderRadius.circular(6),
            child: SizedBox.square(dimension: 40, child: NetworkPhoto(photo)),
          ),
        if (!locked)
          PopupMenuButton<_MilestoneAction>(
            enabled: !busy,
            tooltip: 'Options for ${milestone.title}',
            onSelected: onMenu,
            itemBuilder: (_) => [
              const PopupMenuItem(
                value: _MilestoneAction.edit,
                child: Text('Edit'),
              ),
              PopupMenuItem(
                value: _MilestoneAction.photo,
                child: Text(photo.isEmpty ? 'Add photo' : 'Change photo'),
              ),
              const PopupMenuItem(
                value: _MilestoneAction.delete,
                child: Text('Delete'),
              ),
            ],
          ),
      ],
    );
  }
}
