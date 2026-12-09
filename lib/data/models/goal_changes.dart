import 'goal.dart';
import 'mini_goal.dart';

/// Share of the goal each milestone is worth. Milestones without their own
/// percentage split what is left equally. Mirrors the server's calculation.
List<double> milestoneShares(List<MiniGoal> milestones) {
  final fixed = milestones.fold<double>(0, (s, m) => s + (m.percentage ?? 0));
  final open = milestones.where((m) => m.percentage == null).length;
  final each = open > 0 ? (100 - fixed) / open : 0.0;
  return milestones.map((m) => m.percentage?.toDouble() ?? each).toList();
}

/// What a goal looks like after a change, worked out on the device so the
/// screen can update before the server answers.
extension GoalChanges on Goal {
  Goal withCompletion(bool completed) => copyWith(
    isCompleted: completed,
    status: completed
        ? GoalStatus.completed
        : (progress > 0 ? GoalStatus.inProgress : GoalStatus.notStarted),
    completedAt: () => completed ? (completedAt ?? DateTime.now()) : null,
    completedByCount: completed == isCompleted
        ? completedByCount
        : (completedByCount + (completed ? 1 : -1)).clamp(0, 1 << 30),
  );

  /// Replaces the milestones and recalculates progress. [canComplete] is false
  /// while the goal still needs approvals from other members.
  Goal withMilestones(List<MiniGoal> milestones, {bool canComplete = true}) {
    final shares = milestoneShares(milestones);
    var total = 0.0;
    for (var i = 0; i < milestones.length; i++) {
      if (milestones[i].isComplete) total += shares[i];
    }
    final newProgress = total.round().clamp(0, 100);
    final done = newProgress >= 100 && (isCompleted || canComplete);
    return copyWith(
      miniGoals: milestones,
      progress: newProgress,
    ).withCompletion(done);
  }

  Goal withMilestone(
    String id,
    MiniGoal Function(MiniGoal) change, {
    bool canComplete = true,
  }) => withMilestones([
    for (final m in miniGoals) m.id == id ? change(m) : m,
  ], canComplete: canComplete);
}
