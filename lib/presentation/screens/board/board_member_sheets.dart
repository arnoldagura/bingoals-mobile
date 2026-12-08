import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../core/theme/typography.dart';
import '../../../core/utils/time_ago.dart';
import '../../../data/models/models.dart';
import '../../../data/providers/auth_provider.dart';
import '../../../data/providers/boards_provider.dart';
import '../../../data/providers/shared_board_providers.dart';
import '../../widgets/common/feedback.dart';
import '../../widgets/common/styled_bottom_sheet.dart';
import '../../widgets/common/user_avatar.dart';
import 'activity_text.dart';

/// [screen] is the board screen's context: it outlives the sheet, so messages
/// and navigation still work after the sheet has closed.
void showMembersSheet(BuildContext screen, String boardId) =>
    showStyledBottomSheet<void>(
      context: screen,
      builder: (_) => _MembersSheet(screen: screen, boardId: boardId),
    );

class _MembersSheet extends ConsumerWidget {
  final BuildContext screen;
  final String boardId;

  const _MembersSheet({required this.screen, required this.boardId});

  Future<void> _remove(WidgetRef ref, MemberInfo member) async {
    final actions = ref.read(boardActionsProvider);
    final sure = await confirm(
      screen,
      title: 'Remove ${member.displayLabel}?',
      message: "They won't see this board any more.",
      action: 'Remove',
    );
    if (!sure || !screen.mounted) return;
    await tryAction(screen, () => actions.removeMember(boardId, member.id));
  }

  Future<void> _leave(BuildContext sheet, WidgetRef ref) async {
    final actions = ref.read(boardActionsProvider);
    Navigator.pop(sheet);
    final sure = await confirm(
      screen,
      title: 'Leave this board?',
      message: 'You need a new invite code to come back.',
      action: 'Leave',
    );
    if (!sure || !screen.mounted) return;
    final left = await tryAction(screen, () => actions.leaveBoard(boardId));
    if (left && screen.mounted) screen.go('/');
  }

  void _open(BuildContext sheet, Widget next) {
    Navigator.pop(sheet);
    showStyledBottomSheet<void>(context: screen, builder: (_) => next);
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final members =
        ref.watch(boardDetailProvider(boardId)).valueOrNull?.members ??
        const <MemberInfo>[];
    final userId = ref.watch(authProvider.select((auth) => auth.user?.id));
    final isOwner = members.any((m) => m.isOwner && m.id == userId);
    final error = Theme.of(context).colorScheme.error;

    return StyledBottomSheetContent(
      title: 'Members',
      showClose: true,
      padding: const EdgeInsets.fromLTRB(8, 8, 8, 16),
      child: ListView(
        shrinkWrap: true,
        children: [
          for (final member in members)
            ListTile(
              leading: UserAvatar(
                imageUrl: member.avatarUrl.isEmpty ? null : member.avatarUrl,
                initials: member.initials,
                radius: 20,
              ),
              title: Text(
                member.id == userId
                    ? '${member.displayLabel} (you)'
                    : member.displayLabel,
              ),
              subtitle: member.isOwner ? const Text('Owner') : null,
              trailing: isOwner && !member.isOwner
                  ? IconButton(
                      icon: Icon(Icons.person_remove_outlined, color: error),
                      tooltip: 'Remove ${member.displayLabel}',
                      onPressed: () => _remove(ref, member),
                    )
                  : null,
            ),
          const Divider(),
          if (isOwner)
            ListTile(
              leading: const Icon(Icons.person_add_outlined),
              title: const Text('Invite someone'),
              onTap: () => _open(context, _InviteSheet(boardId: boardId)),
            ),
          ListTile(
            leading: const Icon(Icons.history),
            title: const Text('Activity'),
            onTap: () => _open(context, _ActivitySheet(boardId: boardId)),
          ),
          if (!isOwner && members.isNotEmpty)
            ListTile(
              leading: Icon(Icons.logout, color: error),
              title: Text('Leave board', style: TextStyle(color: error)),
              onTap: () => _leave(context, ref),
            ),
        ],
      ),
    );
  }
}

class _InviteSheet extends ConsumerStatefulWidget {
  final String boardId;

  const _InviteSheet({required this.boardId});

  @override
  ConsumerState<_InviteSheet> createState() => _InviteSheetState();
}

class _InviteSheetState extends ConsumerState<_InviteSheet> {
  late Future<BoardInvite> _invite = _create();
  bool _copied = false;

  Future<BoardInvite> _create() =>
      ref.read(boardActionsProvider).createInvite(widget.boardId);

  Future<void> _copy(String code) async {
    await Clipboard.setData(ClipboardData(text: code));
    if (mounted) setState(() => _copied = true);
  }

  @override
  Widget build(BuildContext context) => StyledBottomSheetContent(
    title: 'Invite someone',
    showClose: true,
    child: FutureBuilder(
      future: _invite,
      builder: (context, snapshot) {
        if (snapshot.hasError) {
          return _SheetError(
            message: errorMessage(snapshot.error!),
            onRetry: () => setState(() => _invite = _create()),
          );
        }
        final code = snapshot.data?.inviteCode;
        if (code == null || snapshot.connectionState != ConnectionState.done) {
          return const _SheetLoading();
        }
        return Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          spacing: 16,
          children: [
            const Text(
              'Send them this code. They enter it under Join on their boards '
              'screen.',
            ),
            SelectableText(
              code,
              style: AppTypography.displaySmall.copyWith(
                color: Theme.of(context).colorScheme.onSurface,
                letterSpacing: 3,
              ),
              textAlign: TextAlign.center,
            ),
            ElevatedButton.icon(
              onPressed: () => _copy(code),
              icon: Icon(_copied ? Icons.check : Icons.copy, size: 18),
              label: Text(_copied ? 'Copied' : 'Copy code'),
            ),
          ],
        );
      },
    ),
  );
}

class _ActivitySheet extends ConsumerWidget {
  final String boardId;

  const _ActivitySheet({required this.boardId});

  @override
  Widget build(BuildContext context, WidgetRef ref) => StyledBottomSheetContent(
    title: 'Activity',
    showClose: true,
    padding: const EdgeInsets.fromLTRB(8, 8, 8, 16),
    child: ref
        .watch(boardActivityProvider(boardId))
        .when(
          loading: () => const _SheetLoading(),
          error: (e, _) => _SheetError(
            message: errorMessage(e),
            onRetry: () => ref.invalidate(boardActivityProvider(boardId)),
          ),
          data: (page) => page.activities.isEmpty
              ? const Padding(
                  padding: EdgeInsets.all(24),
                  child: Text('Nothing yet. Completed goals show up here.'),
                )
              : ListView(
                  shrinkWrap: true,
                  children: [
                    for (final activity in page.activities)
                      ListTile(
                        title: Text(describeActivity(activity)),
                        subtitle: Text(timeAgo(activity.createdAt)),
                      ),
                  ],
                ),
        ),
  );
}

class _SheetLoading extends StatelessWidget {
  const _SheetLoading();

  @override
  Widget build(BuildContext context) => const SizedBox(
    height: 120,
    child: Center(child: CircularProgressIndicator()),
  );
}

class _SheetError extends StatelessWidget {
  final String message;
  final VoidCallback onRetry;

  const _SheetError({required this.message, required this.onRetry});

  @override
  Widget build(BuildContext context) => Column(
    mainAxisSize: MainAxisSize.min,
    spacing: 12,
    children: [
      Text(message, textAlign: TextAlign.center),
      OutlinedButton(onPressed: onRetry, child: const Text('Try again')),
    ],
  );
}
