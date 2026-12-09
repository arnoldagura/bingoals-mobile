import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../api/boards_api.dart';
import '../models/models.dart';

/// Activity feed for a specific board
final boardActivityProvider =
    FutureProvider.family<ActivityPage, String>((ref, boardId) async {
  final api = ref.watch(boardsApiProvider);
  return api.getActivity(boardId);
});

/// Members list for a specific board
final boardMembersProvider =
    FutureProvider.family<List<MemberInfo>, String>((ref, boardId) async {
  final api = ref.watch(boardsApiProvider);
  return api.getMembers(boardId);
});

/// Reactions for a specific goal
final goalReactionsProvider =
    FutureProvider.family<List<Reaction>, String>((ref, goalId) async {
  final api = ref.watch(boardsApiProvider);
  return api.getReactions(goalId);
});

/// Comments for a specific goal. Forgotten when the goal is closed: a cleared
/// square keeps its id, so old comments would show on the next goal.
final goalCommentsProvider =
    FutureProvider.autoDispose.family<List<Comment>, String>((ref, goalId) async {
  final api = ref.watch(boardsApiProvider);
  return api.getComments(goalId);
});

/// Approval votes for a specific goal
final goalVotesProvider =
    FutureProvider.autoDispose.family<List<Vote>, String>((ref, goalId) async {
  final api = ref.watch(boardsApiProvider);
  return api.getVotes(goalId);
});

/// Shared member perspectives for a specific goal, forgotten like the comments
final goalPerspectivesProvider = FutureProvider.autoDispose
    .family<List<SharedReflection>, String>((ref, goalId) async {
  final api = ref.watch(boardsApiProvider);
  return api.getPerspectives(goalId);
});
