import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../data/models/models.dart';
import '../../../data/providers/boards_provider.dart';
import '../../widgets/common/feedback.dart';
import '../../widgets/common/styled_bottom_sheet.dart';

enum _Option { rename, approvals, makeDefault, delete }

class BoardMenu extends ConsumerWidget {
  final Board board;
  final bool isOwner;

  const BoardMenu({super.key, required this.board, required this.isOwner});

  Future<void> _select(
    BuildContext context,
    WidgetRef ref,
    _Option option,
  ) async {
    final actions = ref.read(boardActionsProvider);
    switch (option) {
      case _Option.rename:
        final title = await showStyledBottomSheet<String>(
          context: context,
          builder: (_) => RenameSheet(title: board.title),
        );
        if (title == null || title == board.title || !context.mounted) return;
        await tryAction(context, () => actions.renameBoard(board.id, title));
      case _Option.approvals:
        final settings = await showStyledBottomSheet<(bool, int)>(
          context: context,
          builder: (_) => _ApprovalSettings(board: board),
        );
        if (settings == null || !context.mounted) return;
        await tryAction(
          context,
          () => actions.updateBoardVoteSettings(
            board.id,
            settings.$1,
            settings.$2,
          ),
        );
      case _Option.makeDefault:
        final ok = await tryAction(
          context,
          () => actions.setDefaultBoard(board.id),
        );
        if (ok && context.mounted) {
          showMessage(context, 'This is now your default board');
        }
      case _Option.delete:
        final sure = await confirm(
          context,
          title: 'Delete "${board.title}"?',
          message:
              "Its goals, notes and photos are deleted too. This can't be "
              'undone.',
          action: 'Delete board',
        );
        if (!sure || !context.mounted) return;
        final ok = await tryAction(context, () => actions.deleteBoard(board.id));
        if (ok && context.mounted) context.go('/');
    }
  }

  PopupMenuItem<_Option> _item(
    _Option option,
    IconData icon,
    String label, {
    Color? color,
  }) => PopupMenuItem(
    value: option,
    child: Row(
      spacing: 12,
      children: [
        Icon(icon, size: 20, color: color),
        Text(label, style: TextStyle(color: color)),
      ],
    ),
  );

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    if (!isOwner) return const SizedBox.shrink();
    return PopupMenuButton<_Option>(
      tooltip: 'Board options',
      onSelected: (option) => _select(context, ref, option),
      itemBuilder: (context) => [
        _item(_Option.rename, Icons.edit_outlined, 'Rename'),
        if (board.isShared && board.members.length > 1)
          _item(_Option.approvals, Icons.how_to_vote_outlined, 'Approvals'),
        if (!board.isDefault)
          _item(_Option.makeDefault, Icons.star_outline, 'Make default'),
        _item(
          _Option.delete,
          Icons.delete_outline,
          'Delete board',
          color: Theme.of(context).colorScheme.error,
        ),
      ],
    );
  }
}

/// Closes with the new name.
class RenameSheet extends StatefulWidget {
  final String title;

  const RenameSheet({super.key, required this.title});

  @override
  State<RenameSheet> createState() => _RenameSheetState();
}

class _RenameSheetState extends State<RenameSheet> {
  late final _controller = TextEditingController(text: widget.title);

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  void _submit() {
    final title = _controller.text.trim();
    if (title.isNotEmpty) Navigator.pop(context, title);
  }

  @override
  Widget build(BuildContext context) => StyledBottomSheetContent(
    title: 'Rename board',
    showClose: true,
    child: Column(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.stretch,
      spacing: 16,
      children: [
        TextField(
          controller: _controller,
          autofocus: true,
          maxLength: 100,
          textCapitalization: TextCapitalization.sentences,
          decoration: const InputDecoration(labelText: 'Board name'),
          onSubmitted: (_) => _submit(),
        ),
        ListenableBuilder(
          listenable: _controller,
          builder: (_, _) => ElevatedButton(
            onPressed: _controller.text.trim().isEmpty ? null : _submit,
            child: const Text('Rename'),
          ),
        ),
      ],
    ),
  );
}

/// Closes with (required, how many).
class _ApprovalSettings extends StatefulWidget {
  final Board board;

  const _ApprovalSettings({required this.board});

  @override
  State<_ApprovalSettings> createState() => _ApprovalSettingsState();
}

class _ApprovalSettingsState extends State<_ApprovalSettings> {
  late bool _required = widget.board.requireVotes;
  late int _count = widget.board.voteThreshold.clamp(1, _max);

  int get _max => widget.board.members.length.clamp(2, 10);

  @override
  Widget build(BuildContext context) => StyledBottomSheetContent(
    title: 'Approvals',
    showClose: true,
    child: Column(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        SwitchListTile(
          contentPadding: EdgeInsets.zero,
          title: const Text('Members approve goals'),
          subtitle: const Text('A goal needs approval before it is completed'),
          value: _required,
          onChanged: (value) => setState(() => _required = value),
        ),
        if (_required) ...[
          const SizedBox(height: 12),
          Text('Approvals needed: $_count of ${widget.board.members.length}'),
          Slider(
            value: _count.toDouble(),
            min: 1,
            max: _max.toDouble(),
            divisions: _max - 1,
            label: '$_count',
            onChanged: (value) => setState(() => _count = value.round()),
          ),
        ],
        const SizedBox(height: 16),
        ElevatedButton(
          onPressed: () => Navigator.pop(context, (_required, _count)),
          child: const Text('Save'),
        ),
      ],
    ),
  );
}
