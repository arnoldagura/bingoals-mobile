import 'package:flutter/material.dart';

import '../../../core/constants/board_categories.dart';
import '../../../core/constants/goal_suggestions.dart';
import '../../../core/theme/typography.dart';

class PickGoalsStep extends StatefulWidget {
  final BoardCategory focus;
  final List<String> goals;
  final ValueChanged<String> onToggle;

  const PickGoalsStep({
    super.key,
    required this.focus,
    required this.goals,
    required this.onToggle,
  });

  @override
  State<PickGoalsStep> createState() => _PickGoalsStepState();
}

class _PickGoalsStepState extends State<PickGoalsStep> {
  final _controller = TextEditingController();

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  void _addOwn() {
    final goal = _controller.text.trim();
    if (goal.isEmpty) return;
    if (!widget.goals.contains(goal)) widget.onToggle(goal);
    _controller.clear();
  }

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final ideas = goalSuggestions(widget.focus.key);
    final own = widget.goals.where((g) => !ideas.contains(g));

    return ListView(
      padding: const EdgeInsets.fromLTRB(24, 8, 24, 24),
      children: [
        Text(
          'Pick your first goals',
          style: AppTypography.displaySmall.copyWith(
            color: scheme.onSurface,
            height: 1.15,
          ),
        ),
        const SizedBox(height: 20),
        TextField(
          controller: _controller,
          maxLength: 100,
          textCapitalization: TextCapitalization.sentences,
          textInputAction: TextInputAction.done,
          onSubmitted: (_) => _addOwn(),
          decoration: InputDecoration(
            hintText: 'Write your own',
            counterText: '',
            suffixIcon: IconButton(
              onPressed: _addOwn,
              icon: const Icon(Icons.add),
              tooltip: 'Add goal',
            ),
          ),
        ),
        const SizedBox(height: 16),
        Wrap(
          spacing: 8,
          runSpacing: 4,
          children: [
            for (final goal in [...own, ...ideas])
              FilterChip(
                label: Text(goal),
                labelStyle: AppTypography.bodyMedium.copyWith(
                  color: scheme.onSurface,
                ),
                selected: widget.goals.contains(goal),
                showCheckmark: true,
                checkmarkColor: scheme.onSurface,
                onSelected: (_) => widget.onToggle(goal),
              ),
          ],
        ),
      ],
    );
  }
}
