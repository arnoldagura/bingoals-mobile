import 'dart:async';

import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../api/boards_api.dart';
import '../cache/local_cache.dart';
import '../models/models.dart';
import 'auth_provider.dart';
import 'board_notifier.dart';
import 'shared_board_providers.dart';

export 'board_notifier.dart';

final galleryProvider = FutureProvider<List<GalleryItem>>((ref) async {
  final userId = ref.watch(authProvider.select((auth) => auth.user?.id));
  if (userId == null) return [];
  final api = ref.watch(boardsApiProvider);
  final raw = await api.getGallery();
  return raw.map(GalleryItem.fromJson).toList();
});

final dashboardStatsProvider = Provider<DashboardStats>((ref) {
  final summariesAsync = ref.watch(boardSummariesProvider);
  final authState = ref.watch(authProvider);
  return summariesAsync.when(
    data: (summaries) {
      final totalGoals = summaries.fold<int>(0, (sum, b) => sum + b.goalCount);
      final completedGoals = summaries.fold<int>(
        0,
        (sum, b) => sum + b.completedCount,
      );
      return DashboardStats(
        totalGoals: totalGoals,
        completedGoals: completedGoals,
        overallProgress: totalGoals > 0
            ? ((completedGoals / totalGoals) * 100).round()
            : 0,
        totalGems: authState.user?.totalGems ?? 0,
        dailyStreak: authState.user?.dailyStreak ?? 0,
        level: authState.user?.level ?? 'bronze',
        activeBoards: summaries.length,
        year: DateTime.now().year,
      );
    },
    loading: () => DashboardStats.empty(),
    error: (_, _) => DashboardStats.empty(),
  );
});

final boardActionsProvider = Provider<BoardActions>((ref) {
  return BoardActions(ref);
});

class BoardActions {
  final Ref _ref;

  BoardActions(this._ref);

  BoardsApi get _api => _ref.read(boardsApiProvider);

  BoardNotifier _board(String id) =>
      _ref.read(boardDetailProvider(id).notifier);

  void _refreshList() =>
      unawaited(_ref.read(boardSummariesProvider.notifier).refresh());

  /// Shows a change to one goal at once, then sends it.
  Future<T> _changeGoal<T>(
    String boardId,
    int position,
    Goal Function(Goal goal, Board board) apply,
    Future<T> Function() send,
  ) => _board(boardId).change(
    (board) => board.updateGoal(position, apply(board.goals[position], board)),
    send,
  );

  Future<T> _changeMilestones<T>(
    String boardId,
    int position,
    List<MiniGoal> Function(List<MiniGoal>) apply,
    Future<T> Function() send,
  ) => _changeGoal(
    boardId,
    position,
    (goal, board) => goal.withMilestones(
      apply(goal.miniGoals),
      canComplete: board.approvalsNeeded(goal) == 0,
    ),
    send,
  );

  // --- Boards ---

  Future<Board> createBoard(
    String title, {
    int gridSize = 5,
    String? category,
    String boardType = 'personal',
    int maxMembers = 5,
  }) async {
    final board = await _api.createBoard(
      title: title,
      gridSize: gridSize,
      category: category,
      boardType: boardType,
      maxMembers: maxMembers,
    );
    _refreshList();
    return board;
  }

  Future<void> deleteBoard(String boardId) async {
    await _api.deleteBoard(boardId);
    await _forget(boardId);
  }

  Future<void> _forget(String boardId) async {
    await _ref.read(localCacheProvider).removeBoard(boardId);
    _refreshList();
  }

  Future<void> renameBoard(String boardId, String newTitle) =>
      _board(boardId).change(
        (board) => board.copyWith(title: newTitle),
        () => _api.updateBoard(boardId, title: newTitle),
      );

  Future<void> setDefaultBoard(String boardId) async {
    await _board(boardId).change(
      (board) => board.copyWith(isDefault: true),
      () => _api.updateBoard(boardId, isDefault: true),
    );
    _refreshList(); // the previous default changes too
  }

  /// Update vote settings for a board (owner only).
  Future<void> updateBoardVoteSettings(
    String boardId,
    bool requireVotes,
    int voteThreshold,
  ) => _board(boardId).change(
    (board) => board.copyWith(
      requireVotes: requireVotes,
      voteThreshold: voteThreshold,
    ),
    () => _api.updateBoard(
      boardId,
      requireVotes: requireVotes,
      voteThreshold: voteThreshold,
    ),
  );

  // --- Goals ---

