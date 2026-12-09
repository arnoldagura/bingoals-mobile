import 'package:bingoals_mobile/presentation/widgets/goal/fitted_goal_text.dart';
import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  testWidgets('words are not split, whatever style surrounds the text', (
    tester,
  ) async {
    await tester.pumpWidget(
      const MaterialApp(
        home: DefaultTextStyle(
          style: TextStyle(letterSpacing: 2),
          child: Center(
            child: SizedBox.square(
              dimension: 100,
              child: FittedGoalText('Meditate daily', style: TextStyle()),
            ),
          ),
        ),
      ),
    );
    final text = tester.renderObject<RenderParagraph>(
      find.text('Meditate daily'),
    );
    final longestWord = text.getMinIntrinsicWidth(double.infinity);
    expect(longestWord, lessThanOrEqualTo(100));
  });
}
