import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../data/api/websocket_service.dart';
import '../../../data/providers/auth_provider.dart';
import '../../../data/providers/boards_provider.dart';
import '../../../data/providers/notifications_provider.dart';
import '../../../data/providers/shared_board_providers.dart';
import '../../widgets/common/feedback.dart';

/// Keeps a shared board up to date with what other members do.
class BoardLiveUpdates extends ConsumerStatefulWidget {
  final String boardId;
  final Widget child;

  const BoardLiveUpdates({
    super.key,
    required this.boardId,
    required this.child,
  });

  @override
  ConsumerState<BoardLiveUpdates> createState() => _BoardLiveUpdatesState();
}

class _BoardLiveUpdatesState extends ConsumerState<BoardLiveUpdates> {
  StreamSubscription<BoardEvent>? _events;

  @override
  void initState() {
    super.initState();
    ref.listenManual(boardWebSocketProvider(widget.boardId), (_, socket) {
      _events?.cancel();
      _events = socket.events.listen(_onEvent);
    }, fireImmediately: true);
  }

  @override
  void dispose() {
    _events?.cancel();
    super.dispose();
  }

  void _onEvent(BoardEvent event) {
    if (!mounted) return;
    final id = widget.boardId;
    final data = event.data is Map ? event.data as Map : const {};
    final goalId = data['goalId'] as String?;

    ref.invalidate(notificationsProvider);
    ref.invalidate(boardActivityProvider(id));

    switch (event.type) {
      case 'comment_added' || 'comment_deleted':
        if (goalId != null) ref.invalidate(goalCommentsProvider(goalId));
      case 'vote_updated':
        if (goalId != null) ref.invalidate(goalVotesProvider(goalId));
      case 'member_joined' || 'member_left':
        ref.invalidate(boardMembersProvider(id));
    }
    ref.read(boardDetailProvider(id).notifier).refresh();
    _announce(event, data);
  }

  void _announce(BoardEvent event, Map<dynamic, dynamic> data) {
    if (event.userId == ref.read(authProvider).user?.id) return;
    final name = data['userName'] ?? 'Someone';
    switch (event.type) {
      case 'goal_completed':
        showMessage(
          context,
          '$name completed "${data['goalTitle'] ?? 'a goal'}"',
        );
      case 'member_joined':
        showMessage(context, '$name joined the board');
    }
  }

  @override
  Widget build(BuildContext context) => widget.child;
}
