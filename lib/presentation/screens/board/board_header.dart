import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../core/theme/theme_presets.dart';
import '../../../core/theme/typography.dart';
import '../../../data/models/models.dart';
import '../../../data/providers/auth_provider.dart';
import '../../widgets/common/user_avatar.dart';
import 'board_member_sheets.dart';
import 'board_option_sheets.dart';

enum BoardView { grid, vision }

class BoardHeader extends ConsumerWidget {
  final Board board;
  final BoardView view;
  final ValueChanged<BoardView> onViewChanged;

  const BoardHeader({
    super.key,
    required this.board,
    required this.view,
    required this.onViewChanged,
  });

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final scheme = Theme.of(context).colorScheme;
    final userId = ref.watch(authProvider.select((auth) => auth.user?.id));
    final isOwner =
        !board.isShared ||
        board.members.any((m) => m.isOwner && m.id == userId);

    return Padding(
      padding: const EdgeInsets.fromLTRB(4, 4, 4, 8),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              IconButton(
                onPressed: () =>
                    context.canPop() ? context.pop() : context.go('/'),
                icon: const Icon(Icons.arrow_back),
                tooltip: 'Back',
              ),
              const Spacer(),
              if (board.isShared)
                _Members(
                  members: board.members,
                  onTap: () => showMembersSheet(context, board.id),
                ),
              BoardMenu(board: board, isOwner: isOwner),
            ],
          ),
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 16),
            child: Text(
              board.title,
              style: AppTypography.headlineLarge.copyWith(
                color: scheme.onSurface,
                height: 1.2,
              ),
              maxLines: 2,
              overflow: TextOverflow.ellipsis,
            ),
          ),
          const SizedBox(height: 8),
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 16),
            child: Row(
              children: [
                Expanded(child: _Progress(board: board)),
                const SizedBox(width: 16),
                _ViewSwitch(view: view, onChanged: onViewChanged),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

class _Progress extends StatelessWidget {
  final Board board;

  const _Progress({required this.board});

  @override
  Widget build(BuildContext context) {
    final colors = BoardColors.of(context);
    if (board.goalCount == 0) {
      return Text(
        'No goals yet',
        style: AppTypography.bodyMedium.copyWith(color: colors.muted),
      );
    }
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      spacing: 6,
      children: [
        Text(
          '${board.completedCount} of ${board.goalCount} done',
          style: AppTypography.bodyMedium.copyWith(color: colors.muted),
        ),
        ExcludeSemantics(
          child: LinearProgressIndicator(
            value: board.completedCount / board.goalCount,
            minHeight: 6,
            borderRadius: BorderRadius.circular(3),
            color: colors.ink,
            backgroundColor: colors.border,
          ),
        ),
      ],
    );
  }
}

class _ViewSwitch extends StatelessWidget {
  final BoardView view;
  final ValueChanged<BoardView> onChanged;

  const _ViewSwitch({required this.view, required this.onChanged});

  @override
  Widget build(BuildContext context) => SegmentedButton<BoardView>(
    showSelectedIcon: false,
    segments: const [
      ButtonSegment(
        value: BoardView.grid,
        icon: Icon(Icons.grid_view_rounded, size: 18),
        tooltip: 'Board',
      ),
      ButtonSegment(
        value: BoardView.vision,
        icon: Icon(Icons.photo_library_outlined, size: 18),
        tooltip: 'Vision board',
      ),
    ],
    selected: {view},
    onSelectionChanged: (selection) => onChanged(selection.first),
  );
}

class _Members extends StatelessWidget {
  final List<MemberInfo> members;
  final VoidCallback onTap;

  const _Members({required this.members, required this.onTap});

  static const _shown = 3;

  @override
  Widget build(BuildContext context) {
    final shown = members.take(_shown).toList();
    return Semantics(
      button: true,
      label: 'Members, ${members.length}',
      excludeSemantics: true,
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(24),
        child: Container(
          height: 48,
          padding: const EdgeInsets.symmetric(horizontal: 8),
          child: Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              for (final member in shown)
                Align(
                  widthFactor: 0.75,
                  child: UserAvatar(
                    imageUrl: member.avatarUrl.isEmpty
                        ? null
                        : member.avatarUrl,
                    initials: member.initials,
                    radius: 14,
                  ),
                ),
              if (members.length > _shown)
                Padding(
                  padding: const EdgeInsets.only(left: 8),
                  child: Text('+${members.length - _shown}'),
                ),
            ],
          ),
        ),
      ),
    );
  }
}
