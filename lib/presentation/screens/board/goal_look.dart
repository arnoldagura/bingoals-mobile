import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/constants/goal_icons.dart';
import '../../../core/theme/goal_colors.dart';
import '../../../core/theme/theme_presets.dart';
import '../../../data/models/models.dart';
import '../../../data/providers/boards_provider.dart';
import '../../widgets/common/styled_bottom_sheet.dart';
import 'goal_section.dart';
import 'goal_sheet.dart';

/// Ink colour and icon the square gets once the goal is completed.
class GoalLook extends ConsumerWidget {
  final String boardId;
  final Goal goal;
  final RunChange run;

  const GoalLook({
    super.key,
    required this.boardId,
    required this.goal,
    required this.run,
  });

  Future<void> _pickIcon(BuildContext context, BoardActions actions) async {
    final icon = await showStyledBottomSheet<String>(
      context: context,
      builder: (_) => _IconPicker(current: goal.icon ?? ''),
    );
    if (icon == null) return;
    await run(() => actions.updateGoalIcon(boardId, goal.position, icon: icon));
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final actions = ref.read(boardActionsProvider);
    final mood = goalInks.containsKey(goal.mood) ? goal.mood! : '';
    final icon = goal.icon ?? '';
    final options = {
      '': (label: 'Theme colour', color: BoardColors.of(context).ink),
      ...goalInks,
    };

    return GoalSection(
      title: 'When completed',
      children: [
        Wrap(
          children: [
            for (final MapEntry(:key, :value) in options.entries)
              _InkOption(
                label: value.label,
                color: value.color,
                isSelected: key == mood,
                onTap: () => run(
                  () => actions.updateGoalMood(boardId, goal.position, key),
                ),
              ),
          ],
        ),
        ListTile(
          contentPadding: EdgeInsets.zero,
          leading: icon.isEmpty
              ? const Icon(Icons.add_reaction_outlined)
              : Text(icon, style: const TextStyle(fontSize: 24)),
          title: Text(icon.isEmpty ? 'Add an icon' : 'Change icon'),
          subtitle: const Text('Shown instead of the text'),
          onTap: () => _pickIcon(context, actions),
        ),
      ],
    );
  }
}

class _InkOption extends StatelessWidget {
  final String label;
  final Color color;
  final bool isSelected;
  final VoidCallback onTap;

  const _InkOption({
    required this.label,
    required this.color,
    required this.isSelected,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) => Semantics(
    selected: isSelected,
    child: IconButton(
      onPressed: onTap,
      tooltip: label,
      icon: CircleAvatar(
        radius: 15,
        backgroundColor: color,
        child: isSelected
            ? Icon(
                Icons.check,
                size: 18,
                color: color.computeLuminance() > 0.179
                    ? Colors.black
                    : Colors.white,
              )
            : null,
      ),
    ),
  );
}

/// Closes with the chosen icon, or an empty string for none.
class _IconPicker extends StatelessWidget {
  final String current;

  const _IconPicker({required this.current});

  @override
  Widget build(BuildContext context) => StyledBottomSheetContent(
    title: 'Choose an icon',
    showClose: true,
    padding: const EdgeInsets.fromLTRB(16, 8, 16, 24),
    child: Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        Flexible(
          child: GridView.extent(
            shrinkWrap: true,
            maxCrossAxisExtent: 60,
            children: [
              for (final icon in goalIcons)
                IconButton(
                  isSelected: icon == current,
                  onPressed: () => Navigator.pop(context, icon),
                  icon: Text(icon, style: const TextStyle(fontSize: 26)),
                ),
            ],
          ),
        ),
        if (current.isNotEmpty)
          TextButton(
            onPressed: () => Navigator.pop(context, ''),
            child: const Text('Remove icon'),
          ),
      ],
    ),
  );
}
