import 'package:flutter/material.dart';

import '../../../core/theme/goal_colors.dart';
import '../../../core/theme/typography.dart';
import '../../../core/utils/time_ago.dart';
import '../../../data/models/models.dart';
import '../../widgets/common/photo.dart';
import '../../widgets/goal/ink_blot.dart';

/// Completed goals as a wall of photos.
class VisionView extends StatelessWidget {
  final Board board;
  final void Function(int position) onOpen;

  const VisionView({super.key, required this.board, required this.onOpen});

  @override
  Widget build(BuildContext context) {
    final done = board.goals.where((g) => g.isCompleted && !g.isEmpty).toList();
    if (done.isEmpty) {
      return Center(
        child: Padding(
          padding: const EdgeInsets.all(40),
          child: Text(
            'Goals you complete appear here. Add a photo to one to remember '
            'how it went.',
            style: AppTypography.bodyLarge.copyWith(
              color: Theme.of(context).colorScheme.onSurfaceVariant,
            ),
            textAlign: TextAlign.center,
          ),
        ),
      );
    }
    return GridView.builder(
      padding: const EdgeInsets.fromLTRB(20, 12, 20, 32),
      gridDelegate: const SliverGridDelegateWithMaxCrossAxisExtent(
        maxCrossAxisExtent: 240,
        crossAxisSpacing: 18,
        mainAxisSpacing: 22,
        childAspectRatio: 0.8,
      ),
      itemCount: done.length,
      itemBuilder: (_, i) => _Print(
        goal: done[i],
        tilt: const [-0.03, 0.02, -0.015, 0.03][i % 4],
        onTap: () => onOpen(done[i].position),
      ),
    );
  }
}

class _Print extends StatelessWidget {
  final Goal goal;
  final double tilt;
  final VoidCallback onTap;

  const _Print({required this.goal, required this.tilt, required this.onTap});

  static const _paper = Color(0xFFFFFCF7);
  static const _writing = Color(0xFF1C1917);

  @override
  Widget build(BuildContext context) {
    final photo = goal.memories.where((m) => m.isBoardImage).firstOrNull;
    final url = photo?.imageUrl ?? goal.imageUrl ?? '';
    final caption = photo != null && photo.label.isNotEmpty
        ? photo.label
        : goal.title!;
    final icon = goal.icon ?? '';

    return Transform.rotate(
      angle: tilt,
      child: Material(
        color: _paper,
        elevation: 3,
        borderRadius: BorderRadius.circular(4),
        clipBehavior: Clip.antiAlias,
        child: InkWell(
          onTap: onTap,
          child: Padding(
            padding: const EdgeInsets.all(10),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Expanded(
                  child: url.isNotEmpty
                      ? NetworkPhoto(url)
                      : Stack(
                          alignment: Alignment.center,
                          children: [
                            InkBlot(
                              color: goalInk(context, goal),
                              seed: goal.position,
                            ),
                            if (icon.isNotEmpty)
                              Text(icon, style: const TextStyle(fontSize: 40)),
                          ],
                        ),
                ),
                const SizedBox(height: 8),
                Text(
                  caption,
                  style: AppTypography.headlineSmall.copyWith(
                    fontSize: 14,
                    fontStyle: FontStyle.italic,
                    color: _writing,
                    height: 1.25,
                  ),
                  maxLines: 2,
                  overflow: TextOverflow.ellipsis,
                ),
                if (goal.completedAt != null)
                  Text(
                    shortDate(goal.completedAt!),
                    style: AppTypography.bodySmall.copyWith(
                      color: _writing.withValues(alpha: 0.7),
                    ),
                  ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