  Future<void> updateGoalTitle(String boardId, int position, String title) =>
      _changeGoal(
        boardId,
        position,
        (goal, _) => goal.copyWith(title: title),
        () => _api.updateGoal(boardId, position, title: title),
      );

  Future<void> clearGoal(String boardId, int position) => _changeGoal(
    boardId,
    position,
    (_, _) => Goal.empty(position),
    () => _api.clearGoal(boardId, position),
  );

  /// Returns the server's answer, with any gems and completed lines.
  Future<Map<String, dynamic>> setGoalCompleted(
    String boardId,
    int position,
    bool completed,
  ) async {
    final result = await _changeGoal(
      boardId,
      position,
      (goal, _) => goal.withCompletion(completed),
      () => _api.setGoalCompleted(boardId, position, completed),
    );
    unawaited(_ref.read(authProvider.notifier).refreshUser());
    return result;
  }

  Future<void> updateGoalIcon(
    String boardId,
    int position, {
    String? icon,
    String? imageUrl,
  }) => _changeGoal(
    boardId,
    position,
    (goal, _) => goal.copyWith(icon: icon, imageUrl: imageUrl),
    () => _api.updateGoalIcon(
      boardId,
      position,
      icon: icon,
      imageUrl: imageUrl,
    ),
  );

  /// An empty [mood] clears it.
  Future<void> updateGoalMood(String boardId, int position, String mood) =>
      _changeGoal(
        boardId,
        position,
        (goal, _) => goal.copyWith(mood: mood),
        () => _api.updateGoalMood(boardId, position, mood),
      );

  // --- Milestones ---

  Future<void> createMiniGoal(
    String boardId,
    int position, {
    required String title,
    int? percentage,
  }) {
    final draft = MiniGoal.draft(title: title, percentage: percentage);
    return _changeMilestones(
      boardId,
      position,
      (all) => [...all, draft],
      () => _api.createMiniGoal(
        boardId,
        position,
        title: title,
        percentage: percentage,
      ),
    );
  }

  Future<void> toggleMiniGoal(String boardId, int position, MiniGoal milestone) =>
      _changeMilestones(
        boardId,
        position,
        (all) => _replace(
          all,
          milestone.id,
          (m) => m.copyWith(isComplete: !milestone.isComplete),
        ),
        () => _api.toggleMiniGoal(boardId, position, milestone.id),
      );

  Future<void> updateMiniGoal(
    String boardId,
    int position,
    String miniGoalId, {
    String? title,
    int? percentage,
  }) => _changeMilestones(
    boardId,
    position,
    (all) => _replace(
      all,
      miniGoalId,
      (m) => m.copyWith(title: title, percentage: percentage),
    ),
    () => _api.updateMiniGoal(
      boardId,
      position,
      miniGoalId,
      title: title,
      percentage: percentage,
    ),
  );

  Future<void> deleteMiniGoal(
    String boardId,
    int position,
    String miniGoalId,
  ) => _changeMilestones(
    boardId,
    position,
    (all) => all.where((m) => m.id != miniGoalId).toList(),
    () => _api.deleteMiniGoal(boardId, position, miniGoalId),
  );

  Future<void> updateMilestoneImage(
    String boardId,
    int position,
    String miniGoalId,
    String imageUrl,
  ) async {
    await _changeGoal(
      boardId,
      position,
      (goal, _) => goal.copyWith(
        miniGoals: _replace(
          goal.miniGoals,
          miniGoalId,
          (m) => m.copyWith(imageUrl: imageUrl),
        ),
      ),
      () => _api.updateMilestoneImage(boardId, position, miniGoalId, imageUrl),
    );
    _ref.invalidate(galleryProvider);
  }

  List<MiniGoal> _replace(
    List<MiniGoal> all,
    String id,
    MiniGoal Function(MiniGoal) change,
  ) => [for (final m in all) m.id == id ? change(m) : m];

  // --- Journal and photos ---

  Future<void> upsertReflection(
    String boardId,
    int position, {
    String? obstacles,
    String? victories,
    String? notes,
    String? reflectionAnswer,
  }) => _changeGoal(
    boardId,
    position,
    (goal, _) => goal.copyWith(
      reflection: (goal.reflection ?? Reflection(id: '', goalId: goal.id))
          .copyWith(
            obstacles: obstacles,
            victories: victories,
            notes: notes,
            reflectionAnswer: reflectionAnswer,
          ),
    ),
    () => _api.upsertReflection(
      boardId,
      position,
      obstacles: obstacles,
      victories: victories,
      notes: notes,
      reflectionAnswer: reflectionAnswer,
    ),
  );

