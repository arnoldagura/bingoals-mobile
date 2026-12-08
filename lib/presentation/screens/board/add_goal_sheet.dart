import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/constants/goal_suggestions.dart';
import '../../../core/theme/typography.dart';
import '../../../data/models/models.dart';
import '../../../data/providers/boards_provider.dart';
import '../../widgets/common/feedback.dart';
import '../../widgets/common/styled_bottom_sheet.dart';

/// Write a goal for an empty square, or pick an idea.
class AddGoalSheet extends ConsumerStatefulWidget {
  final String boardId;
  final int position;

  const AddGoalSheet({
    super.key,
    required this.boardId,
    required this.position,
  });

  @override
  ConsumerState<AddGoalSheet> createState() => _AddGoalSheetState();
}

class _AddGoalSheetState extends ConsumerState<AddGoalSheet> {
  final _controller = TextEditingController();
  final _focus = FocusNode();
  late int _position = widget.position;
  String? _error;

  @override
  void dispose() {
    _controller.dispose();
    _focus.dispose();
    super.dispose();
  }

  Board? get _board => ref.read(boardDetailProvider(widget.boardId)).valueOrNull;

  Future<void> _add({required bool another}) async {
    final title = _controller.text.trim();
    if (title.isEmpty) return;
    final screen = Navigator.of(context).context;
    final saving = ref
        .read(boardActionsProvider)
        .updateGoalTitle(widget.boardId, _position, title);

    // The goal is already on the board, so carry on while it saves.
    final next = another
        ? _board?.goals.where((g) => g.isEmpty).firstOrNull?.position
        : null;
    if (next == null) {
      Navigator.pop(context);
    } else {
      setState(() {
        _position = next;
        _error = null;
      });
      _controller.clear();
      _focus.requestFocus();
    }

    try {
      await saving;
    } catch (e) {
      if (mounted && next != null) {
        setState(() => _error = '"$title" was not saved. ${errorMessage(e)}');
      } else if (screen.mounted) {
        showError(screen, e);
      }
    }
  }

  void _use(String idea) {
    _controller.value = TextEditingValue(
      text: idea,
      selection: TextSelection.collapsed(offset: idea.length),
    );
  }

  @override
  Widget build(BuildContext context) {
    final board = ref.watch(boardDetailProvider(widget.boardId)).valueOrNull;
    final used = board?.goals.map((g) => g.title?.toLowerCase()).toSet() ?? {};
    final ideas = goalSuggestions(
      board?.category,
    ).where((idea) => !used.contains(idea.toLowerCase())).take(8).toList();
    final hasMoreSquares =
        (board?.goals.where((g) => g.isEmpty).length ?? 0) > 1;

    return StyledBottomSheetContent(
      title: 'Add a goal',
      showClose: true,
      padding: const EdgeInsets.fromLTRB(24, 12, 24, 24),
      child: SingleChildScrollView(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          spacing: 16,
          children: [
            TextField(
              controller: _controller,
              focusNode: _focus,
              autofocus: true,
              maxLength: 100,
              textCapitalization: TextCapitalization.sentences,
              textInputAction: TextInputAction.done,
              decoration: InputDecoration(
                labelText: 'What do you want to do?',
                counterText: '',
                errorText: _error,
                errorMaxLines: 3,
              ),
              onSubmitted: (_) => _add(another: false),
            ),
            if (ideas.isNotEmpty) _Ideas(ideas: ideas, onPick: _use),
            ListenableBuilder(
              listenable: _controller,
              builder: (context, _) {
                final ready = _controller.text.trim().isNotEmpty;
                return Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  spacing: 4,
                  children: [
                    ElevatedButton(
                      onPressed: ready ? () => _add(another: false) : null,
                      child: const Text('Add goal'),
                    ),
                    if (hasMoreSquares)
                      TextButton(
                        onPressed: ready ? () => _add(another: true) : null,
                        child: const Text('Add and write another'),
                      ),
                  ],
                );
              },
            ),
          ],
        ),
      ),
    );
  }
}

class _Ideas extends StatelessWidget {
  final List<String> ideas;
  final ValueChanged<String> onPick;

  const _Ideas({required this.ideas, required this.onPick});

  @override
  Widget build(BuildContext context) => Column(
    crossAxisAlignment: CrossAxisAlignment.start,
    spacing: 8,
    children: [
      Text(
        'Or start from an idea',
        style: AppTypography.bodySmall.copyWith(
          color: Theme.of(context).colorScheme.onSurfaceVariant,
        ),
      ),
      Wrap(
        spacing: 8,
        children: [
          for (final idea in ideas)
            ActionChip(
              label: Text(idea),
              labelStyle: AppTypography.bodyMedium.copyWith(
                color: Theme.of(context).colorScheme.onSurface,
              ),
              onPressed: () => onPick(idea),
            ),
        ],
      ),
    ],
  );
}
