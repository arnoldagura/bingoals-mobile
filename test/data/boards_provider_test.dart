import 'dart:async';
import 'dart:io';

import 'package:bingoals_mobile/core/theme/theme_controller.dart';
import 'package:bingoals_mobile/core/theme/theme_presets.dart';
import 'package:bingoals_mobile/data/api/boards_api.dart';
import 'package:bingoals_mobile/data/cache/local_cache.dart';
import 'package:bingoals_mobile/data/models/models.dart';
import 'package:bingoals_mobile/data/providers/auth_provider.dart';
import 'package:bingoals_mobile/data/providers/boards_provider.dart';
import 'package:bingoals_mobile/data/providers/shared_board_providers.dart';
import 'package:dio/dio.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:hive_flutter/hive_flutter.dart';

import '../helpers/fakes.dart';

void main() {
  late Directory directory;
  late LocalCache cache;
  late FakeBoardsApi api;
  late ProviderContainer container;

  ProviderContainer makeContainer() => ProviderContainer(
    overrides: [
      localCacheProvider.overrideWithValue(cache),
      boardsApiProvider.overrideWithValue(api),
      authProvider.overrideWith(FakeAuth.new),
    ],
  );

  setUp(() async {
    directory = await Directory.systemTemp.createTemp('bingoals_test');
    Hive.init(directory.path);
    cache = LocalCache(
      boards: await Hive.openBox<String>('boards'),
      preferences: await Hive.openBox<String>('preferences'),
    );
    api = FakeBoardsApi(makeBoard());
    container = makeContainer();
  });

  tearDown(() async {
    container.dispose();
    await Hive.close();
    await directory.delete(recursive: true);
  });

  Board board() => container.read(boardDetailProvider('b1')).requireValue;

  test('completing a goal shows immediately, before the server answers', () async {
    await container.read(boardDetailProvider('b1').future);
    await container.read(boardSummariesProvider.future);
    api.gate = Completer();

    final saving = container
        .read(boardActionsProvider)
        .setGoalCompleted('b1', 0, true);

    expect(board().goals[0].isCompleted, isTrue);
    expect(
      container.read(boardSummariesProvider).requireValue.single.completedCount,
      1,
    );
    api.gate!.complete();
    await saving;
    expect(board().goals[0].isCompleted, isTrue);
  });

  test('a failed save puts the goal back and reports the error', () async {
    await container.read(boardDetailProvider('b1').future);
    api.failWrites = true;

    await expectLater(
      container.read(boardActionsProvider).setGoalCompleted('b1', 0, true),
      throwsA(isA<DioException>()),
    );
    expect(board().goals[0].isCompleted, isFalse);
    expect(cache.readBoard('b1')!.goals[0].isCompleted, isFalse);
  });

  test('complete then undo reach the server in order', () async {
    await container.read(boardDetailProvider('b1').future);
    api.gate = Completer();
    final actions = container.read(boardActionsProvider);

    final both = [
      actions.setGoalCompleted('b1', 0, true),
      actions.setGoalCompleted('b1', 0, false),
    ];
    expect(board().goals[0].isCompleted, isFalse);
    api.gate!.complete();
    await Future.wait(both);

    expect(api.completions, [true, false]);
    expect(board().goals[0].isCompleted, isFalse);
  });

  test('a refresh that started earlier cannot undo a newer change', () async {
    await container.read(boardDetailProvider('b1').future);
    api.gate = Completer();
    final saving = container
        .read(boardActionsProvider)
        .setGoalCompleted('b1', 0, true);

    await container.read(boardDetailProvider('b1').notifier).refresh();

    expect(board().goals[0].isCompleted, isTrue);
    api.gate!.complete();
    await saving;
  });

  test('a new board is not lost when a goal is tapped meanwhile', () async {
    await container.read(boardDetailProvider('b1').future);
    await container.read(boardSummariesProvider.future);
    api.otherBoards = [
      const BoardSummary(
        id: 'b2',
        title: 'New',
        year: 2026,
        goalCount: 0,
        completedCount: 0,
      ),
    ];
    api.listGate = Completer();
    final refreshing = container.read(boardSummariesProvider.notifier).refresh();
    await container.read(boardActionsProvider).setGoalCompleted('b1', 0, true);
    api.listGate!.complete();
    await refreshing;

    final boards = container.read(boardSummariesProvider).requireValue;
    expect(boards.map((b) => b.id), ['b1', 'b2']);
    expect(boards.first.completedCount, 1);
  });

  test('a saved board opens offline with all its details', () async {
    await container.read(boardDetailProvider('b1').future);
    await container.read(boardSummariesProvider.future);
    container.dispose();
    api.failReads = true;
    container = makeContainer();

    final saved = await container.read(boardDetailProvider('b1').future);
    await pumpEventQueue();

    expect(saved.goals[0].title, 'Run a 5K');
    expect(saved.goals[0].commentCount, 2);
    expect(saved.goals[0].voteCount, 1);
    expect(saved.members.single.isOwner, isTrue);
    expect(board().goals[0].title, 'Run a 5K');
    final summaries = await container.read(boardSummariesProvider.future);
    expect(summaries.single.members.single.name, 'Ana');
  });

  test('both screens agree on progress and ignore empty cells', () {
    final b = makeBoard(completed: true);
    expect(b.goalCount, 1);
    expect(b.progressPercent, 100);
    expect(BoardSummary.fromBoard(b).progressPercent, b.progressPercent);
  });

  test('a reused square does not show the old comments or perspectives', () async {
    final now = DateTime(2026);
    api
      ..comments = [
        Comment(id: 'c', goalId: 'g0', userId: 'u2', text: 'Old', createdAt: now),
      ]
      ..perspectives = [
        SharedReflection(
          id: 'p',
          goalId: 'g0',
          userId: 'u2',
          text: 'Old',
          createdAt: now,
        ),
      ];
    // Open the goal, then close it.
    final comments = container.listen(goalCommentsProvider('g0').future, (_, _) {});
    final perspectives = container.listen(
      goalPerspectivesProvider('g0').future,
      (_, _) {},
    );
    expect(await comments.read(), hasLength(1));
    expect(await perspectives.read(), hasLength(1));
    comments.close();
    perspectives.close();
    await container.pump();

    // The square is cleared and reused, which keeps the goal's id.
    api
      ..comments = []
      ..perspectives = [];
    expect(await container.read(goalCommentsProvider('g0').future), isEmpty);
    expect(await container.read(goalPerspectivesProvider('g0').future), isEmpty);
  });

  test('the theme is remembered and can return to following the device', () {
    expect(container.read(themePresetProvider), isNull);
    container.read(themePresetProvider.notifier).select(ThemePreset.ocean);
    container.dispose();
    container = makeContainer();
    expect(container.read(themePresetProvider), ThemePreset.ocean);

    container.read(themePresetProvider.notifier).select(null);
    container.dispose();
    container = makeContainer();
    expect(container.read(themePresetProvider), isNull);
  });
}
