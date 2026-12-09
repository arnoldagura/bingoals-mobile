import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../data/providers/auth_provider.dart';
import '../../../data/providers/boards_provider.dart';
import '../../../data/providers/shared_board_providers.dart';
import 'goal_section.dart';
import 'goal_sheet.dart';
import 'member_message.dart';

class GoalComments extends ConsumerStatefulWidget {
  final String goalId;
  final RunChange run;

  const GoalComments({super.key, required this.goalId, required this.run});

  @override
  ConsumerState<GoalComments> createState() => _GoalCommentsState();
}

class _GoalCommentsState extends ConsumerState<GoalComments> {
  final _controller = TextEditingController();
  bool _sending = false;

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  Future<void> _send() async {
    final text = _controller.text.trim();
    if (text.isEmpty || _sending) return;
    setState(() => _sending = true);
    final ok = await widget.run(
      () => ref.read(boardActionsProvider).addComment(widget.goalId, text),
    );
    if (!mounted) return;
    setState(() => _sending = false);
    if (ok) _controller.clear();
  }

  @override
  Widget build(BuildContext context) {
    final comments = ref.watch(goalCommentsProvider(widget.goalId));
    final userId = ref.watch(authProvider.select((auth) => auth.user?.id));

    return GoalSection(
      title: 'Comments',
      children: [
        ...comments.when(
          skipLoadingOnReload: true,
          loading: () => const [LinearProgressIndicator()],
          error: (_, _) => [
            TextButton(
              onPressed: () =>
                  ref.invalidate(goalCommentsProvider(widget.goalId)),
              child: const Text("Comments didn't load. Try again"),
            ),
          ],
          data: (list) => [
            for (final comment in list)
              MemberMessage(
                user: comment.user,
                text: comment.text,
                date: comment.createdAt,
                onDelete: comment.userId != userId
                    ? null
                    : () => widget.run(
                        () => ref
                            .read(boardActionsProvider)
                            .deleteComment(widget.goalId, comment.id),
                      ),
              ),
          ],
        ),
        const SizedBox(height: 8),
        TextField(
          controller: _controller,
          minLines: 1,
          maxLines: 4,
          maxLength: 500,
          textCapitalization: TextCapitalization.sentences,
          decoration: InputDecoration(
            hintText: 'Write a comment',
            counterText: '',
            suffixIcon: IconButton(
              onPressed: _sending ? null : _send,
              icon: const Icon(Icons.send),
              tooltip: 'Send',
            ),
          ),
        ),
      ],
    );
  }
}
