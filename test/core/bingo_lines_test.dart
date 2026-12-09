import 'package:bingoals_mobile/core/utils/bingo_lines.dart';
import 'package:bingoals_mobile/data/models/models.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  test('finds rows, columns and both diagonals', () {
    expect(completedLinePositions({3, 4, 5}, 3), {3, 4, 5});
    expect(completedLinePositions({1, 4, 7}, 3), {1, 4, 7});
    expect(completedLinePositions({0, 4, 8}, 3), {0, 4, 8});
    expect(completedLinePositions({2, 4, 6, 0}, 3), {2, 4, 6});
  });

  test('ignores unfinished lines', () {
    expect(completedLinePositions({0, 1, 5, 7}, 3), isEmpty);
  });

  group('milestones', () {
    MiniGoal step(String id, {int? percentage, bool done = false}) => MiniGoal(
      id: id,
      goalId: 'g',
      title: id,
      percentage: percentage,
      isComplete: done,
    );

    test('without a percentage share what is left', () {
      expect(
        milestoneShares([step('a', percentage: 50), step('b'), step('c')]),
        [50, 25, 25],
      );
    });

    test('finishing all of them completes the goal', () {
      final steps = [step('a', done: true), step('b', done: true)];
      const goal = Goal(id: 'g', position: 0, title: 'Goal');
      expect(goal.withMilestones(steps).isCompleted, isTrue);
      expect(
        goal.withMilestones(steps, canComplete: false).status,
        GoalStatus.inProgress,
      );
    });
  });
}
