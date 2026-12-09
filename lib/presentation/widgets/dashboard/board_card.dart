import 'package:flutter/material.dart';

import '../../../core/theme/typography.dart';
import '../../../data/models/models.dart';
import 'mini_board.dart';

enum _BoardAction { rename, setDefault, delete }

/// A board in the list: a small picture of it, its name and how far along it is.
class BoardCard extends StatelessWidget {
  final BoardSummary board;
  final VoidCallback onTap;
  final VoidCallback onRename;
  final VoidCallback onDelete;
  final VoidCallback onSetDefault;

  const BoardCard({
    super.key,
    required this.board,
    required this.onTap,
    required this.onRename,
    required this.onDelete,
    required this.onSetDefault,
  });

  String get _progress => board.goalCount == 0
      ? 'No goals yet'
      : '${board.completedCount} of ${board.goalCount} done';

  String? get _sharing {
    if (!board.isShared) return null;
    return board.memberCount > 1
        ? 'Shared by ${board.memberCount} people'
        : 'Shared, no one has joined yet';
  }

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final detail = AppTypography.bodyMedium.copyWith(
      color: scheme.onSurfaceVariant,
    );
    return Material(
      color: scheme.surface,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(16),
        side: BorderSide(color: scheme.outline),
      ),
      clipBehavior: Clip.antiAlias,
      child: InkWell(
        onTap: onTap,
        child: Padding(
          padding: const EdgeInsets.fromLTRB(16, 16, 4, 16),
          child: Row(
            children: [
              MiniBoard(board: board, size: 84),
              const SizedBox(width: 16),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  spacing: 4,
                  children: [
                    Text(
                      board.title,
                      style: AppTypography.headlineSmall.copyWith(
                        color: scheme.onSurface,
                        height: 1.2,
                      ),
                      maxLines: 2,
                      overflow: TextOverflow.ellipsis,
                    ),
                    Text(_progress, style: detail),
                    if (_sharing case final sharing?)
                      Text(sharing, style: detail),
                  ],
                ),
              ),
              _menu(scheme),
            ],
          ),
        ),
      ),
    );
  }

  Widget _menu(ColorScheme scheme) => PopupMenuButton<_BoardAction>(
    icon: Icon(Icons.more_horiz, color: scheme.onSurfaceVariant),
    tooltip: 'Options for ${board.title}',
    onSelected: (action) => switch (action) {
      _BoardAction.rename => onRename(),
      _BoardAction.setDefault => onSetDefault(),
      _BoardAction.delete => onDelete(),
    },
    itemBuilder: (_) => [
      _item(_BoardAction.rename, Icons.edit_outlined, 'Rename'),
      if (!board.isDefault)
        _item(_BoardAction.setDefault, Icons.star_outline, 'Set as default'),
      _item(
        _BoardAction.delete,
        Icons.delete_outline,
        'Delete board',
        color: scheme.error,
      ),
    ],
  );

  PopupMenuItem<_BoardAction> _item(
    _BoardAction action,
    IconData icon,
    String label, {
    Color? color,
  }) => PopupMenuItem(
    value: action,
    child: Row(
      spacing: 12,
      children: [
        Icon(icon, size: 20, color: color),
        Text(label, style: TextStyle(color: color)),
      ],
    ),
  );
}