  Future<String> uploadImage(String filePath) => _api.uploadImage(filePath);

  Future<String> uploadGoalImage(
    String boardId,
    int position,
    String filePath,
  ) async {
    final url = await _api.uploadImage(filePath);
    await updateGoalIcon(boardId, position, imageUrl: url);
    _ref.invalidate(galleryProvider);
    return url;
  }

  Future<void> addGoalMemory(
    String boardId,
    int position,
    String filePath, {
    String label = '',
  }) async {
    final url = await _api.uploadImage(filePath);
    await _api.createGoalMemory(boardId, position, url, label: label);
    await _board(boardId).refresh();
    _ref.invalidate(galleryProvider);
  }

  Future<void> _changeMemories(
    String boardId,
    int position,
    List<GoalMemory> Function(List<GoalMemory>) apply,
    Future<void> Function() send,
  ) async {
    await _changeGoal(
      boardId,
      position,
      (goal, _) => goal.copyWith(memories: apply(goal.memories)),
      send,
    );
    _ref.invalidate(galleryProvider);
  }

  Future<void> deleteGoalMemory(
    String boardId,
    int position,
    String memoryId,
  ) => _changeMemories(
    boardId,
    position,
    (all) => all.where((m) => m.id != memoryId).toList(),
    () => _api.deleteGoalMemory(boardId, position, memoryId),
  );

  Future<void> setGoalBoardImage(
    String boardId,
    int position,
    String memoryId,
  ) => _changeMemories(
    boardId,
    position,
    (all) => [
      for (final m in all) m.copyWith(isBoardImage: m.id == memoryId),
    ],
    () => _api.updateGoalMemory(
      boardId,
      position,
      memoryId,
      isBoardImage: true,
    ),
  );

  Future<void> updateGoalMemoryLabel(
    String boardId,
    int position,
    String memoryId,
    String label,
  ) => _changeMemories(
    boardId,
    position,
    (all) => [
      for (final m in all) m.id == memoryId ? m.copyWith(label: label) : m,
    ],
    () => _api.updateGoalMemory(boardId, position, memoryId, label: label),
  );

  // --- Shared board actions ---

  Future<BoardInvite> createInvite(String boardId) async {
    final invite = await _api.createInvite(boardId);
    return invite;
  }

  Future<String> joinBoard(String inviteCode) async {
    final boardId = await _api.joinBoard(inviteCode);
    _refreshList();
    return boardId;
  }

  Future<void> leaveBoard(String boardId) async {
    await _api.leaveBoard(boardId);
    await _forget(boardId);
  }

  Future<void> removeMember(String boardId, String userId) =>
      _board(boardId).change(
        (board) => board.copyWith(
          members: board.members.where((m) => m.id != userId).toList(),
        ),
        () => _api.removeMember(boardId, userId),
      );

  Future<Map<String, dynamic>> addReaction(String goalId, String type) async {
    final result = await _api.addReaction(goalId, type);
    return result;
  }

  Future<Comment> addComment(String goalId, String text) async {
    final comment = await _api.addComment(goalId, text);
    _ref.invalidate(goalCommentsProvider(goalId));
    return comment;
  }

  Future<void> deleteComment(String goalId, String commentId) async {
    await _api.deleteComment(goalId, commentId);
    _ref.invalidate(goalCommentsProvider(goalId));
  }

  /// Adds or withdraws the user's approval of a goal.
  Future<void> toggleVote(String boardId, Goal goal) async {
    final voted = !goal.userVoted;
    await _changeGoal(
      boardId,
      goal.position,
      (g, _) => g.userVoted == voted
          ? g
          : g.copyWith(
              userVoted: voted,
              voteCount: g.voteCount + (voted ? 1 : -1),
            ),
      () => _api.toggleVote(goal.id),
    );
    _ref.invalidate(goalVotesProvider(goal.id));
  }
}

class DashboardStats {
  final int totalGoals;
  final int completedGoals;
  final int overallProgress;
  final int totalGems;
  final int dailyStreak;
  final String level;
  final int activeBoards;
  final int year;

  const DashboardStats({
    required this.totalGoals,
    required this.completedGoals,
    required this.overallProgress,
    required this.totalGems,
    this.dailyStreak = 0,
    this.level = 'bronze',
    required this.activeBoards,
    required this.year,
  });

  factory DashboardStats.empty() {
    return DashboardStats(
      totalGoals: 0,
      completedGoals: 0,
      overallProgress: 0,
      totalGems: 0,
      activeBoards: 0,
      year: DateTime.now().year,
    );
  }
}
