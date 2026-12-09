import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../data/models/models.dart';
import '../../../data/providers/boards_provider.dart';
import '../../widgets/common/photo.dart';
import 'goal_section.dart';
import 'goal_sheet.dart';

class GoalPhotos extends ConsumerStatefulWidget {
  final String boardId;
  final Goal goal;
  final RunChange run;

  const GoalPhotos({
    super.key,
    required this.boardId,
    required this.goal,
    required this.run,
  });

  @override
  ConsumerState<GoalPhotos> createState() => _GoalPhotosState();
}

class _GoalPhotosState extends ConsumerState<GoalPhotos> {
  static const _size = 96.0;
  bool _uploading = false;

  BoardActions get _actions => ref.read(boardActionsProvider);
  int get _position => widget.goal.position;

  Future<void> _add() async {
    final photo = await pickPhoto(context);
    if (photo == null || !mounted) return;
    setState(() => _uploading = true);
    await widget.run(
      () => _actions.addGoalMemory(widget.boardId, _position, photo.path),
    );
    if (mounted) setState(() => _uploading = false);
  }

  Future<void> _open(GoalMemory photo) async {
    final action = await showModalBottomSheet<_PhotoAction>(
      context: context,
      builder: (_) => _PhotoMenu(photo: photo),
    );
    if (action == null || !mounted) return;
    final id = widget.boardId;
    switch (action) {
      case _PhotoAction.useOnBoard:
        await widget.run(
          () => _actions.setGoalBoardImage(id, _position, photo.id),
        );
      case _PhotoAction.caption:
        final caption = await showDialog<String>(
          context: context,
          builder: (_) => _CaptionDialog(caption: photo.label),
        );
        if (caption == null) return;
        await widget.run(
          () => _actions.updateGoalMemoryLabel(id, _position, photo.id, caption),
        );
      case _PhotoAction.delete:
        await widget.run(
          () => _actions.deleteGoalMemory(id, _position, photo.id),
        );
    }
  }

  @override
  Widget build(BuildContext context) => GoalSection(
    title: 'Photos',
    children: [
      SizedBox(
        height: _size,
        child: ListView(
          scrollDirection: Axis.horizontal,
          children: [
            _addButton(context),
            for (final photo in widget.goal.memories) _thumbnail(photo),
          ],
        ),
      ),
    ],
  );

  Widget _addButton(BuildContext context) => SizedBox.square(
    dimension: _size,
    child: OutlinedButton(
      onPressed: _uploading ? null : _add,
      style: OutlinedButton.styleFrom(
        padding: EdgeInsets.zero,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10)),
      ),
      child: _uploading
          ? const SizedBox.square(
              dimension: 22,
              child: CircularProgressIndicator(strokeWidth: 2),
            )
          : const Icon(
              Icons.add_a_photo_outlined,
              semanticLabel: 'Add a photo',
            ),
    ),
  );

  Widget _thumbnail(GoalMemory photo) => Padding(
    padding: const EdgeInsets.only(left: 8),
    child: Semantics(
      button: true,
      label: photo.label.isEmpty ? 'Photo' : 'Photo, ${photo.label}',
      child: Material(
        borderRadius: BorderRadius.circular(10),
        clipBehavior: Clip.antiAlias,
        child: SizedBox.square(
          dimension: _size,
          child: Stack(
            fit: StackFit.expand,
            children: [
              NetworkPhoto(photo.imageUrl),
              if (photo.isBoardImage)
                const Align(
                  alignment: Alignment.topRight,
                  child: Padding(
                    padding: EdgeInsets.all(6),
                    child: Icon(
                      Icons.grid_view_rounded,
                      size: 16,
                      color: Colors.white,
                      shadows: [Shadow(blurRadius: 6)],
                      semanticLabel: 'shown on the board',
                    ),
                  ),
                ),
              Material(
                type: MaterialType.transparency,
                child: InkWell(onTap: () => _open(photo)),
              ),
            ],
          ),
        ),
      ),
    ),
  );
}

enum _PhotoAction { useOnBoard, caption, delete }

class _PhotoMenu extends StatelessWidget {
  final GoalMemory photo;

  const _PhotoMenu({required this.photo});

  @override
  Widget build(BuildContext context) {
    final error = Theme.of(context).colorScheme.error;
    return SafeArea(
      child: SingleChildScrollView(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            SizedBox(
              height: 280,
              width: double.infinity,
              child: NetworkPhoto(photo.imageUrl),
            ),
            if (!photo.isBoardImage)
              ListTile(
                leading: const Icon(Icons.grid_view_rounded),
                title: const Text('Show on the board'),
                onTap: () => Navigator.pop(context, _PhotoAction.useOnBoard),
              ),
            ListTile(
              leading: const Icon(Icons.edit_outlined),
              title: Text(
                photo.label.isEmpty ? 'Add a caption' : 'Edit caption',
              ),
              subtitle: photo.label.isEmpty ? null : Text(photo.label),
              onTap: () => Navigator.pop(context, _PhotoAction.caption),
            ),
            ListTile(
              leading: Icon(Icons.delete_outline, color: error),
              title: Text('Delete photo', style: TextStyle(color: error)),
              onTap: () => Navigator.pop(context, _PhotoAction.delete),
            ),
          ],
        ),
      ),
    );
  }
}

class _CaptionDialog extends StatefulWidget {
  final String caption;

  const _CaptionDialog({required this.caption});

  @override
  State<_CaptionDialog> createState() => _CaptionDialogState();
}

class _CaptionDialogState extends State<_CaptionDialog> {
  late final _controller = TextEditingController(text: widget.caption);

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  void _save() => Navigator.pop(context, _controller.text.trim());

  @override
  Widget build(BuildContext context) => AlertDialog(
    title: const Text('Caption'),
    content: TextField(
      controller: _controller,
      autofocus: true,
      maxLength: 100,
      textCapitalization: TextCapitalization.sentences,
      onSubmitted: (_) => _save(),
    ),
    actions: [
      TextButton(
        onPressed: () => Navigator.pop(context),
        child: const Text('Cancel'),
      ),
      TextButton(onPressed: _save, child: const Text('Save')),
    ],
  );
}
