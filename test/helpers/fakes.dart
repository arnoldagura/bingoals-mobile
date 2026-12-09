import 'dart:async';

import 'package:bingoals_mobile/data/api/boards_api.dart';
import 'package:bingoals_mobile/data/models/models.dart';
import 'package:bingoals_mobile/data/providers/auth_provider.dart';
import 'package:dio/dio.dart';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';

/// A 3x3 board with one goal, "Run a 5K", in the first square.
Board makeBoard({
  bool completed = false,
  List<MiniGoal> steps = const [],
  bool requireVotes = false,
  int voteThreshold = 2,
}) {
  final now = DateTime(2026);
  return Board(
    id: 'b1',
    title: 'Test',
    year: 2026,
    gridSize: 3,
    createdAt: now,
    updatedAt: now,
    boardType: requireVotes ? 'shared' : 'personal',
    requireVotes: requireVotes,
    voteThreshold: voteThreshold,
    members: [
      const MemberInfo(id: 'u1', name: 'Ana', role: 'owner'),
      if (requireVotes) const MemberInfo(id: 'u2', name: 'Ben'),
    ],
    goals: [
      Goal(
        id: 'g0',
        position: 0,
        title: 'Run a 5K',
        status: completed ? GoalStatus.completed : GoalStatus.notStarted,
        isCompleted: completed,
        miniGoals: steps,
        commentCount: 2,
        voteCount: 1,
      ),
      for (var i = 1; i < 9; i++) Goal.empty(i),
    ],
  );
}

/// Stands in for the server. Requests wait on [gate] when one is set.
class FakeBoardsApi extends BoardsApi {
  FakeBoardsApi(this.server) : super(Dio());

  Board server;
  Completer<void>? gate;
  bool failWrites = false;
  bool failReads = false;
  int boardReads = 0;
  final completions = <bool>[];

  /// Lines the next completed goal finishes.
  List<String> lines = [];

  @override
  Future<Board> getBoard(String id) async {
    boardReads++;
    if (failReads) throw _error('/board');
    return server;
  }

  Completer<void>? listGate;
  List<BoardSummary> otherBoards = [];

  @override
  Future<List<BoardSummary>> getBoards() async {
    if (failReads) throw _error('/boards');
    final answer = [BoardSummary.fromBoard(server), ...otherBoards];
    await listGate?.future;
    return answer;
  }

  @override
  Future<Map<String, dynamic>> setGoalCompleted(
    String boardId,
    int position,
    bool completed,
  ) async {
    await gate?.future;
    if (failWrites) throw _error('/toggle');
    completions.add(completed);
    _setGoal(position, (g) => g.withCompletion(completed));
    return {'gemsAwarded': 5, 'milestones': completed ? lines : <String>[]};
  }

  Future<void> _write() async {
    await gate?.future;
    if (failWrites) throw _error('/write');
  }

  void _setGoal(int position, Goal Function(Goal) change) =>
      server = server.updateGoal(position, change(server.goals[position]));

  @override
  Future<Board> createBoard({
    required String title,
    int? year,
    int gridSize = 5,
    String? category,
    String boardType = 'personal',
    int maxMembers = 5,
  }) async {
    await _write();
    return server = Board.empty(id: 'b1', title: title, gridSize: gridSize);
  }

  @override
  Future<void> updateGoal(
    String boardId,
    int position, {
    String? title,
    String? description,
    String? imageUrl,
    bool? isCompleted,
  }) async {
    await _write();
    _setGoal(position, (g) => g.copyWith(title: title));
  }

  @override
  Future<MiniGoal> toggleMiniGoal(
    String boardId,
    int position,
    String miniGoalId,
  ) async {
    await _write();
    _setGoal(
      position,
      (g) => g.withMilestone(
        miniGoalId,
        (m) => m.copyWith(isComplete: !m.isComplete),
      ),
    );
    return server.goals[position].miniGoals.firstWhere(
      (m) => m.id == miniGoalId,
    );
  }

  @override
  Future<Reflection> upsertReflection(
    String boardId,
    int position, {
    String? obstacles,
    String? victories,
    String? notes,
    String? reflectionAnswer,
  }) async {
    await _write();
    final entry = Reflection(id: 'r1', goalId: 'g$position', notes: notes);
    _setGoal(position, (g) => g.copyWith(reflection: entry));
    return entry;
  }

  @override
  Future<ActivityPage> getActivity(
    String boardId, {
    int page = 1,
    int limit = 20,
  }) async =>
      const ActivityPage(activities: [], total: 0, page: 1, limit: 20);

  @override
  Future<String> joinBoard(String inviteCode) async {
    await _write();
    return server.id;
  }

  List<Comment> comments = [];
  List<SharedReflection> perspectives = [];

  @override
  Future<List<Comment>> getComments(String goalId) async => comments;

  @override
  Future<List<SharedReflection>> getPerspectives(String goalId) async =>
      perspectives;

  @override
  Future<List<Vote>> getVotes(String goalId) async => [];

  DioException _error(String path) => DioException(
    requestOptions: RequestOptions(path: path),
    type: DioExceptionType.connectionError,
  );
}

class FakeAuth extends AuthNotifier {
  FakeAuth(super.ref) {
    state = AuthState(
      user: User.fromJson(const {
        'id': 'u1',
        'email': 'ana@example.com',
        'createdAt': '2026-01-01T00:00:00Z',
        'updatedAt': '2026-01-01T00:00:00Z',
      }),
    );
  }

  @override
  Future<void> tryRestoreSession() async {}

  @override
  Future<void> refreshUser() async {}
}

/// Secure storage that lives in memory.
void useFakeSecureStorage([Map<String, String> values = const {}]) =>
    FlutterSecureStorage.setMockInitialValues({...values});
