import 'package:flutter/material.dart';

import '../../../core/constants/board_categories.dart';
import '../../../core/theme/theme_presets.dart';
import '../../../core/theme/typography.dart';
import '../../widgets/goal/ink_blot.dart';

class PickFocusStep extends StatelessWidget {
  final ValueChanged<BoardCategory> onPick;

  const PickFocusStep({super.key, required this.onPick});

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    return ListView(
      padding: const EdgeInsets.fromLTRB(24, 0, 24, 24),
      children: [
        const Center(child: _SampleCard()),
        const SizedBox(height: 24),
        Text(
          'Turn your goals into a game of bingo',
          style: AppTypography.displaySmall.copyWith(
            color: scheme.onSurface,
            height: 1.15,
          ),
        ),
        const SizedBox(height: 12),
        Text(
          'Put a goal in each square and mark it when you get there. '
          'Finish a line for a bingo. What should your first board be about?',
          style: AppTypography.bodyLarge.copyWith(
            color: scheme.onSurfaceVariant,
          ),
        ),
        const SizedBox(height: 20),
        Wrap(
          spacing: 10,
          runSpacing: 10,
          children: [
            for (final category in BoardCategory.all)
              ActionChip(
                avatar: Icon(category.icon, size: 20, color: category.color),
                label: Text(
                  category.key == 'custom'
                      ? 'A bit of everything'
                      : category.label,
                ),
                labelStyle: AppTypography.bodyLarge.copyWith(
                  color: scheme.onSurface,
                ),
                padding: const EdgeInsets.all(10),
                onPressed: () => onPick(category),
              ),
          ],
        ),
      ],
    );
  }
}

/// A finished diagonal: shows the idea without explaining it.
class _SampleCard extends StatelessWidget {
  const _SampleCard();

  @override
  Widget build(BuildContext context) {
    final colors = BoardColors.of(context);
    return ExcludeSemantics(
      child: SizedBox.square(
        dimension: 168,
        child: GridView.count(
          crossAxisCount: 3,
          mainAxisSpacing: 5,
          crossAxisSpacing: 5,
          physics: const NeverScrollableScrollPhysics(),
          children: [
            for (var i = 0; i < 9; i++)
              DecoratedBox(
                decoration: BoxDecoration(
                  color: Theme.of(context).colorScheme.surface,
                  borderRadius: BorderRadius.circular(10),
                  border: i % 4 == 0
                      ? Border.all(color: colors.ink, width: 2)
                      : Border.all(color: colors.border),
                ),
                child: i % 4 == 0 || i == 5
                    ? InkBlot(color: colors.ink, seed: i)
                    : null,
              ),
          ],
        ),
      ),
    );
  }
}
