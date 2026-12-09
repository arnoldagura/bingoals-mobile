import 'dart:async';

import 'package:bingoals_mobile/core/theme/app_theme.dart';
import 'package:bingoals_mobile/core/theme/theme_presets.dart';
import 'package:bingoals_mobile/data/api/boards_api.dart';
import 'package:bingoals_mobile/data/models/models.dart';
import 'package:bingoals_mobile/data/providers/auth_provider.dart';
import 'package:bingoals_mobile/presentation/screens/board/board_screen.dart';
import 'package:bingoals_mobile/presentation/widgets/goal/goal_cell.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';

import '../helpers/fakes.dart';

void main() {
  late FakeBoardsApi api;

  setUp(() {
    useFakeSecureStorage();
    api = FakeBoardsApi(makeBoard());
  });

  Future<void> open(
    WidgetTester tester, {
    Size size = const Size(375, 812),
    double textScale = 1,
    ThemePreset theme = ThemePreset.light,
    bool reduceMotion = false,
  }) async {
    tester.view
      ..physicalSize = size
      ..devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          boardsApiProvider.overrideWithValue(api),
          authProvider.overrideWith(FakeAuth.new),
        ],
        child: MaterialApp(
          theme: AppTheme.fromPreset(theme),
          builder: (context, child) => MediaQuery(
            data: MediaQuery.of(context).copyWith(
              textScaler: TextScaler.linear(textScale),
              disableAnimations: reduceMotion,
            ),
            child: child!,
          ),
          home: const BoardScreen(boardId: 'b1'),
        ),
      ),
    );
    await tester.pumpAndSettle();
  }

  Goal goal() => api.server.goals[0];

  testWidgets('opening a goal and marking it complete, then undoing', (
    tester,
  ) async {
    await open(tester);
    await tester.tap(find.text('Run a 5K'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Mark complete'));
    await tester.pumpAndSettle();

    expect(find.text('Mark complete'), findsNothing);
    expect(find.text('1 of 1 done'), findsOneWidget);
    expect(goal().isCompleted, isTrue);

    await tester.tap(find.text('Undo'));
    await tester.pumpAndSettle();
    expect(find.text('0 of 1 done'), findsOneWidget);
    expect(goal().isCompleted, isFalse);
  });

  testWidgets('holding a goal completes it before the server answers', (
    tester,
  ) async {
    await open(tester);
    api.gate = Completer();
    await tester.longPress(find.text('Run a 5K'));
    await tester.pump();

    expect(find.text('1 of 1 done'), findsOneWidget);
    expect(goal().isCompleted, isFalse);
    api.gate!.complete();
    await tester.pumpAndSettle();
    expect(goal().isCompleted, isTrue);
  });

  testWidgets('a bingo is announced and can still be undone', (tester) async {
    await open(tester, reduceMotion: true);
    api.lines = ['row'];
    await tester.longPress(find.text('Run a 5K'));
    await tester.pumpAndSettle();
    expect(find.text('Bingo! Full row, +5 gems'), findsOneWidget);

    await tester.tap(find.text('Undo'));
    await tester.pumpAndSettle();
    expect(goal().isCompleted, isFalse);
  });

  testWidgets('a failed change goes back and says why', (tester) async {
    await open(tester);
    api.failWrites = true;
    await tester.longPress(find.text('Run a 5K'));
    await tester.pumpAndSettle();

    expect(find.text('0 of 1 done'), findsOneWidget);
    expect(find.textContaining("Couldn't reach the server"), findsOneWidget);
  });

  testWidgets('adding goals from an idea and in a row', (tester) async {
    await open(tester);
    await tester.tap(find.byIcon(Icons.add).first);
    await tester.pumpAndSettle();
    await tester.tap(find.text('Visit somewhere new'));
    await tester.pump();
    await tester.ensureVisible(find.text('Add and write another'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Add and write another'));
    await tester.pumpAndSettle();
    await tester.enterText(find.byType(TextField), 'Plant a tree');
    await tester.pump();
    await tester.ensureVisible(find.text('Add goal'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Add goal'));
    await tester.pumpAndSettle();

    expect(api.server.goals[1].title, 'Visit somewhere new');
    expect(api.server.goals[2].title, 'Plant a tree');
    expect(find.text('0 of 3 done'), findsOneWidget);
  });

  testWidgets('notes are saved even if the sheet is closed right away', (
    tester,
  ) async {
    await open(tester);
    await tester.tap(find.text('Run a 5K'));
    await tester.pumpAndSettle();
    final notes = find.widgetWithText(TextField, 'Notes');
    await tester.scrollUntilVisible(
      notes,
      200,
      scrollable: find.byType(Scrollable).last,
    );
    await tester.enterText(notes, 'Bought shoes');
    Navigator.of(tester.element(notes)).pop();
    await tester.pumpAndSettle();

    expect(goal().reflection?.notes, 'Bought shoes');
    expect(tester.takeException(), isNull);
  });

  testWidgets('ticking the last milestone completes the goal', (tester) async {
    api.server = makeBoard(
      steps: const [MiniGoal(id: 'm1', goalId: 'g0', title: 'Run 1K')],
    );
    await open(tester);
    await tester.tap(find.text('Run a 5K'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Run 1K'));
    await tester.pumpAndSettle();

    expect(api.completions, [true], reason: 'collects the gems');
    expect(find.text('1 of 1 done'), findsOneWidget);
  });

  testWidgets('a goal that needs approvals cannot be completed yet', (
    tester,
  ) async {
    api.server = makeBoard(requireVotes: true);
    await open(tester);
    await tester.longPress(find.text('Run a 5K'));
    await tester.pumpAndSettle();
    expect(find.textContaining('Needs 1 more approval'), findsOneWidget);

    await tester.tap(find.text('Run a 5K'));
    await tester.pumpAndSettle();
    expect(find.text('Mark complete'), findsNothing);
    expect(find.text('Approve'), findsOneWidget);
    expect(api.completions, isEmpty);

    await tester.pumpWidget(const SizedBox());
    await tester.pump(const Duration(seconds: 5));
  });

  testWidgets('never asks for more approvals than there are members', (
    tester,
  ) async {
    // Set to 3 approvals, then a member left: 2 remain and 1 has approved.
    api.server = makeBoard(requireVotes: true, voteThreshold: 3);
    await open(tester);
    await tester.tap(find.text('Run a 5K'));
    await tester.pumpAndSettle();
    expect(find.text('1 of 2'), findsOneWidget);
    expect(find.textContaining('Needs 1 more approval'), findsOneWidget);

    await tester.pumpWidget(const SizedBox());
    await tester.pump(const Duration(seconds: 5));
  });

  testWidgets('empty squares are as big as filled ones', (tester) async {
    await open(tester);
    final cells = find.byType(GoalCell);
    final surfaces = find.descendant(
      of: cells,
      matching: find.byType(InkWell),
    );
    final filled = tester.getSize(surfaces.at(0));
    expect(filled.width, closeTo(filled.height, 0.5));
    expect(tester.getSize(surfaces.at(1)), filled);
  });

  testWidgets('goal text is measured again when the font arrives', (
    tester,
  ) async {
    await open(tester);
    final text = find.text('Run a 5K');
    final before = tester.widget(text);
    await PaintingBinding.instance.handleSystemMessage({
      'type': 'fontsChange',
    });
    await tester.pump();
    expect(tester.widget(text), isNot(same(before)));
  });

  testWidgets('the view switch stays readable after switching', (tester) async {
    Color iconColor(IconData icon) => tester
        .widget<RichText>(
          find.descendant(
            of: find.byIcon(icon),
            matching: find.byType(RichText),
          ),
        )
        .text
        .style!
        .color!;

    await open(tester);
    final selected = iconColor(Icons.grid_view_rounded);
    final unselected = iconColor(Icons.photo_library_outlined);
    expect(selected, isNot(unselected));

    await tester.tap(find.byTooltip('Vision board'));
    await tester.pumpAndSettle();
    expect(iconColor(Icons.photo_library_outlined), selected);
    expect(iconColor(Icons.grid_view_rounded), unselected);
  });

  testWidgets('screen readers hear the goal and its state', (tester) async {
    final semantics = tester.ensureSemantics();
    api.server = makeBoard(completed: true);
    await open(tester);
    expect(
      find.bySemanticsLabel('Run a 5K, completed, 2 comments'),
      findsOneWidget,
    );
    expect(find.bySemanticsLabel('Empty square 2'), findsOneWidget);
    semantics.dispose();
  });

  for (final (size, scale) in [
    (const Size(320, 568), 2.0),
    (const Size(375, 812), 1.0),
    (const Size(768, 1024), 1.0),
    (const Size(1024, 768), 1.3),
  ]) {
    testWidgets('fits ${size.width.toInt()} wide, text x$scale', (
      tester,
    ) async {
      await open(
        tester,
        size: size,
        textScale: scale,
        theme: ThemePreset.midnight,
      );
      await tester.tap(find.byIcon(Icons.add).first);
      await tester.pumpAndSettle();
      await tester.tap(find.byTooltip('Close').last);
      await tester.pumpAndSettle();
      await tester.tap(find.bySemanticsLabel(RegExp('^Run a 5K')));
      await tester.pumpAndSettle();
      await tester.drag(find.byType(ListView).first, const Offset(0, -2000));
      await tester.pumpAndSettle();
      expect(find.text('Mark complete'), findsOneWidget);
    });
  }
}
