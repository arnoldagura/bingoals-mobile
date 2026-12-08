import 'package:bingoals_mobile/app.dart';
import 'package:bingoals_mobile/data/api/boards_api.dart';
import 'package:bingoals_mobile/data/providers/auth_provider.dart';
import 'package:bingoals_mobile/presentation/widgets/dashboard/board_card.dart';
import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';

import '../helpers/fakes.dart';

void main() {
  late FakeBoardsApi api;

  Future<void> open(WidgetTester tester) async {
    useFakeSecureStorage();
    api = FakeBoardsApi(makeBoard(completed: true));
    tester.view
      ..physicalSize = const Size(375, 812)
      ..devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          boardsApiProvider.overrideWithValue(api),
          authProvider.overrideWith(FakeAuth.new),
        ],
        child: const BingoalsApp(),
      ),
    );
    await tester.pumpAndSettle();
  }

  testWidgets('a board shows its progress and opens on tap', (tester) async {
    await open(tester);
    expect(find.text('1 of 1 done'), findsOneWidget);

    await tester.tap(find.byType(BoardCard));
    await tester.pumpAndSettle();
    expect(find.text('Run a 5K'), findsOneWidget);
  });

  testWidgets('tab labels are styled', (tester) async {
    await open(tester);
    final label = tester.renderObject<RenderParagraph>(find.text('Gallery'));
    expect(label.text.style?.decoration, isNot(TextDecoration.underline));
  });

  testWidgets('a failed join says what went wrong', (tester) async {
    await open(tester);
    await tester.tap(find.text('Join'));
    await tester.pumpAndSettle();
    api.failWrites = true;
    await tester.enterText(find.byType(TextField), 'ABC123');
    await tester.tap(find.text('Join Board'));
    await tester.pumpAndSettle();
    expect(find.textContaining("Couldn't reach the server"), findsOneWidget);
  });
}
