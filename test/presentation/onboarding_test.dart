import 'package:bingoals_mobile/app.dart';
import 'package:bingoals_mobile/data/api/boards_api.dart';
import 'package:bingoals_mobile/data/models/models.dart';
import 'package:bingoals_mobile/data/providers/auth_provider.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';

import '../helpers/fakes.dart';

class _NewUserApi extends FakeBoardsApi {
  _NewUserApi() : super(makeBoard());

  bool hasBoard = false;

  @override
  Future<List<BoardSummary>> getBoards() async =>
      hasBoard ? super.getBoards() : [];

  @override
  Future<Board> createBoard({
    required String title,
    int? year,
    int gridSize = 5,
    String? category,
    String boardType = 'personal',
    int maxMembers = 5,
  }) {
    hasBoard = true;
    return super.createBoard(title: title, gridSize: gridSize);
  }
}

void main() {
  late _NewUserApi api;

  Future<void> start(WidgetTester tester) async {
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

  setUp(() {
    useFakeSecureStorage();
    api = _NewUserApi();
  });

  testWidgets('a new user ends up on a board with their own goals', (
    tester,
  ) async {
    await start(tester);
    await tester.ensureVisible(find.text('Fitness'));
    await tester.tap(find.text('Fitness'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Run a 5K'));
    await tester.enterText(find.byType(TextField), 'Climb a mountain');
    await tester.tap(find.byTooltip('Add goal'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Create my board'));
    await tester.pumpAndSettle();

    expect(find.text('0 of 2 done'), findsOneWidget);
    expect(api.server.goals[0].title, 'Run a 5K');
    expect(api.server.goals[1].title, 'Climb a mountain');
  });

  testWidgets('someone who already has boards goes straight to them', (
    tester,
  ) async {
    api.hasBoard = true;
    await start(tester);
    expect(find.text('My Boards'), findsOneWidget);
    expect(find.text('Test'), findsOneWidget);
  });
}
