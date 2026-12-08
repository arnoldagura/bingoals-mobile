import 'package:flutter/material.dart';

import '../../../core/theme/goal_colors.dart';
import '../../../core/theme/typography.dart';
import '../../../data/models/models.dart';
import '../common/photo.dart';
import 'fitted_goal_text.dart';
import 'ink_blot.dart';

/// One square on the board.
class GoalCell extends StatelessWidget {
  final Goal goal;

  /// Part of a finished row, column or diagonal.
  final bool isInLine;

  /// Approvals still needed before the goal can be completed.
  final int approvalsNeeded;
  final VoidCallback? onTap;
  final VoidCallback? onLongPress;

  const GoalCell({
    super.key,
    required this.goal,
    this.isInLine = false,
    this.approvalsNeeded = 0,
    this.onTap,
    this.onLongPress,
  });

  static final _radius = BorderRadius.circular(10);
  static const _stamp = Duration(milliseconds: 280);

  String get _photo =>
      goal.memories.where((m) => m.isBoardImage).firstOrNull?.imageUrl ??
      goal.imageUrl ??
      '';

  String get _label {
    if (goal.isEmpty) return 'Empty square ${goal.position + 1}';
    final state = goal.isCompleted
        ? 'completed'
        : goal.progress > 0
        ? '${goal.progress} percent done'
        : 'not started';
    return [
      goal.title!,
      state,
      if (isInLine) 'part of a finished line',
      if (!goal.isCompleted && approvalsNeeded > 0)
        'needs $approvalsNeeded more approvals',
      if (goal.commentCount > 0) '${goal.commentCount} comments',
    ].join(', ');
  }

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final ink = goalInk(context, goal);
    final done = goal.isCompleted && !goal.isEmpty;

    return Semantics(
      label: _label,
      button: true,
      excludeSemantics: true,
      onTap: onTap,
      onLongPress: goal.isEmpty ? null : onLongPress,
      onTapHint: goal.isEmpty ? 'add a goal' : 'open',
      onLongPressHint: done ? 'reopen' : 'mark complete',
      child: Material(
        color: goal.isEmpty ? Colors.transparent : scheme.surface,
        shape: RoundedRectangleBorder(
          borderRadius: _radius,
          side: done && isInLine
              ? BorderSide(color: ink, width: 2)
              : BorderSide(color: scheme.outline),
        ),
        clipBehavior: Clip.antiAlias,
        child: InkWell(
          onTap: onTap,
          onLongPress: goal.isEmpty ? null : onLongPress,
          child: goal.isEmpty
              ? Icon(Icons.add, size: 18, color: scheme.onSurfaceVariant)
              : _filled(context, done, ink),
        ),
      ),
    );
  }

  Widget _filled(BuildContext context, bool done, Color ink) {
    final still = MediaQuery.disableAnimationsOf(context);
    final duration = still ? Duration.zero : _stamp;
    final hasPhoto = done && _photo.isNotEmpty;

    return Stack(
      fit: StackFit.expand,
      children: [
        if (hasPhoto) NetworkPhoto(_photo),
        // Lands from above like a dauber.
        AnimatedScale(
          scale: done ? 1 : 1.6,
          duration: duration,
          curve: Curves.easeOutBack,
          child: AnimatedOpacity(
            opacity: done && !hasPhoto ? 1 : 0,
            duration: duration,
            child: InkBlot(color: ink, seed: goal.position),
          ),
        ),
        if (hasPhoto) _photoCaption() else _content(context, done),
        if (!done && goal.progress > 0)
          Align(
            alignment: Alignment.bottomCenter,
            child: LinearProgressIndicator(
              value: goal.progress / 100,
              minHeight: 4,
              color: ink,
              backgroundColor: ink.withValues(alpha: 0.18),
            ),
          ),
        if (goal.commentCount > 0) _commentDot(hasPhoto ? Colors.white : ink),
      ],
    );
  }

  Widget _content(BuildContext context, bool done) {
    final icon = goal.icon ?? '';
    if (done && icon.isNotEmpty) {
      return Padding(
        padding: const EdgeInsets.all(14),
        child: FittedBox(child: Text(icon)),
      );
    }
    return Padding(
      padding: const EdgeInsets.fromLTRB(4, 4, 4, 6),
      child: Center(
        child: FittedGoalText(
          goal.title!,
          style: AppTypography.bodyMedium.copyWith(
            color: Theme.of(context).colorScheme.onSurface,
            fontWeight: FontWeight.w500,
            letterSpacing: 0,
            height: 1.15,
          ),
        ),
      ),
    );
  }

  Widget _commentDot(Color color) => Align(
    alignment: Alignment.topRight,
    child: Container(
      width: 6,
      height: 6,
      margin: const EdgeInsets.all(5),
      decoration: BoxDecoration(color: color, shape: BoxShape.circle),
    ),
  );

  Widget _photoCaption() => Align(
    alignment: Alignment.bottomCenter,
    child: Container(
      width: double.infinity,
      padding: const EdgeInsets.fromLTRB(4, 14, 4, 4),
      decoration: const BoxDecoration(
        gradient: LinearGradient(
          begin: Alignment.topCenter,
          end: Alignment.bottomCenter,
          colors: [Colors.transparent, Colors.black87],
        ),
      ),
      child: Text(
        goal.title!,
        style: AppTypography.caption.copyWith(
          color: Colors.white,
          fontSize: 10,
          fontWeight: FontWeight.w600,
        ),
        textScaler: TextScaler.noScaling,
        textAlign: TextAlign.center,
        maxLines: 1,
        overflow: TextOverflow.ellipsis,
      ),
    ),
  );
}
