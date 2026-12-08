import 'dart:async';
import 'dart:math';

import 'package:cached_network_image/cached_network_image.dart';
import 'package:confetti/confetti.dart';
import 'package:dio/dio.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:image_picker/image_picker.dart';

import '../../../core/constants/api_constants.dart';
import '../../../core/constants/board_categories.dart';
import '../../../core/theme/colors.dart';
import '../../../core/theme/typography.dart';
import '../../../data/api/boards_api.dart';
import '../../../data/api/websocket_service.dart';
import '../../../data/models/models.dart';
import '../../../data/providers/auth_provider.dart';
import '../../../data/providers/boards_provider.dart';
import '../../../data/providers/notifications_provider.dart';
import '../../../data/providers/shared_board_providers.dart';
import '../../widgets/common/gradient_button.dart';
import '../../widgets/common/gradient_mesh_background.dart';
import '../../widgets/common/styled_bottom_sheet.dart';
import '../../widgets/common/styled_text_field.dart';
import '../../widgets/common/user_avatar.dart';
import '../../widgets/goal/board_completion_sheet.dart';
import '../../widgets/goal/goal_grid.dart';

enum BoardViewMode { grid, vision }

class BoardScreen extends ConsumerStatefulWidget {
  final String boardId;

  const BoardScreen({super.key, required this.boardId});

  @override
  ConsumerState<BoardScreen> createState() => _BoardScreenState();
}

class _BoardScreenState extends ConsumerState<BoardScreen> {
  BoardViewMode _viewMode = BoardViewMode.grid;
  final _goalTitleController = TextEditingController();
  final _notesController = TextEditingController();
  final _victoriesController = TextEditingController();
  final _obstaclesController = TextEditingController();
  late final ConfettiController _confettiController;
  StreamSubscription<BoardEvent>? _wsSubscription;
  bool _wsConnected = false;

  @override
  void initState() {
    super.initState();
    _confettiController = ConfettiController(
      duration: const Duration(seconds: 2),
    );
  }

  @override
  void dispose() {
    _wsSubscription?.cancel();
    _goalTitleController.dispose();
    _notesController.dispose();
    _victoriesController.dispose();
    _obstaclesController.dispose();
    _confettiController.dispose();
    super.dispose();
  }

  void _listenToWebSocket(BoardWebSocket ws) {
    if (_wsConnected) return;
    _wsConnected = true;

    _wsSubscription = ws.events.listen((event) {
      if (!mounted) return;

      ref.invalidate(notificationsProvider);

      switch (event.type) {
        case 'goal_updated':
        case 'goal_completed':
          ref.invalidate(boardDetailProvider(widget.boardId));
          ref.invalidate(boardSummariesProvider);
          ref.invalidate(boardActivityProvider(widget.boardId));
          if (event.type == 'goal_completed' && event.data is Map) {
            final data = event.data as Map;
            final name = data['userName'] ?? 'Someone';
            final title = data['goalTitle'] ?? 'a goal';
            _showEventSnackBar('$name completed "$title"');
          }
          break;
        case 'member_joined':
          ref.invalidate(boardDetailProvider(widget.boardId));
          ref.invalidate(boardMembersProvider(widget.boardId));
          ref.invalidate(boardActivityProvider(widget.boardId));
          if (event.data is Map) {
            final name = (event.data as Map)['userName'] ?? 'Someone';
            _showEventSnackBar('$name joined the board');
          }
          break;
        case 'member_left':
          ref.invalidate(boardDetailProvider(widget.boardId));
          ref.invalidate(boardMembersProvider(widget.boardId));
          ref.invalidate(boardActivityProvider(widget.boardId));
          break;
        case 'board_updated':
          ref.invalidate(boardDetailProvider(widget.boardId));
          ref.invalidate(boardSummariesProvider);
          break;
        case 'comment_added':
        case 'comment_deleted':
          if (event.data is Map) {
            final goalId = (event.data as Map)['goalId'] as String?;
            if (goalId != null) {
              ref.invalidate(goalCommentsProvider(goalId));
            }
          }
          ref.invalidate(boardActivityProvider(widget.boardId));
          break;
        case 'vote_updated':
          if (event.data is Map) {
            final goalId = (event.data as Map)['goalId'] as String?;
            if (goalId != null) {
              ref.invalidate(goalVotesProvider(goalId));
            }
          }
          ref.invalidate(boardDetailProvider(widget.boardId));
          break;
      }
    });
  }

  void _showEventSnackBar(String message) {
    if (!mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text(message),
        behavior: SnackBarBehavior.floating,
        duration: const Duration(seconds: 3),
      ),
    );
  }

  void _showError(Object error) {
    if (!mounted) return;
    String message = 'Something went wrong';
    if (error is DioException && error.response?.data is Map) {
      message = (error.response!.data as Map)['error'] ?? message;
    }
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(content: Text(message), backgroundColor: Colors.red.shade700),
    );
  }

  void _showGoalDialog(Board board, int position) {
    final goal = board.goals[position];
    _goalTitleController.text = goal.title ?? '';
    _notesController.text = goal.reflection?.notes ?? '';
    _victoriesController.text = goal.reflection?.victories ?? '';
    _obstaclesController.text = goal.reflection?.obstacles ?? '';
    final miniGoalTitleController = TextEditingController();
    final miniGoalPctController = TextEditingController();
    final cat = BoardCategory.fromKey(board.category);
    final togglingMgId = ValueNotifier<String?>(null);
    final dialogTab = ValueNotifier<int>(0);

    showStyledBottomSheet(
      context: context,
      builder: (sheetContext) => Consumer(
        builder: (sheetContext, sheetRef, _) {
          final latestBoard = sheetRef
              .watch(boardDetailProvider(widget.boardId))
              .valueOrNull;
          final latestGoal = latestBoard?.goals[position] ?? goal;
          final colorScheme = Theme.of(sheetContext).colorScheme;

          Widget sectionLabel(String text) => Padding(
            padding: const EdgeInsets.only(bottom: 10),
            child: Text(
              text,
              style: AppTypography.labelSmall.copyWith(
                letterSpacing: 1.5,
                fontWeight: FontWeight.w700,
                color: colorScheme.onSurface.withValues(alpha: 0.4),
              ),
            ),
          );

          return Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Center(
                child: Padding(
                  padding: const EdgeInsets.only(top: 12, bottom: 8),
                  child: Container(
                    width: 40,
                    height: 4,
                    decoration: BoxDecoration(
                      color: colorScheme.onSurface.withValues(alpha: 0.15),
                      borderRadius: BorderRadius.circular(2),
                    ),
                  ),
                ),
              ),
              if (!goal.isEmpty)
                ValueListenableBuilder<int>(
                  valueListenable: dialogTab,
                  builder: (_, tab, _) {
                    final tabs = [
                      (0, 'Goal'),
                      (1, 'Progress'),
                      (2, 'Journal'),
                      if (board.isShared && latestGoal.isCompleted)
                        (3, 'Perspectives'),
                    ];
                    return Padding(
                    padding: const EdgeInsets.fromLTRB(24, 4, 24, 0),
                    child: Row(
                      children: [
                        for (final entry in tabs)
                          Expanded(
                            child: GestureDetector(
                              onTap: () => dialogTab.value = entry.$1,
                              child: AnimatedContainer(
                                duration: const Duration(milliseconds: 150),
                                margin: EdgeInsets.only(
                                  right: entry != tabs.last ? 6 : 0,
                                ),
                                padding: const EdgeInsets.symmetric(
                                  vertical: 8,
                                ),
                                decoration: BoxDecoration(
                                  color: tab == entry.$1
                                      ? colorScheme.primary.withValues(
                                          alpha: 0.1,
                                        )
                                      : Colors.transparent,
                                  borderRadius: BorderRadius.circular(8),
                                ),
                                child: Text(
                                  entry.$2,
                                  textAlign: TextAlign.center,
                                  style: TextStyle(
                                    fontSize: 13,
                                    fontWeight: tab == entry.$1
                                        ? FontWeight.w600
                                        : FontWeight.w400,
                                    color: tab == entry.$1
                                        ? colorScheme.primary
                                        : colorScheme.onSurface.withValues(
                                            alpha: 0.45,
                                          ),
                                  ),
                                ),
                              ),
                            ),
                          ),
                      ],
                    ),
                  );
                  },
                ),
              Flexible(
                child: SingleChildScrollView(
                  padding: const EdgeInsets.fromLTRB(24, 8, 24, 16),
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Row(
                        children: [
                          if (cat != null) ...[
                            Container(
                              padding: const EdgeInsets.symmetric(
                                horizontal: 10,
                                vertical: 4,
                              ),
                              decoration: BoxDecoration(
                                color: cat.color.withValues(alpha: 0.12),
                                borderRadius: BorderRadius.circular(20),
                              ),
                              child: Row(
                                mainAxisSize: MainAxisSize.min,
                                children: [
                                  Icon(cat.icon, size: 12, color: cat.color),
                                  const SizedBox(width: 4),
                                  Text(
                                    cat.label,
                                    style: AppTypography.caption.copyWith(
                                      color: cat.color,
                                      fontWeight: FontWeight.w600,
                                    ),
                                  ),
                                ],
                              ),
                            ),
                          ] else ...[
                            Container(
                              padding: const EdgeInsets.symmetric(
                                horizontal: 10,
                                vertical: 4,
                              ),
                              decoration: BoxDecoration(
                                color: colorScheme.onSurface.withValues(
                                  alpha: 0.06,
                                ),
                                borderRadius: BorderRadius.circular(20),
                              ),
                              child: Text(
                                board.title,
                                style: AppTypography.caption.copyWith(
                                  color: colorScheme.onSurface.withValues(
                                    alpha: 0.5,
                                  ),
                                  fontWeight: FontWeight.w500,
                                ),
                              ),
                            ),
                          ],
                          const Spacer(),
                          GestureDetector(
                            onTap: () => Navigator.pop(sheetContext),
                            child: Container(
                              padding: const EdgeInsets.all(6),
                              decoration: BoxDecoration(
                                color: colorScheme.onSurface.withValues(
                                  alpha: 0.06,
                                ),
                                shape: BoxShape.circle,
                              ),
                              child: Icon(
                                Icons.close,
                                size: 16,
                                color: colorScheme.onSurface.withValues(
                                  alpha: 0.5,
                                ),
                              ),
                            ),
                          ),
                        ],
                      ),
                      const SizedBox(height: 16),

                      StyledTextField(
                        controller: _goalTitleController,
                        autofocus: goal.isEmpty,
                        labelText: 'Goal Title',
                        hintText: goal.isEmpty
                            ? 'e.g., Run a 5K by July'
                            : 'Rename goal...',
                        onSubmitted: (_) => _saveGoal(position, sheetContext),
                      ),
                      const SizedBox(height: 24),

                      if (!latestGoal.isEmpty)
                        ValueListenableBuilder<int>(
                          valueListenable: dialogTab,
                          builder: (_, tab, _) => Column(
                            mainAxisSize: MainAxisSize.min,
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              if (tab == 0) ...[
                                sectionLabel('MOOD'),
                                _MoodPicker(
                                  currentMood: latestGoal.mood,
                                  onMoodSelected: (mood) async {
                                    try {
                                      await ref
                                          .read(boardActionsProvider)
                                          .updateGoalMood(
                                            widget.boardId,
                                            position,
                                            mood,
                                          );
                                    } catch (e) {
                                      _showError(e);
                                    }
                                  },
                                ),
                                const SizedBox(height: 28),
                              ],
                              if (tab == 1) ...[
                                sectionLabel('MILESTONES'),
                                if (latestGoal.miniGoals.isNotEmpty) ...[
                                  Row(
                                    children: [
                                      Expanded(
                                        child: ClipRRect(
                                          borderRadius: BorderRadius.circular(
                                            6,
                                          ),
                                          child: LinearProgressIndicator(
                                            value: latestGoal.progress / 100,
                                            minHeight: 8,
                                            backgroundColor: colorScheme
                                                .onSurface
                                                .withValues(alpha: 0.08),
                                            valueColor:
                                                AlwaysStoppedAnimation<Color>(
                                                  _moodColor(
                                                    latestGoal.mood,
                                                    colorScheme,
                                                  ),
                                                ),
                                          ),
                                        ),
                                      ),
                                      const SizedBox(width: 10),
                                      Text(
                                        '${latestGoal.progress}%',
                                        style: AppTypography.labelSmall
                                            .copyWith(
                                              color: colorScheme.onSurface
                                                  .withValues(alpha: 0.55),
                                              fontWeight: FontWeight.w600,
                                            ),
                                      ),
                                    ],
                                  ),
                                  const SizedBox(height: 14),
                                ],
                                ...() {
                                  final effs = _effectivePercentages(
                                    latestGoal.miniGoals,
                                  );
                                  return latestGoal.miniGoals
                                      .asMap()
                                      .entries
                                      .map(
                                        (e) => Container(
                                          margin: const EdgeInsets.only(
                                            bottom: 8,
                                          ),
                                          padding: const EdgeInsets.fromLTRB(
                                            12,
                                            10,
                                            8,
                                            10,
                                          ),
                                          decoration: BoxDecoration(
                                            color: e.value.isComplete
                                                ? colorScheme.primary
                                                      .withValues(alpha: 0.04)
                                                : colorScheme.onSurface
                                                      .withValues(alpha: 0.03),
                                            borderRadius: BorderRadius.circular(
                                              10,
                                            ),
                                            border: Border.all(
                                              color: e.value.isComplete
                                                  ? colorScheme.primary
                                                        .withValues(alpha: 0.12)
                                                  : colorScheme.onSurface
                                                        .withValues(
                                                          alpha: 0.08,
                                                        ),
                                            ),
                                          ),
                                          child: Row(
                                            children: [
                                              ValueListenableBuilder<String?>(
                                                valueListenable: togglingMgId,
                                                builder: (_, toggling, _) {
                                                  final isLoading =
                                                      toggling == e.value.id;
                                                  return GestureDetector(
                                                    onTap: isLoading
                                                        ? null
                                                        : () async {
                                                            togglingMgId.value =
                                                                e.value.id;
                                                            try {
                                                              await ref
                                                                  .read(
                                                                    boardActionsProvider,
                                                                  )
                                                                  .toggleMiniGoal(
                                                                    widget
                                                                        .boardId,
                                                                    position,
                                                                    e.value.id,
                                                                  );
                                                            } catch (err) {
                                                              _showError(err);
                                                            } finally {
                                                              togglingMgId
                                                                      .value =
                                                                  null;
                                                            }
                                                          },
                                                    child: SizedBox(
                                                      width: 22,
                                                      height: 22,
                                                      child: isLoading
                                                          ? CircularProgressIndicator(
                                                              strokeWidth: 1.5,
                                                              color: colorScheme
                                                                  .primary,
                                                            )
                                                          : AnimatedContainer(
                                                              duration:
                                                                  const Duration(
                                                                    milliseconds:
                                                                        200,
                                                                  ),
                                                              decoration: BoxDecoration(
                                                                shape: BoxShape
                                                                    .circle,
                                                                border: Border.all(
                                                                  color:
                                                                      e
                                                                          .value
                                                                          .isComplete
                                                                      ? colorScheme
                                                                            .primary
                                                                      : colorScheme
                                                                            .onSurface
                                                                            .withValues(
                                                                              alpha: 0.25,
                                                                            ),
                                                                  width: 1.5,
                                                                ),
                                                                color:
                                                                    e
                                                                        .value
                                                                        .isComplete
                                                                    ? colorScheme
                                                                          .primary
                                                                    : Colors
                                                                          .transparent,
                                                              ),
                                                              child:
                                                                  e
                                                                      .value
                                                                      .isComplete
                                                                  ? Icon(
                                                                      Icons
                                                                          .check,
                                                                      size: 13,
                                                                      color: colorScheme
                                                                          .onPrimary,
                                                                    )
                                                                  : null,
                                                            ),
                                                    ),
                                                  );
                                                },
                                              ),
                                              const SizedBox(width: 12),
                                              Expanded(
                                                child: GestureDetector(
                                                  onTap: () =>
                                                      _showEditMiniGoalDialog(
                                                        sheetContext,
                                                        position,
                                                        latestGoal,
                                                        e.value,
                                                      ),
                                                  child: Column(
                                                    crossAxisAlignment:
                                                        CrossAxisAlignment
                                                            .start,
                                                    children: [
                                                      Text(
                                                        e.value.title,
                                                        style: AppTypography.bodyMedium.copyWith(
                                                          color:
                                                              e.value.isComplete
                                                              ? colorScheme
                                                                    .onSurface
                                                                    .withValues(
                                                                      alpha:
                                                                          0.4,
                                                                    )
                                                              : colorScheme
                                                                    .onSurface,
                                                          decoration:
                                                              e.value.isComplete
                                                              ? TextDecoration
                                                                    .lineThrough
                                                              : null,
                                                          decorationColor:
                                                              colorScheme
                                                                  .onSurface
                                                                  .withValues(
                                                                    alpha: 0.4,
                                                                  ),
                                                        ),
                                                      ),
                                                      Text(
                                                        _formatPct(effs[e.key]),
                                                        style: AppTypography
                                                            .caption
                                                            .copyWith(
                                                              color: colorScheme
                                                                  .onSurface
                                                                  .withValues(
                                                                    alpha: 0.35,
                                                                  ),
                                                              fontSize: 10,
                                                            ),
                                                      ),
                                                    ],
                                                  ),
                                                ),
                                              ),
                                              const SizedBox(width: 4),
                                              GestureDetector(
                                                onTap: () =>
                                                    _pickImageForMilestone(
                                                      sheetContext,
                                                      position,
                                                      e.value.id,
                                                    ),
                                                child: e.value.imageUrl != null
                                                    ? ClipRRect(
                                                        borderRadius:
                                                            BorderRadius.circular(
                                                              4,
                                                            ),
                                                        child: Image.network(
                                                          e.value.imageUrl!
                                                                  .startsWith(
                                                                    'http',
                                                                  )
                                                              ? e
                                                                    .value
                                                                    .imageUrl!
                                                              : '${ApiConstants.baseUrl}${e.value.imageUrl}',
                                                          width: 22,
                                                          height: 22,
                                                          fit: BoxFit.cover,
                                                          errorBuilder:
                                                              (_, _, _) => Icon(
                                                                Icons
                                                                    .add_a_photo_outlined,
                                                                size: 16,
                                                                color: colorScheme
                                                                    .onSurface
                                                                    .withValues(
                                                                      alpha:
                                                                          0.3,
                                                                    ),
                                                              ),
                                                        ),
                                                      )
                                                    : Icon(
                                                        Icons
                                                            .add_a_photo_outlined,
                                                        size: 16,
                                                        color: colorScheme
                                                            .onSurface
                                                            .withValues(
                                                              alpha: 0.3,
                                                            ),
                                                      ),
                                              ),
                                              const SizedBox(width: 4),
                                              GestureDetector(
                                                onTap: () async {
                                                  try {
                                                    await ref
                                                        .read(
                                                          boardActionsProvider,
                                                        )
                                                        .deleteMiniGoal(
                                                          widget.boardId,
                                                          position,
                                                          e.value.id,
                                                        );
                                                  } catch (err) {
                                                    _showError(err);
                                                  }
                                                },
                                                child: Icon(
                                                  Icons.close,
                                                  size: 16,
                                                  color: colorScheme.onSurface
                                                      .withValues(alpha: 0.25),
                                                ),
                                              ),
                                            ],
                                          ),
                                        ),
                                      )
                                      .toList();
                                }(),
                                GestureDetector(
                                  onTap: () => _showAddMiniGoalDialog(
                                    sheetContext,
                                    position,
                                    latestGoal,
                                    miniGoalTitleController,
                                    miniGoalPctController,
                                  ),
                                  child: Container(
                                    width: double.infinity,
                                    padding: const EdgeInsets.symmetric(
                                      vertical: 12,
                                    ),
                                    decoration: BoxDecoration(
                                      borderRadius: BorderRadius.circular(10),
                                      border: Border.all(
                                        color: colorScheme.onSurface.withValues(
                                          alpha: 0.15,
                                        ),
                                      ),
                                      color: colorScheme.onSurface.withValues(
                                        alpha: 0.02,
                                      ),
                                    ),
                                    child: Row(
                                      mainAxisAlignment:
                                          MainAxisAlignment.center,
                                      children: [
                                        Icon(
                                          Icons.add,
                                          size: 16,
                                          color: colorScheme.onSurface
                                              .withValues(alpha: 0.4),
                                        ),
                                        const SizedBox(width: 6),
                                        Text(
                                          'Add Milestone',
                                          style: AppTypography.bodySmall
                                              .copyWith(
                                                color: colorScheme.onSurface
                                                    .withValues(alpha: 0.45),
                                              ),
                                        ),
                                      ],
                                    ),
                                  ),
                                ),
                                const SizedBox(height: 28),
                              ],
                              if (tab == 2) ...[
                                sectionLabel('JOURNAL NOTES'),
                                StyledTextField(
                                  controller: _notesController,
                                  maxLines: 3,
                                  hintText: 'How is this goal going?',
                                ),
                                const SizedBox(height: 24),

                                if (latestGoal.isCompleted) ...[
                                  sectionLabel('REFLECTION'),
                                  _buildReflectionField(
                                    context: sheetContext,
                                    controller: _victoriesController,
                                    hintText: 'What went well?',
                                    prefixIcon: Icons.emoji_events_outlined,
                                    colorScheme: colorScheme,
                                  ),
                                  const SizedBox(height: 12),
                                  _buildReflectionField(
                                    context: sheetContext,
                                    controller: _obstaclesController,
                                    hintText: 'What challenges did you face?',
                                    prefixIcon: Icons.shield_outlined,
                                    colorScheme: colorScheme,
                                  ),
                                  const SizedBox(height: 24),
                                ],

                                sectionLabel('MEMORIES'),
                                SizedBox(
                                  height: 110,
                                  child: ListView(
                                    scrollDirection: Axis.horizontal,
                                    children: [
                                      ...latestGoal.memories.map((memory) {
                                        final fullUrl =
                                            memory.imageUrl.startsWith('http')
                                            ? memory.imageUrl
                                            : '${ApiConstants.baseUrl}${memory.imageUrl}';
                                        return GestureDetector(
                                          onLongPress: () => _showMemoryOptions(
                                            sheetContext,
                                            position,
                                            memory,
                                          ),
                                          child: Padding(
                                            padding: const EdgeInsets.only(
                                              right: 10,
                                            ),
                                            child: Column(
                                              crossAxisAlignment:
                                                  CrossAxisAlignment.start,
                                              children: [
                                                Stack(
                                                  children: [
                                                    ClipRRect(
                                                      borderRadius:
                                                          BorderRadius.circular(
                                                            10,
                                                          ),
                                                      child: CachedNetworkImage(
                                                        imageUrl: fullUrl,
                                                        width: 90,
                                                        height: 90,
                                                        fit: BoxFit.cover,
                                                        placeholder: (_, _) =>
                                                            Container(
                                                              width: 90,
                                                              height: 90,
                                                              color: colorScheme
                                                                  .surfaceContainerHighest,
                                                            ),
                                                        errorWidget:
                                                            (
                                                              _,
                                                              _,
                                                              _,
                                                            ) => Container(
                                                              width: 90,
                                                              height: 90,
                                                              color: colorScheme
                                                                  .surfaceContainerHighest,
                                                              child: const Icon(
                                                                Icons
                                                                    .broken_image_outlined,
                                                              ),
                                                            ),
                                                      ),
                                                    ),
                                                    if (memory.isBoardImage)
                                                      Positioned(
                                                        top: 4,
                                                        left: 4,
                                                        child: Container(
                                                          padding:
                                                              const EdgeInsets.all(
                                                                2,
                                                              ),
                                                          decoration:
                                                              const BoxDecoration(
                                                                color: Colors
                                                                    .amber,
                                                                shape: BoxShape
                                                                    .circle,
                                                              ),
                                                          child: const Icon(
                                                            Icons.star_rounded,
                                                            size: 12,
                                                            color: Colors.white,
                                                          ),
                                                        ),
                                                      ),
                                                  ],
                                                ),
                                                if (memory.label.isNotEmpty)
                                                  SizedBox(
                                                    width: 90,
                                                    child: Padding(
                                                      padding:
                                                          const EdgeInsets.only(
                                                            top: 4,
                                                          ),
                                                      child: Text(
                                                        memory.label,
                                                        style: AppTypography
                                                            .caption
                                                            .copyWith(
                                                              fontSize: 10,
                                                              color: colorScheme
                                                                  .onSurface
                                                                  .withValues(
                                                                    alpha: 0.6,
                                                                  ),
                                                            ),
                                                        maxLines: 1,
                                                        overflow: TextOverflow
                                                            .ellipsis,
                                                      ),
                                                    ),
                                                  ),
                                              ],
                                            ),
                                          ),
                                        );
                                      }),
                                      GestureDetector(
                                        onTap: () => _pickImageForGoal(
                                          sheetContext,
                                          position,
                                        ),
                                        child: Container(
                                          width: 90,
                                          height: 90,
                                          decoration: BoxDecoration(
                                            borderRadius: BorderRadius.circular(
                                              10,
                                            ),
                                            border: Border.all(
                                              color: colorScheme.onSurface
                                                  .withValues(alpha: 0.2),
                                              width: 1.5,
                                            ),
                                            color: colorScheme.onSurface
                                                .withValues(alpha: 0.03),
                                          ),
                                          child: Column(
                                            mainAxisAlignment:
                                                MainAxisAlignment.center,
                                            children: [
                                              Icon(
                                                Icons.add_a_photo_outlined,
                                                size: 22,
                                                color: colorScheme.onSurface
                                                    .withValues(alpha: 0.3),
                                              ),
                                              const SizedBox(height: 4),
                                              Text(
                                                'Add memory',
                                                style: AppTypography.caption
                                                    .copyWith(
                                                      color: colorScheme
                                                          .onSurface
                                                          .withValues(
                                                            alpha: 0.35,
                                                          ),
                                                      fontSize: 10,
                                                    ),
                                              ),
                                            ],
                                          ),
                                        ),
                                      ),
                                    ],
                                  ),
                                ),
                                const SizedBox(height: 28),

                                if (board.isShared &&
                                    board.requireVotes &&
                                    board.members.length >= 2) ...[
                                  const Divider(height: 24, thickness: 0.5),
                                  sectionLabel('APPROVALS'),
                                  _ApprovalsSection(
                                    goalId: latestGoal.id,
                                    boardId: widget.boardId,
                                    voteThreshold: board.voteThreshold,
                                    isCompleted: latestGoal.isCompleted,
                                  ),
                                  const SizedBox(height: 8),
                                ],

                                if (board.isShared) ...[
                                  const Divider(height: 24, thickness: 0.5),
                                  sectionLabel('COMMENTS'),
                                  _CommentsSection(goalId: latestGoal.id),
                                  const SizedBox(height: 8),
                                ],
                              ],

                              if (tab == 3 &&
                                  board.isShared &&
                                  latestGoal.isCompleted) ...[
                                _PerspectivesSection(goalId: latestGoal.id),
                              ],
                            ],
                          ),
                        ),
                    ],
                  ),
                ),
              ),
              const Divider(height: 1),
              Padding(
                padding: const EdgeInsets.fromLTRB(24, 12, 24, 24),
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    if (!goal.isEmpty && latestGoal.miniGoals.isEmpty) ...[
                      SizedBox(
                        width: double.infinity,
                        height: 52,
                        child: ElevatedButton.icon(
                          style: ElevatedButton.styleFrom(
                            backgroundColor: goal.isCompleted
                                ? colorScheme.onSurface.withValues(alpha: 0.08)
                                : colorScheme.onSurface,
                            foregroundColor: goal.isCompleted
                                ? colorScheme.onSurface
                                : colorScheme.surface,
                            elevation: 0,
                            shape: RoundedRectangleBorder(
                              borderRadius: BorderRadius.circular(50),
                              side: goal.isCompleted
                                  ? BorderSide(
                                      color: colorScheme.onSurface.withValues(
                                        alpha: 0.15,
                                      ),
                                    )
                                  : BorderSide.none,
                            ),
                          ),
                          icon: Icon(
                            goal.isCompleted
                                ? Icons.undo
                                : Icons.verified_outlined,
                            size: 18,
                          ),
                          label: Text(
                            goal.isCompleted
                                ? 'Mark Incomplete'
                                : 'Stamp Complete',
                            style: AppTypography.button.copyWith(
                              fontWeight: FontWeight.w700,
                              letterSpacing: 0.5,
                            ),
                          ),
                          onPressed: () {
                            Navigator.pop(sheetContext);
                            if (goal.isCompleted) {
                              ref
                                  .read(boardActionsProvider)
                                  .toggleGoalCompletion(
                                    widget.boardId,
                                    position,
                                  )
                                  .catchError((e) {
                                    _showError(e);
                                    return <String, dynamic>{};
                                  });
                            } else {
                              _showIconPhotoPicker(
                                position,
                                completeFirst: true,
                              );
                            }
                          },
                        ),
                      ),
                      const SizedBox(height: 10),
                    ],
                    SizedBox(
                      width: double.infinity,
                      child: OutlinedButton(
                        style: OutlinedButton.styleFrom(
                          side: BorderSide(
                            color: colorScheme.onSurface.withValues(alpha: 0.2),
                          ),
                          shape: RoundedRectangleBorder(
                            borderRadius: BorderRadius.circular(50),
                          ),
                          padding: const EdgeInsets.symmetric(vertical: 14),
                        ),
                        onPressed: () => _saveGoal(position, sheetContext),
                        child: Text(
                          goal.isEmpty ? 'Create Goal' : 'Save',
                          style: AppTypography.button.copyWith(
                            color: colorScheme.onSurface,
                          ),
                        ),
                      ),
                    ),
                    if (!goal.isEmpty) ...[
                      const SizedBox(height: 10),
                      Center(
                        child: GestureDetector(
                          onTap: () {
                            showDialog(
                              context: sheetContext,
                              builder: (dialogCtx) => AlertDialog(
                                title: const Text('Delete Goal?'),
                                content: const Text(
                                  'This will clear the goal, its milestones, and notes. This cannot be undone.',
                                ),
                                actions: [
                                  TextButton(
                                    onPressed: () => Navigator.pop(dialogCtx),
                                    child: const Text('Cancel'),
                                  ),
                                  TextButton(
                                    onPressed: () async {
                                      Navigator.pop(dialogCtx);
                                      Navigator.pop(sheetContext);
                                      try {
                                        await ref
                                            .read(boardActionsProvider)
                                            .clearGoal(
                                              widget.boardId,
                                              position,
                                            );
                                      } catch (e) {
                                        _showError(e);
                                      }
                                    },
                                    child: Text(
                                      'Delete',
                                      style: TextStyle(
                                        color: Colors.red.shade700,
                                      ),
                                    ),
                                  ),
                                ],
                              ),
                            );
                          },
                          child: Row(
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              Icon(
                                Icons.delete_outline,
                                size: 14,
                                color: colorScheme.onSurface.withValues(
                                  alpha: 0.35,
                                ),
                              ),
                              const SizedBox(width: 4),
                              Text(
                                'Delete Goal',
                                style: AppTypography.caption.copyWith(
                                  color: colorScheme.onSurface.withValues(
                                    alpha: 0.35,
                                  ),
                                ),
                              ),
                            ],
                          ),
                        ),
                      ),
                    ],
                  ],
                ),
              ),
            ],
          );
        },
      ),
    );
  }

  void _pickImageForGoal(BuildContext sheetContext, int position) async {
    final source = await showModalBottomSheet<ImageSource>(
      context: sheetContext,
      builder: (_) => SafeArea(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            ListTile(
              leading: const Icon(Icons.camera_alt_outlined),
              title: const Text('Take Photo'),
              onTap: () => Navigator.pop(sheetContext, ImageSource.camera),
            ),
            ListTile(
              leading: const Icon(Icons.photo_library_outlined),
              title: const Text('Choose from Gallery'),
              onTap: () => Navigator.pop(sheetContext, ImageSource.gallery),
            ),
          ],
        ),
      ),
    );
    if (source == null) return;
    final picker = ImagePicker();
    final image = await picker.pickImage(
      source: source,
      maxWidth: 800,
      maxHeight: 800,
      imageQuality: 85,
    );
    if (image == null) return;
    if (!mounted) return;
    final labelController = TextEditingController();
    final label = await showDialog<String>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Add a caption'),
        content: TextField(
          controller: labelController,
          decoration: const InputDecoration(hintText: 'Add a caption...'),
          autofocus: true,
          textCapitalization: TextCapitalization.sentences,
          onSubmitted: (_) => Navigator.pop(ctx, labelController.text.trim()),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx, ''),
            child: const Text('Skip'),
          ),
          TextButton(
            onPressed: () => Navigator.pop(ctx, labelController.text.trim()),
            child: const Text('Save'),
          ),
        ],
      ),
    );
    if (!mounted) return;
    try {
      await ref
          .read(boardActionsProvider)
          .addGoalMemory(
            widget.boardId,
            position,
            image.path,
            label: label ?? '',
          );
    } catch (e) {
      _showError(e);
    }
  }

  void _showMemoryOptions(
    BuildContext sheetContext,
    int position,
    dynamic memory,
  ) {
    showModalBottomSheet(
      context: sheetContext,
      builder: (_) => SafeArea(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            if (!memory.isBoardImage)
              ListTile(
                leading: const Icon(Icons.star_outline_rounded),
                title: const Text('Set as board image'),
                onTap: () async {
                  Navigator.pop(sheetContext);
                  try {
                    await ref
                        .read(boardActionsProvider)
                        .setGoalBoardImage(widget.boardId, position, memory.id);
                  } catch (e) {
                    _showError(e);
                  }
                },
              ),
            ListTile(
              leading: const Icon(Icons.edit_outlined),
              title: const Text('Edit label'),
              onTap: () async {
                Navigator.pop(sheetContext);
                if (!mounted) return;
                final controller = TextEditingController(text: memory.label);
                final newLabel = await showDialog<String>(
                  context: context,
                  builder: (ctx) => AlertDialog(
                    title: const Text('Edit caption'),
                    content: TextField(
                      controller: controller,
                      decoration: const InputDecoration(
                        hintText: 'Add a caption...',
                      ),
                      autofocus: true,
                      textCapitalization: TextCapitalization.sentences,
                      onSubmitted: (_) =>
                          Navigator.pop(ctx, controller.text.trim()),
                    ),
                    actions: [
                      TextButton(
                        onPressed: () => Navigator.pop(ctx, null),
                        child: const Text('Cancel'),
                      ),
                      TextButton(
                        onPressed: () =>
                            Navigator.pop(ctx, controller.text.trim()),
                        child: const Text('Save'),
                      ),
                    ],
                  ),
                );
                if (newLabel == null || !mounted) return;
                try {
                  await ref
                      .read(boardActionsProvider)
                      .updateGoalMemoryLabel(
                        widget.boardId,
                        position,
                        memory.id,
                        newLabel,
                      );
                } catch (e) {
                  _showError(e);
                }
              },
            ),
            ListTile(
              leading: const Icon(Icons.delete_outline, color: Colors.red),
              title: const Text('Delete', style: TextStyle(color: Colors.red)),
              onTap: () async {
                Navigator.pop(sheetContext);
                try {
                  await ref
                      .read(boardActionsProvider)
                      .deleteGoalMemory(widget.boardId, position, memory.id);
                } catch (e) {
                  _showError(e);
                }
              },
            ),
          ],
        ),
      ),
    );
  }

  void _pickImageForMilestone(
    BuildContext sheetContext,
    int position,
    String miniGoalId,
  ) async {
    final source = await showModalBottomSheet<ImageSource>(
      context: sheetContext,
      builder: (_) => SafeArea(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            ListTile(
              leading: const Icon(Icons.camera_alt_outlined),
              title: const Text('Take Photo'),
              onTap: () => Navigator.pop(sheetContext, ImageSource.camera),
            ),
            ListTile(
              leading: const Icon(Icons.photo_library_outlined),
              title: const Text('Choose from Gallery'),
              onTap: () => Navigator.pop(sheetContext, ImageSource.gallery),
            ),
          ],
        ),
      ),
    );
    if (source == null) return;
    final picker = ImagePicker();
    final image = await picker.pickImage(
      source: source,
      maxWidth: 800,
      maxHeight: 800,
      imageQuality: 85,
    );
    if (image == null) return;
    try {
      final actions = ref.read(boardActionsProvider);
      final url = await actions.uploadImage(image.path);
      await actions.updateMilestoneImage(
        widget.boardId,
        position,
        miniGoalId,
        url,
      );
    } catch (e) {
      _showError(e);
    }
  }

  /// Formats a percentage double cleanly: integer if whole, 1 decimal otherwise.
  static String _formatPct(double pct) {
    return pct == pct.roundToDouble()
        ? '${pct.round()}%'
        : '${pct.toStringAsFixed(1)}%';
  }

  /// Computes effective display percentages for a list of mini-goals.
  /// Goals without a set percentage share the remaining % equally.
  static List<double> _effectivePercentages(List<MiniGoal> miniGoals) {
    if (miniGoals.isEmpty) return [];
    final setPct = miniGoals
        .where((mg) => mg.percentage != null)
        .fold<double>(0, (s, mg) => s + mg.percentage!);
    final unsetCount = miniGoals.where((mg) => mg.percentage == null).length;
    final eachUnset = unsetCount > 0 ? (100.0 - setPct) / unsetCount : 0.0;
    return miniGoals
        .map(
          (mg) => mg.percentage != null ? mg.percentage!.toDouble() : eachUnset,
        )
        .toList();
  }

  void _showAddMiniGoalDialog(
    BuildContext sheetContext,
    int position,
    Goal goal,
    TextEditingController titleCtrl,
    TextEditingController pctCtrl,
  ) {
    titleCtrl.clear();
    pctCtrl.clear();

    final usedPct = goal.miniGoals
        .where((mg) => mg.percentage != null)
        .fold<int>(0, (s, mg) => s + mg.percentage!);
    final maxAllowed = (100 - usedPct).clamp(0, 100);

    showStyledBottomSheet(
      context: context,
      builder: (ctx) => StyledBottomSheetContent(
        title: 'Add Milestone',
        showClose: true,
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            StyledTextField(
              controller: titleCtrl,
              autofocus: true,
              hintText: 'What is this milestone?',
              labelText: 'Title',
              prefixIcon: Icons.check_circle_outline,
            ),
            const SizedBox(height: 12),
            StyledTextField(
              controller: pctCtrl,
              keyboardType: TextInputType.number,
              hintText: 'Auto (leave blank to auto-split)',
              labelText: 'Weight %',
              prefixIcon: Icons.percent,
            ),
            if (usedPct > 0) ...[
              const SizedBox(height: 6),
              Padding(
                padding: const EdgeInsets.only(left: 4),
                child: Text(
                  '$maxAllowed% of 100% remaining',
                  style: const TextStyle(
                    fontFamily: 'DM Sans',
                    fontSize: 11,
                    color: Color(0xFF888888),
                  ),
                ),
              ),
            ],
            const SizedBox(height: 20),
            SizedBox(
              width: double.infinity,
              child: ElevatedButton(
                onPressed: () async {
                  final title = titleCtrl.text.trim();
                  if (title.isEmpty) return;
                  final pctText = pctCtrl.text.trim();
                  final pct = pctText.isEmpty ? null : int.tryParse(pctText);
                  if (pct != null) {
                    if (pct < 1 || pct > 100) {
                      ScaffoldMessenger.of(context).showSnackBar(
                        const SnackBar(
                          content: Text('Weight must be between 1 and 100'),
                        ),
                      );
                      return;
                    }
                    if (pct > maxAllowed) {
                      ScaffoldMessenger.of(context).showSnackBar(
                        SnackBar(
                          content: Text(
                            'Only $maxAllowed% remaining across milestones',
                          ),
                        ),
                      );
                      return;
                    }
                  }
                  Navigator.pop(ctx);
                  try {
                    await ref
                        .read(boardActionsProvider)
                        .createMiniGoal(
                          widget.boardId,
                          position,
                          title: title,
                          percentage: pct,
                        );
                  } catch (e) {
                    _showError(e);
                  }
                },
                child: const Text('Add Milestone'),
              ),
            ),
          ],
        ),
      ),
    );
  }

  void _showEditMiniGoalDialog(
    BuildContext sheetContext,
    int position,
    Goal goal,
    MiniGoal miniGoal,
  ) {
    final titleCtrl = TextEditingController(text: miniGoal.title);
    final pctCtrl = TextEditingController(
      text: miniGoal.percentage != null ? '${miniGoal.percentage}' : '',
    );

    final usedPct = goal.miniGoals
        .where((mg) => mg.percentage != null && mg.id != miniGoal.id)
        .fold<int>(0, (s, mg) => s + mg.percentage!);
    final maxAllowed = (100 - usedPct).clamp(0, 100);

    showStyledBottomSheet(
      context: context,
      builder: (ctx) => StyledBottomSheetContent(
        title: 'Edit Milestone',
        showClose: true,
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            StyledTextField(
              controller: titleCtrl,
              autofocus: true,
              hintText: 'What is this milestone?',
              labelText: 'Title',
              prefixIcon: Icons.check_circle_outline,
            ),
            const SizedBox(height: 12),
            StyledTextField(
              controller: pctCtrl,
              keyboardType: TextInputType.number,
              hintText: 'Auto (leave blank to auto-split)',
              labelText: 'Weight %',
              prefixIcon: Icons.percent,
            ),
            const SizedBox(height: 6),
            Padding(
              padding: const EdgeInsets.only(left: 4),
              child: Text(
                'Max $maxAllowed% — unset milestones split remaining evenly',
                style: const TextStyle(
                  fontFamily: 'DM Sans',
                  fontSize: 11,
                  color: Color(0xFF888888),
                ),
              ),
            ),
            const SizedBox(height: 20),
            SizedBox(
              width: double.infinity,
              child: ElevatedButton(
                onPressed: () async {
                  final title = titleCtrl.text.trim();
                  if (title.isEmpty) return;
                  final pctText = pctCtrl.text.trim();
                  final pct = pctText.isEmpty ? null : int.tryParse(pctText);
                  if (pct != null) {
                    if (pct < 1 || pct > 100) {
                      ScaffoldMessenger.of(context).showSnackBar(
                        const SnackBar(
                          content: Text('Weight must be between 1 and 100'),
                        ),
                      );
                      return;
                    }
                    if (pct > maxAllowed) {
                      ScaffoldMessenger.of(context).showSnackBar(
                        SnackBar(
                          content: Text(
                            'Only $maxAllowed% remaining across milestones',
                          ),
                        ),
                      );
                      return;
                    }
                  }
                  Navigator.pop(ctx);
                  try {
                    await ref
                        .read(boardActionsProvider)
                        .updateMiniGoal(
                          widget.boardId,
                          position,
                          miniGoal.id,
                          title: title,
                          percentage: pct,
                        );
                  } catch (e) {
                    _showError(e);
                  }
                },
                child: const Text('Save Changes'),
              ),
            ),
          ],
        ),
      ),
    );
  }

  void _showMilestoneCelebration(List<String> milestones, int gemsAwarded) {
    final labels = milestones
        .map((m) {
          switch (m) {
            case 'row':
              return 'Row Complete';
            case 'column':
              return 'Column Complete';
            case 'diagonal':
              return 'Diagonal Complete';
            case 'anti-diagonal':
              return 'Anti-Diagonal Complete';
            case 'corners':
              return 'Four Corners';
            case 'blackout':
              return 'Board Blackout!';
            default:
              return m;
          }
        })
        .join(' + ');

    _confettiController.play();

    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Row(
          children: [
            const Icon(Icons.emoji_events, color: Colors.amber),
            const SizedBox(width: 8),
            Expanded(child: Text('$labels  +$gemsAwarded gems')),
          ],
        ),
        backgroundColor: const Color(0xFF1E293B),
        behavior: SnackBarBehavior.floating,
        duration: const Duration(seconds: 3),
      ),
    );
  }

  void _showMiniGoalChecklist(Board board, int position) {
    final togglingMgId = ValueNotifier<String?>(null);

    showStyledBottomSheet(
      context: context,
      builder: (sheetContext) => Consumer(
        builder: (sheetContext, sheetRef, _) {
          final latestBoard = sheetRef
              .watch(boardDetailProvider(widget.boardId))
              .valueOrNull;
          final latestGoal =
              latestBoard?.goals[position] ?? board.goals[position];
          final allComplete =
              latestGoal.miniGoals.isNotEmpty &&
              latestGoal.miniGoals.every((mg) => mg.isComplete);
          final colorScheme = Theme.of(sheetContext).colorScheme;
          final effs = _effectivePercentages(latestGoal.miniGoals);

          return StyledBottomSheetContent(
            title: latestGoal.title ?? 'Goal',
            showClose: true,
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    Expanded(
                      child: ClipRRect(
                        borderRadius: BorderRadius.circular(6),
                        child: LinearProgressIndicator(
                          value: latestGoal.progress / 100,
                          minHeight: 6,
                          backgroundColor: colorScheme.onSurface.withValues(
                            alpha: 0.08,
                          ),
                        ),
                      ),
                    ),
                    const SizedBox(width: 8),
                    Text(
                      '${latestGoal.progress}%',
                      style: AppTypography.labelSmall.copyWith(
                        fontWeight: FontWeight.w600,
                        color: colorScheme.onSurface.withValues(alpha: 0.55),
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 16),
                ...latestGoal.miniGoals.asMap().entries.map(
                  (e) => Padding(
                    padding: const EdgeInsets.only(bottom: 14),
                    child: Row(
                      children: [
                        ValueListenableBuilder<String?>(
                          valueListenable: togglingMgId,
                          builder: (_, toggling, _) {
                            final isLoading = toggling == e.value.id;
                            return GestureDetector(
                              onTap: isLoading
                                  ? null
                                  : () async {
                                      togglingMgId.value = e.value.id;
                                      try {
                                        await ref
                                            .read(boardActionsProvider)
                                            .toggleMiniGoal(
                                              widget.boardId,
                                              position,
                                              e.value.id,
                                            );
                                      } catch (err) {
                                        _showError(err);
                                      } finally {
                                        togglingMgId.value = null;
                                      }
                                    },
                              child: SizedBox(
                                width: 26,
                                height: 26,
                                child: isLoading
                                    ? CircularProgressIndicator(
                                        strokeWidth: 1.5,
                                        color: colorScheme.primary,
                                      )
                                    : AnimatedContainer(
                                        duration: const Duration(
                                          milliseconds: 200,
                                        ),
                                        decoration: BoxDecoration(
                                          shape: BoxShape.circle,
                                          border: Border.all(
                                            color: e.value.isComplete
                                                ? colorScheme.primary
                                                : colorScheme.onSurface
                                                      .withValues(alpha: 0.25),
                                            width: 1.5,
                                          ),
                                          color: e.value.isComplete
                                              ? colorScheme.primary
                                              : Colors.transparent,
                                        ),
                                        child: e.value.isComplete
                                            ? Icon(
                                                Icons.check,
                                                size: 15,
                                                color: colorScheme.onPrimary,
                                              )
                                            : null,
                                      ),
                              ),
                            );
                          },
                        ),
                        const SizedBox(width: 14),
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(
                                e.value.title,
                                style: AppTypography.bodyMedium.copyWith(
                                  color: e.value.isComplete
                                      ? colorScheme.onSurface.withValues(
                                          alpha: 0.4,
                                        )
                                      : colorScheme.onSurface,
                                  decoration: e.value.isComplete
                                      ? TextDecoration.lineThrough
                                      : null,
                                  decorationColor: colorScheme.onSurface
                                      .withValues(alpha: 0.4),
                                  fontWeight: FontWeight.w500,
                                ),
                              ),
                              const SizedBox(height: 2),
                              Text(
                                _formatPct(effs[e.key]),
                                style: AppTypography.caption.copyWith(
                                  color: colorScheme.onSurface.withValues(
                                    alpha: 0.35,
                                  ),
                                  fontSize: 11,
                                ),
                              ),
                            ],
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
                const SizedBox(height: 8),
                GradientButton(
                  label: allComplete
                      ? 'Complete Goal!'
                      : 'Complete all milestones first',
                  onPressed: allComplete
                      ? () {
                          Navigator.pop(sheetContext);
                          _showIconPhotoPicker(position, completeFirst: true);
                        }
                      : null,
                ),
              ],
            ),
          );
        },
      ),
    );
  }

  static const _celebrationIcons = [
    '🏆',
    '⭐',
    '🔥',
    '🎯',
    '💪',
    '📚',
    '🎨',
    '🏃',
    '💰',
    '🧘',
    '✈️',
    '🎵',
    '💡',
    '🌱',
    '❤️',
    '🎉',
    '🏠',
    '🍎',
    '⚡',
    '🌟',
    '🎓',
    '💼',
    '🏋️',
    '🧠',
    '🌍',
    '📝',
    '🔑',
    '🎭',
    '🚀',
    '👑',
  ];

  /// Shows a quick-action sheet on long-press — self-labels all available
  /// actions so users immediately understand what long-press does.
  void _showGoalQuickActions(Board board, int position) {
    final goal = board.goals[position];
    showModalBottomSheet(
      context: context,
      builder: (sheetCtx) => SafeArea(
        child: Padding(
          padding: const EdgeInsets.symmetric(vertical: 8),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Padding(
                padding: const EdgeInsets.fromLTRB(20, 8, 20, 4),
                child: Text(
                  goal.title ?? 'Goal',
                  style: Theme.of(context).textTheme.titleMedium?.copyWith(
                    fontWeight: FontWeight.w700,
                  ),
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                ),
              ),
              const Divider(height: 16),
              if (goal.miniGoals.isNotEmpty && !goal.isCompleted)
                ListTile(
                  leading: const Icon(Icons.checklist_rounded),
                  title: const Text('Open Milestones'),
                  subtitle: Text(
                    '${goal.miniGoals.where((m) => m.isComplete).length}/${goal.miniGoals.length} done',
                  ),
                  onTap: () {
                    Navigator.pop(sheetCtx);
                    _showMiniGoalChecklist(board, position);
                  },
                ),
              if (!goal.isCompleted)
                ListTile(
                  leading: const Icon(Icons.verified_outlined),
                  title: const Text('Stamp Complete'),
                  subtitle: const Text('Mark this goal as achieved'),
                  onTap: () {
                    Navigator.pop(sheetCtx);
                    _showIconPhotoPicker(position, completeFirst: true);
                  },
                ),
              if (goal.isCompleted)
                ListTile(
                  leading: const Icon(Icons.undo),
                  title: const Text('Mark Incomplete'),
                  subtitle: const Text('Move back to in-progress'),
                  onTap: () async {
                    Navigator.pop(sheetCtx);
                    try {
                      await ref
                          .read(boardActionsProvider)
                          .toggleGoalCompletion(widget.boardId, position);
                    } catch (e) {
                      _showError(e);
                    }
                  },
                ),
              ListTile(
                leading: const Icon(Icons.edit_outlined),
                title: const Text('Edit Goal'),
                onTap: () {
                  Navigator.pop(sheetCtx);
                  _showGoalDialog(board, position);
                },
              ),
            ],
          ),
        ),
      ),
    );
  }

  /// Shows the icon/photo picker bottom sheet.
  /// If [completeFirst] is true, toggles goal completion before setting
  /// the icon/photo (used when completing a goal for the first time).
  void _showIconPhotoPicker(int position, {bool completeFirst = false}) {
    var completionHandled = false;

    Future<void> handleCompletion() async {
      if (!completeFirst || completionHandled) return;
      completionHandled = true;
      try {
        final result = await ref
            .read(boardActionsProvider)
            .toggleGoalCompletion(widget.boardId, position);
        if (!mounted) return;
        HapticFeedback.heavyImpact();
        _confettiController.play();
        final milestones =
            (result['milestones'] as List?)?.cast<String>() ?? [];
        if (milestones.contains('blackout')) {
          final board = ref
              .read(boardDetailProvider(widget.boardId))
              .valueOrNull;
          if (board != null && mounted) {
            await showModalBottomSheet(
              context: context,
              isScrollControlled: true,
              backgroundColor: Colors.transparent,
              builder: (_) => BoardCompletionSheet(
                boardTitle: board.title,
                goalCount: board.goalCount,
              ),
            );
            return;
          }
        }
        if (milestones.isNotEmpty) {
          _showMilestoneCelebration(
            milestones,
            result['gemsAwarded'] as int? ?? 0,
          );
        }
      } catch (e) {
        _showError(e);
      }
    }

    showStyledBottomSheet(
      context: context,
      builder: (sheetContext) => StyledBottomSheetContent(
        title: 'Add an Icon or Photo',
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                Text(
                  'Choose an icon to represent this achievement',
                  style: AppTypography.bodySmall.copyWith(
                    color: Theme.of(
                      sheetContext,
                    ).colorScheme.onSurface.withValues(alpha: 0.5),
                  ),
                ),
                TextButton(
                  onPressed: () async {
                    Navigator.pop(sheetContext);
                    await handleCompletion();
                  },
                  child: const Text('Skip'),
                ),
              ],
            ),
            const SizedBox(height: 12),
            Flexible(
              child: GridView.builder(
                shrinkWrap: true,
                gridDelegate: const SliverGridDelegateWithFixedCrossAxisCount(
                  crossAxisCount: 6,
                  mainAxisSpacing: 8,
                  crossAxisSpacing: 8,
                ),
                itemCount: _celebrationIcons.length,
                itemBuilder: (_, i) => GestureDetector(
                  onTap: () async {
                    Navigator.pop(sheetContext);
                    await handleCompletion();
                    try {
                      await ref
                          .read(boardActionsProvider)
                          .updateGoalIcon(
                            widget.boardId,
                            position,
                            icon: _celebrationIcons[i],
                          );
                    } catch (e) {
                      _showError(e);
                    }
                  },
                  child: Container(
                    decoration: BoxDecoration(
                      color: Theme.of(
                        sheetContext,
                      ).colorScheme.surfaceContainerHighest,
                      borderRadius: BorderRadius.circular(12),
                    ),
                    child: Center(
                      child: Text(
                        _celebrationIcons[i],
                        style: const TextStyle(fontSize: 24),
                      ),
                    ),
                  ),
                ),
              ),
            ),
            const SizedBox(height: 16),
            Row(
              children: [
                Expanded(
                  child: OutlinedButton.icon(
                    onPressed: () => _pickImage(
                      ImageSource.camera,
                      sheetContext,
                      position,
                      handleCompletion,
                    ),
                    icon: const Icon(Icons.camera_alt_outlined),
                    label: const Text('Take Photo'),
                  ),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: OutlinedButton.icon(
                    onPressed: () => _pickImage(
                      ImageSource.gallery,
                      sheetContext,
                      position,
                      handleCompletion,
                    ),
                    icon: const Icon(Icons.photo_library_outlined),
                    label: const Text('Gallery'),
                  ),
                ),
              ],
            ),
          ],
        ),
      ),
    ).then((_) => handleCompletion());
  }

  Future<void> _pickImage(
    ImageSource source,
    BuildContext sheetContext,
    int position,
    Future<void> Function() handleCompletion,
  ) async {
    final picker = ImagePicker();
    final image = await picker.pickImage(
      source: source,
      maxWidth: 800,
      maxHeight: 800,
      imageQuality: 85,
    );
    if (image == null) return;
    if (!mounted) return;
    Navigator.pop(sheetContext);
    await handleCompletion();
    try {
      await ref
          .read(boardActionsProvider)
          .addGoalMemory(widget.boardId, position, image.path);
    } catch (e) {
      _showError(e);
    }
  }

  void _showInviteSheet() async {
    try {
      final invite = await ref
          .read(boardActionsProvider)
          .createInvite(widget.boardId);
      if (!mounted) return;

      showStyledBottomSheet(
        context: context,
        builder: (sheetContext) => StyledBottomSheetContent(
          title: 'Invite to Board',
          showClose: true,
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Text(
                'Share this invite code with others.',
                style: AppTypography.bodySmall.copyWith(
                  color: Theme.of(
                    sheetContext,
                  ).colorScheme.onSurface.withValues(alpha: 0.6),
                ),
              ),
              const SizedBox(height: 20),
              Container(
                width: double.infinity,
                padding: const EdgeInsets.all(16),
                decoration: BoxDecoration(
                  color: Theme.of(
                    sheetContext,
                  ).colorScheme.primaryContainer.withValues(alpha: 0.3),
                  borderRadius: BorderRadius.circular(12),
                  border: Border.all(
                    color: Theme.of(
                      sheetContext,
                    ).colorScheme.primary.withValues(alpha: 0.3),
                  ),
                ),
                child: Column(
                  children: [
                    Text(
                      invite.inviteCode,
                      style: AppTypography.headlineMedium.copyWith(
                        color: Theme.of(sheetContext).colorScheme.primary,
                        fontWeight: FontWeight.bold,
                        letterSpacing: 2,
                      ),
                    ),
                    const SizedBox(height: 8),
                    Text(
                      'Share this code with others',
                      style: AppTypography.caption.copyWith(
                        color: Theme.of(
                          sheetContext,
                        ).colorScheme.onSurface.withValues(alpha: 0.5),
                      ),
                    ),
                  ],
                ),
              ),
              const SizedBox(height: 16),
              SizedBox(
                width: double.infinity,
                child: OutlinedButton.icon(
                  onPressed: () {
                    Clipboard.setData(ClipboardData(text: invite.inviteCode));
                    ScaffoldMessenger.of(context).showSnackBar(
                      const SnackBar(content: Text('Invite code copied!')),
                    );
                  },
                  icon: const Icon(Icons.copy, size: 18),
                  label: const Text('Copy Code'),
                ),
              ),
            ],
          ),
        ),
      );
    } catch (e) {
      _showError(e);
    }
  }

  void _showMembersSheet(Board board) {
    final currentUserId = ref.read(authProvider).user?.id;
    final isOwner = board.members.any(
      (m) => m.id == currentUserId && m.isOwner,
    );

    showStyledBottomSheet(
      context: context,
      builder: (sheetContext) => StyledBottomSheetContent(
        title: 'Members (${board.members.length})',
        showClose: true,
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            ...board.members.map(
              (member) => Padding(
                padding: const EdgeInsets.only(bottom: 8),
                child: Row(
                  children: [
                    UserAvatar(
                      imageUrl: member.avatarUrl.isNotEmpty
                          ? member.avatarUrl
                          : null,
                      initials: member.initials,
                      radius: 20,
                    ),
                    const SizedBox(width: 12),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            member.displayLabel,
                            style: AppTypography.bodyLarge.copyWith(
                              color: Theme.of(
                                sheetContext,
                              ).colorScheme.onSurface,
                            ),
                          ),
                          if (member.isOwner)
                            Text(
                              'Owner',
                              style: AppTypography.caption.copyWith(
                                color: Theme.of(
                                  sheetContext,
                                ).colorScheme.primary,
                              ),
                            ),
                        ],
                      ),
                    ),
                    if (isOwner &&
                        !member.isOwner &&
                        member.id != currentUserId)
                      IconButton(
                        icon: Icon(
                          Icons.person_remove_outlined,
                          size: 20,
                          color: Theme.of(sheetContext).colorScheme.error,
                        ),
                        onPressed: () async {
                          Navigator.pop(sheetContext);
                          try {
                            await ref
                                .read(boardActionsProvider)
                                .removeMember(widget.boardId, member.id);
                          } catch (e) {
                            _showError(e);
                          }
                        },
                      ),
                  ],
                ),
              ),
            ),
            const SizedBox(height: 16),
            SizedBox(
              width: double.infinity,
              child: OutlinedButton.icon(
                onPressed: () {
                  Navigator.pop(sheetContext);
                  _showActivityFeed();
                },
                icon: const Icon(Icons.history_outlined, size: 18),
                label: const Text('Activity'),
              ),
            ),
            const SizedBox(height: 8),
            if (isOwner)
              SizedBox(
                width: double.infinity,
                child: OutlinedButton.icon(
                  onPressed: () {
                    Navigator.pop(sheetContext);
                    _showInviteSheet();
                  },
                  icon: const Icon(Icons.person_add_outlined, size: 18),
                  label: const Text('Invite Members'),
                ),
              )
            else
              SizedBox(
                width: double.infinity,
                child: OutlinedButton.icon(
                  style: OutlinedButton.styleFrom(
                    foregroundColor: Theme.of(sheetContext).colorScheme.error,
                    side: BorderSide(
                      color: Theme.of(sheetContext).colorScheme.error,
                    ),
                  ),
                  onPressed: () async {
                    Navigator.pop(sheetContext);
                    try {
                      await ref
                          .read(boardActionsProvider)
                          .leaveBoard(widget.boardId);
                      if (mounted) context.go('/');
                    } catch (e) {
                      _showError(e);
                    }
                  },
                  icon: const Icon(Icons.logout, size: 18),
                  label: const Text('Leave Board'),
                ),
              ),
          ],
        ),
      ),
    );
  }

  Future<void> _saveGoal(int position, BuildContext sheetContext) async {
    final title = _goalTitleController.text.trim();
    final notes = _notesController.text.trim();
    final victories = _victoriesController.text.trim();
    final obstacles = _obstaclesController.text.trim();
    Navigator.pop(sheetContext);
    try {
      final actions = ref.read(boardActionsProvider);
      await actions.updateGoalTitle(widget.boardId, position, title);
      if (notes.isNotEmpty || victories.isNotEmpty || obstacles.isNotEmpty) {
        await actions.upsertReflection(
          widget.boardId,
          position,
          notes: notes.isEmpty ? null : notes,
          victories: victories.isEmpty ? null : victories,
          obstacles: obstacles.isEmpty ? null : obstacles,
        );
      }
    } catch (e) {
      _showError(e);
    }
  }

  Widget _buildReflectionField({
    required BuildContext context,
    required TextEditingController controller,
    required String hintText,
    required IconData prefixIcon,
    required ColorScheme colorScheme,
  }) {
    return StyledTextField(
      controller: controller,
      maxLines: 2,
      hintText: hintText,
      prefixIcon: prefixIcon,
    );
  }

  @override
  Widget build(BuildContext context) {
    final boardAsync = ref.watch(boardDetailProvider(widget.boardId));
    final colorScheme = Theme.of(context).colorScheme;

    return boardAsync.when(
      skipLoadingOnReload: true,
      loading: () => GradientMeshScaffold(
        body: const Center(child: CircularProgressIndicator()),
      ),
      error: (error, _) => Scaffold(
        body: Center(
          child: Column(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              const Icon(Icons.error_outline, size: 64),
              const SizedBox(height: 16),
              const Text('Failed to load board'),
              const SizedBox(height: 16),
              ElevatedButton(
                onPressed: () => context.go('/'),
                child: const Text('Go Home'),
              ),
            ],
          ),
        ),
      ),
      data: (board) {
        if (board.isShared) {
          final ws = ref.watch(boardWebSocketProvider(widget.boardId));
          _listenToWebSocket(ws);
        }
        return GradientMeshScaffold(
          body: Stack(
            children: [
              SafeArea(
                child: Column(
                  children: [
                    _buildHeader(board, colorScheme),
                    Expanded(
                      child: AnimatedSwitcher(
                        duration: const Duration(milliseconds: 300),
                        child: _viewMode == BoardViewMode.grid
                            ? _buildGridView(board)
                            : _buildVisionBoard(board, colorScheme),
                      ),
                    ),
                  ],
                ),
              ),
              Align(
                alignment: Alignment.topCenter,
                child: ConfettiWidget(
                  confettiController: _confettiController,
                  blastDirection: pi / 2,
                  emissionFrequency: 0.05,
                  numberOfParticles: 20,
                  maxBlastForce: 20,
                  minBlastForce: 5,
                  gravity: 0.2,
                  colors: AppColors.confettiColors,
                ),
              ),
            ],
          ),
        );
      },
    );
  }

  Widget _buildHeader(Board board, ColorScheme colorScheme) {
    final cat = BoardCategory.fromKey(board.category);
    final catColor = cat?.color ?? AppColors.gold;

    return Container(
      padding: const EdgeInsets.fromLTRB(8, 8, 16, 0),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              IconButton(
                onPressed: () => context.go('/'),
                icon: const Icon(Icons.arrow_back),
              ),
              Container(
                padding: const EdgeInsets.symmetric(
                  horizontal: 10,
                  vertical: 4,
                ),
                decoration: BoxDecoration(
                  color: board.isShared
                      ? Colors.green.withValues(alpha: 0.15)
                      : colorScheme.primary.withValues(alpha: 0.12),
                  borderRadius: BorderRadius.circular(12),
                ),
                child: Text(
                  board.isShared ? 'Shared' : 'Personal',
                  style: AppTypography.caption.copyWith(
                    color: board.isShared ? Colors.green : colorScheme.primary,
                    fontWeight: FontWeight.w600,
                  ),
                ),
              ),
              const Spacer(),
              if (board.isShared) ...[
                IconButton(
                  onPressed: _showInviteSheet,
                  icon: const Icon(Icons.person_add_outlined, size: 22),
                  tooltip: 'Invite',
                ),
                IconButton(
                  onPressed: () => _showMembersSheet(board),
                  icon: const Icon(Icons.group_outlined),
                  tooltip: 'Members',
                ),
              ],
              PopupMenuButton<String>(
                icon: const Icon(Icons.more_vert),
                tooltip: 'Board options',
                onSelected: (value) {
                  switch (value) {
                    case 'rename':
                      _showBoardRenameDialog(board);
                    case 'settings':
                      _showBoardSettingsDialog(board);
                    case 'default':
                      _setAsDefault(board.id);
                    case 'delete':
                      _confirmDeleteBoard(board.id);
                  }
                },
                itemBuilder: (context) {
                  final isOwner = board.members.any(
                    (m) => m.isOwner && m.id == ref.read(authProvider).user?.id,
                  );
                  return [
                    const PopupMenuItem(
                      value: 'rename',
                      child: ListTile(
                        leading: Icon(Icons.edit_outlined),
                        title: Text('Rename'),
                        contentPadding: EdgeInsets.zero,
                      ),
                    ),
                    if (board.isShared && isOwner)
                      const PopupMenuItem(
                        value: 'settings',
                        child: ListTile(
                          leading: Icon(Icons.tune_outlined),
                          title: Text('Board Settings'),
                          contentPadding: EdgeInsets.zero,
                        ),
                      ),
                    if (!board.isDefault)
                      const PopupMenuItem(
                        value: 'default',
                        child: ListTile(
                          leading: Icon(Icons.star_outline),
                          title: Text('Set as Default'),
                          contentPadding: EdgeInsets.zero,
                        ),
                      ),
                    const PopupMenuItem(
                      value: 'delete',
                      child: ListTile(
                        leading: Icon(Icons.delete_outline, color: Colors.red),
                        title: Text(
                          'Delete Board',
                          style: TextStyle(color: Colors.red),
                        ),
                        contentPadding: EdgeInsets.zero,
                      ),
                    ),
                  ];
                },
              ),
            ],
          ),
          Padding(
            padding: const EdgeInsets.fromLTRB(20, 12, 0, 8),
            child: Text(
              board.title,
              style: AppTypography.headlineLarge.copyWith(
                color: colorScheme.onSurface,
                letterSpacing: -0.3,
              ),
              maxLines: 3,
              overflow: TextOverflow.ellipsis,
            ),
          ),
          Padding(
            padding: const EdgeInsets.fromLTRB(20, 0, 16, 0),
            child: Text(
              [
                '${board.year}',
                if (cat != null) cat.label,
                '${board.gridSize}×${board.gridSize}',
              ].join('  ·  '),
              style: AppTypography.caption.copyWith(
                color: AppColors.textMutedLight,
                letterSpacing: 1.0,
                fontWeight: FontWeight.w500,
              ),
            ),
          ),
          if (board.goalCount > 0)
            Padding(
              padding: const EdgeInsets.fromLTRB(20, 10, 20, 0),
              child: Container(
                height: 6,
                decoration: BoxDecoration(
                  color: AppColors.surfaceLight,
                  borderRadius: BorderRadius.circular(3),
                ),
                clipBehavior: Clip.antiAlias,
                child: FractionallySizedBox(
                  alignment: Alignment.centerLeft,
                  widthFactor: (board.progressPercent / 100).clamp(0.0, 1.0),
                  child: Container(
                    decoration: BoxDecoration(
                      color: catColor.withValues(alpha: 0.7),
                      borderRadius: BorderRadius.circular(3),
                    ),
                  ),
                ),
              ),
            ),
          Padding(
            padding: const EdgeInsets.fromLTRB(20, 8, 8, 0),
            child: Row(
              children: [
                Expanded(
                  child: Row(
                    children: [
                      Text(
                        '${board.completedCount} of ${board.goalCount} complete',
                        style: AppTypography.bodySmall.copyWith(
                          color: colorScheme.onSurface.withValues(alpha: 0.6),
                          fontWeight: FontWeight.w500,
                        ),
                      ),
                      if (board.isShared && board.members.isNotEmpty) ...[
                        const SizedBox(width: 12),
                        _buildMemberAvatars(board.members, colorScheme),
                      ],
                    ],
                  ),
                ),
                _buildViewToggle(colorScheme),
              ],
            ),
          ),

          Padding(
            padding: const EdgeInsets.fromLTRB(20, 10, 20, 0),
            child: Container(
              height: 1,
              color: AppColors.cardBorderLight.withValues(alpha: 0.6),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildMemberAvatars(
    List<MemberInfo> members,
    ColorScheme colorScheme,
  ) {
    const maxShow = 3;
    final show = members.take(maxShow).toList();
    final extra = members.length - maxShow;

    return Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        SizedBox(
          width: show.length * 18.0 + 6,
          height: 22,
          child: Stack(
            children: [
              for (var i = 0; i < show.length; i++)
                Positioned(
                  left: i * 14.0,
                  child: UserAvatar(
                    imageUrl: show[i].avatarUrl.isNotEmpty
                        ? show[i].avatarUrl
                        : null,
                    initials: show[i].initials,
                    radius: 11,
                  ),
                ),
            ],
          ),
        ),
        if (extra > 0)
          Text(
            '+$extra',
            style: AppTypography.caption.copyWith(
              color: colorScheme.onSurface.withValues(alpha: 0.5),
              fontSize: 11,
            ),
          ),
      ],
    );
  }

  void _showActivityFeed() {
    showStyledBottomSheet(
      context: context,
      builder: (sheetContext) => Consumer(
        builder: (sheetContext, sheetRef, _) {
          final activity = sheetRef.watch(
            boardActivityProvider(widget.boardId),
          );
          return StyledBottomSheetContent(
            title: 'Activity',
            showClose: true,
            child: activity.when(
              loading: () => const SizedBox(
                height: 100,
                child: Center(child: CircularProgressIndicator()),
              ),
              error: (_, _) => const SizedBox(
                height: 100,
                child: Center(child: Text('Failed to load activity')),
              ),
              data: (page) {
                if (page.activities.isEmpty) {
                  return SizedBox(
                    height: 100,
                    child: Center(
                      child: Text(
                        'No activity yet',
                        style: AppTypography.bodySmall.copyWith(
                          color: Theme.of(
                            sheetContext,
                          ).colorScheme.onSurface.withValues(alpha: 0.5),
                        ),
                      ),
                    ),
                  );
                }
                return Column(
                  mainAxisSize: MainAxisSize.min,
                  children: page.activities.map((a) {
                    final userName = a.user?.displayLabel ?? 'Someone';
                    final icon = _activityIcon(a.actionType);
                    final desc = _activityDescription(a.actionType, userName);
                    final ago = _timeAgo(a.createdAt);

                    return Padding(
                      padding: const EdgeInsets.only(bottom: 12),
                      child: Row(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Icon(
                            icon,
                            size: 18,
                            color: Theme.of(sheetContext).colorScheme.primary,
                          ),
                          const SizedBox(width: 10),
                          Expanded(
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Text(
                                  desc,
                                  style: AppTypography.bodySmall.copyWith(
                                    color: Theme.of(
                                      sheetContext,
                                    ).colorScheme.onSurface,
                                  ),
                                ),
                                Text(
                                  ago,
                                  style: AppTypography.caption.copyWith(
                                    color: Theme.of(sheetContext)
                                        .colorScheme
                                        .onSurface
                                        .withValues(alpha: 0.4),
                                    fontSize: 11,
                                  ),
                                ),
                              ],
                            ),
                          ),
                        ],
                      ),
                    );
                  }).toList(),
                );
              },
            ),
          );
        },
      ),
    );
  }

  IconData _activityIcon(String actionType) {
    switch (actionType) {
      case 'goal_completed':
        return Icons.check_circle_outline;
      case 'member_joined':
        return Icons.person_add_outlined;
      case 'member_left':
        return Icons.person_remove_outlined;
      case 'reaction':
        return Icons.favorite_outline;
      default:
        return Icons.info_outline;
    }
  }

  String _activityDescription(String actionType, String userName) {
    switch (actionType) {
      case 'goal_completed':
        return '$userName completed a goal';
      case 'member_joined':
        return '$userName joined the board';
      case 'member_left':
        return '$userName left the board';
      case 'reaction':
        return '$userName reacted to a goal';
      default:
        return '$userName performed an action';
    }
  }

  String _timeAgo(DateTime date) {
    final diff = DateTime.now().difference(date);
    if (diff.inDays > 0) return '${diff.inDays}d ago';
    if (diff.inHours > 0) return '${diff.inHours}h ago';
    if (diff.inMinutes > 0) return '${diff.inMinutes}m ago';
    return 'Just now';
  }

  Widget _buildViewToggle(ColorScheme colorScheme) {
    return Container(
      decoration: BoxDecoration(
        color: colorScheme.surface.withValues(alpha: 0.5),
        borderRadius: BorderRadius.circular(8),
      ),
      padding: const EdgeInsets.all(4),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          _toggleButton(
            icon: Icons.grid_view_rounded,
            label: 'Grid',
            isSelected: _viewMode == BoardViewMode.grid,
            onTap: () => setState(() => _viewMode = BoardViewMode.grid),
            colorScheme: colorScheme,
          ),
          _toggleButton(
            icon: Icons.visibility_outlined,
            label: 'Vision',
            isSelected: _viewMode == BoardViewMode.vision,
            onTap: () => setState(() => _viewMode = BoardViewMode.vision),
            colorScheme: colorScheme,
          ),
        ],
      ),
    );
  }

  Widget _toggleButton({
    required IconData icon,
    required String label,
    required bool isSelected,
    required VoidCallback onTap,
    required ColorScheme colorScheme,
  }) {
    return GestureDetector(
      onTap: onTap,
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
        decoration: BoxDecoration(
          color: isSelected ? colorScheme.surface : Colors.transparent,
          borderRadius: BorderRadius.circular(6),
          boxShadow: isSelected
              ? [
                  BoxShadow(
                    color: Colors.black.withValues(alpha: 0.1),
                    blurRadius: 4,
                  ),
                ]
              : null,
        ),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(icon, size: 16, color: colorScheme.onSurface),
            const SizedBox(width: 4),
            Text(
              label,
              style: AppTypography.labelSmall.copyWith(
                color: colorScheme.onSurface,
              ),
            ),
          ],
        ),
      ),
    );
  }

  static const _dailyQuotes = [
    'The secret of getting ahead is getting started.',
    'A goal without a plan is just a wish.',
    'Small steps every day lead to big changes.',
    'Progress, not perfection.',
    'What you do today matters.',
    'Dream it. Plan it. Do it.',
    'Your future self will thank you.',
    'One goal at a time, one day at a time.',
    'Discipline is choosing what you want most over what you want now.',
    'The best time to start was yesterday. The next best time is now.',
    'Focus on the step in front of you, not the whole staircase.',
    'You don\'t have to be great to start, but you have to start to be great.',
    'Consistency beats intensity.',
    'Every accomplishment starts with the decision to try.',
    'Be stubborn about your goals, flexible about your methods.',
    'Little by little, a little becomes a lot.',
    'Today\'s effort is tomorrow\'s result.',
    'Set the goal. Make a plan. Get to work.',
    'Success is the sum of small efforts repeated daily.',
    'What gets measured gets done.',
    'The only bad goal is no goal at all.',
    'You are one decision away from a completely different life.',
    'Push yourself, because no one else is going to do it for you.',
    'Stay patient and trust the journey.',
    'Great things never come from comfort zones.',
    'It always seems impossible until it\'s done.',
    'Don\'t count the days, make the days count.',
    'Your limitation—it\'s only your imagination.',
    'Wake up with determination, go to bed with satisfaction.',
    'Action is the foundational key to all success.',
    'The harder you work for something, the greater you\'ll feel when you achieve it.',
  ];

  Widget _buildGridView(Board board) {
    final boardIsEmpty = board.goals.every((g) => g.isEmpty);
    final inProgressCount = board.goals.where((g) => g.isInProgress).length;
    final filledCount = board.goals.where((g) => !g.isEmpty).length;
    final dayOfYear = DateTime.now()
        .difference(DateTime(DateTime.now().year))
        .inDays;
    final quote = _dailyQuotes[dayOfYear % _dailyQuotes.length];

    return Column(
      key: const ValueKey('grid'),
      children: [
        if (boardIsEmpty)
          AnimatedContainer(
            duration: const Duration(milliseconds: 300),
            margin: const EdgeInsets.fromLTRB(20, 8, 20, 0),
            padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
            decoration: BoxDecoration(
              color: AppColors.surfaceLight,
              borderRadius: BorderRadius.circular(12),
              border: Border.all(color: AppColors.cardBorderLight),
            ),
            child: Row(
              children: [
                Icon(
                  Icons.edit_note_rounded,
                  size: 18,
                  color: AppColors.textMutedLight,
                ),
                const SizedBox(width: 10),
                Expanded(
                  child: Text(
                    'Tap any cell to begin writing your goals',
                    style: GoogleFonts.playfairDisplay(
                      fontSize: 13,
                      fontStyle: FontStyle.italic,
                      color: AppColors.textSecondaryLight,
                    ),
                  ),
                ),
              ],
            ),
          ),
        if (!boardIsEmpty)
          Padding(
            padding: const EdgeInsets.fromLTRB(24, 6, 24, 0),
            child: Text(
              '"$quote"',
              style: GoogleFonts.playfairDisplay(
                fontSize: 13,
                fontStyle: FontStyle.italic,
                color: AppColors.textMutedLight,
                height: 1.4,
              ),
              textAlign: TextAlign.center,
              maxLines: 2,
              overflow: TextOverflow.ellipsis,
            ),
          ),
        Expanded(
          child: Center(
            child: SingleChildScrollView(
              padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
              child: ConstrainedBox(
                constraints: const BoxConstraints(maxWidth: 500),
                child: Container(
                  padding: const EdgeInsets.all(8),
                  decoration: BoxDecoration(
                    color: AppColors.surfaceLight.withValues(alpha: 0.4),
                    borderRadius: BorderRadius.circular(16),
                    border: Border.all(
                      color: AppColors.cardBorderLight.withValues(alpha: 0.3),
                    ),
                  ),
                  child: Hero(
                    tag: 'board-grid-${board.id}',
                    child: GoalGrid(
                      goals: board.goals,
                      gridSize: board.gridSize,
                      requireVotes:
                          board.requireVotes && board.members.length >= 2,
                      voteThreshold: board.voteThreshold,
                      onCellTap: (index) {
                        HapticFeedback.lightImpact();
                        _showGoalDialog(board, index);
                      },
                      onCellLongPress: (index) {
                        final goal = board.goals[index];
                        if (goal.isEmpty) return;
                        HapticFeedback.mediumImpact();
                        _showGoalQuickActions(board, index);
                      },
                    ),
                  ),
                ),
              ),
            ),
          ),
        ),
        if (!boardIsEmpty)
          _buildBelowGridSummary(board, inProgressCount, filledCount),
      ],
    );
  }

  Widget _buildBelowGridSummary(
    Board board,
    int inProgressCount,
    int filledCount,
  ) {
    final emptySlots = board.goalCount - filledCount;
    final parts = <String>[];
    if (inProgressCount > 0) {
      parts.add('$inProgressCount in progress');
    }
    if (emptySlots > 0) {
      parts.add('$emptySlots cells open');
    }
    if (board.completedCount > 0 && inProgressCount == 0 && emptySlots == 0) {
      parts.add('All goals assigned');
    }
    final summaryText = parts.isNotEmpty ? parts.join('  ·  ') : '';

    return Padding(
      padding: const EdgeInsets.fromLTRB(20, 4, 20, 8),
      child: Column(
        children: [
          if (summaryText.isNotEmpty)
            Text(
              summaryText,
              style: AppTypography.caption.copyWith(
                color: AppColors.textMutedLight,
                letterSpacing: 0.3,
              ),
              textAlign: TextAlign.center,
            ),
          Consumer(
            builder: (context, ref, _) {
              final activityAsync = ref.watch(
                boardActivityProvider(widget.boardId),
              );
              return activityAsync.when(
                loading: () => const SizedBox.shrink(),
                error: (_, _) => const SizedBox.shrink(),
                data: (page) {
                  if (page.activities.isEmpty) return const SizedBox.shrink();
                  final latest = page.activities.first;
                  final who = latest.user?.displayLabel ?? 'Someone';
                  final action = _activityDescription(latest.actionType, who);
                  final ago = _timeAgo(latest.createdAt);
                  return Padding(
                    padding: const EdgeInsets.only(top: 4),
                    child: Text(
                      '$action · $ago',
                      style: AppTypography.caption.copyWith(
                        color: AppColors.textMutedLight.withValues(alpha: 0.7),
                        fontSize: 10,
                      ),
                      textAlign: TextAlign.center,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                    ),
                  );
                },
              );
            },
          ),
        ],
      ),
    );
  }

  Widget _buildVisionBoard(Board board, ColorScheme colorScheme) {
    final completedGoals = board.goals.where((g) => g.isCompleted).toList();

    if (completedGoals.isEmpty) {
      return Center(
        key: const ValueKey('vision'),
        child: Padding(
          padding: const EdgeInsets.all(40),
          child: Column(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              Icon(
                Icons.collections_outlined,
                size: 64,
                color: colorScheme.onSurface.withValues(alpha: 0.3),
              ),
              const SizedBox(height: 16),
              Text(
                'No completed goals yet',
                style: AppTypography.headlineSmall.copyWith(
                  color: colorScheme.onSurface,
                ),
              ),
              const SizedBox(height: 8),
              Text(
                'Complete goals to see them displayed here as beautiful cards.',
                style: AppTypography.bodyMedium.copyWith(
                  color: colorScheme.onSurface.withValues(alpha: 0.6),
                ),
                textAlign: TextAlign.center,
              ),
            ],
          ),
        ),
      );
    }

    return GridView.builder(
      key: const ValueKey('vision'),
      padding: const EdgeInsets.all(20),
      gridDelegate: const SliverGridDelegateWithFixedCrossAxisCount(
        crossAxisCount: 2,
        crossAxisSpacing: 20,
        mainAxisSpacing: 24,
        childAspectRatio: 0.8,
      ),
      itemCount: completedGoals.length,
      itemBuilder: (context, index) {
        final goal = completedGoals[index];
        return _buildVisionCard(board, goal, colorScheme, index);
      },
    );
  }

  Widget _buildVisionCard(
    Board board,
    Goal goal,
    ColorScheme colorScheme,
    int index,
  ) {
    const angles = <double>[-0.04, 0.03, -0.025, 0.045, -0.02, 0.035];
    final angle = angles[index % angles.length];

    final boardMemory = goal.memories.where((m) => m.isBoardImage).firstOrNull;
    final boardImageUrl = boardMemory?.imageUrl ?? goal.imageUrl ?? '';
    final caption = boardMemory != null && boardMemory.label.isNotEmpty
        ? boardMemory.label
        : goal.title ?? 'Goal';

    final hasPhoto = boardImageUrl.isNotEmpty;
    final hasIcon = goal.icon != null && goal.icon!.isNotEmpty;

    String formattedDate = '';
    if (goal.completedAt != null) {
      const months = [
        'JAN',
        'FEB',
        'MAR',
        'APR',
        'MAY',
        'JUN',
        'JUL',
        'AUG',
        'SEP',
        'OCT',
        'NOV',
        'DEC',
      ];
      formattedDate =
          '${months[goal.completedAt!.month - 1]} ${goal.completedAt!.day}';
    }

    return GestureDetector(
      onTap: () => _showGoalDialog(board, goal.position),
      child: Transform.rotate(
        angle: angle,
        child: Container(
          decoration: BoxDecoration(
            color: const Color(0xFFFFFCF7),
            borderRadius: BorderRadius.circular(6),
            boxShadow: [
              BoxShadow(
                color: const Color(0xFF9C8A7A).withValues(alpha: 0.18),
                blurRadius: 10,
                offset: const Offset(2, 4),
              ),
            ],
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Expanded(
                child: Container(
                  margin: const EdgeInsets.fromLTRB(10, 10, 10, 0),
                  clipBehavior: Clip.antiAlias,
                  decoration: BoxDecoration(
                    borderRadius: BorderRadius.circular(3),
                    color: AppColors.surfaceLight,
                  ),
                  child: hasPhoto
                      ? _buildVisionCardPhoto(boardImageUrl)
                      : Center(
                          child: hasIcon
                              ? Text(
                                  goal.icon!,
                                  style: const TextStyle(fontSize: 40),
                                )
                              : Icon(
                                  Icons.check_circle,
                                  size: 40,
                                  color: AppColors.textMutedLight,
                                ),
                        ),
                ),
              ),
              Padding(
                padding: const EdgeInsets.fromLTRB(10, 8, 10, 10),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      caption,
                      style: GoogleFonts.playfairDisplay(
                        fontSize: 13,
                        fontWeight: FontWeight.w500,
                        fontStyle: FontStyle.italic,
                        color: AppColors.textPrimaryLight,
                      ),
                      maxLines: 2,
                      overflow: TextOverflow.ellipsis,
                    ),
                    const SizedBox(height: 4),
                    Row(
                      children: [
                        if (formattedDate.isNotEmpty)
                          Text(
                            formattedDate,
                            style: AppTypography.caption.copyWith(
                              color: AppColors.textMutedLight,
                              fontSize: 10,
                              letterSpacing: 0.5,
                            ),
                          ),
                        const Spacer(),
                        const Icon(
                          Icons.check_circle,
                          size: 13,
                          color: Color(0xFF7CA982),
                        ),
                      ],
                    ),
                  ],
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildVisionCardPhoto(String imageUrl) {
    final fullUrl = imageUrl.startsWith('http')
        ? imageUrl
        : '${ApiConstants.baseUrl}$imageUrl';
    return CachedNetworkImage(
      imageUrl: fullUrl,
      fit: BoxFit.cover,
      width: double.infinity,
      placeholder: (_, _) => Container(
        color: Colors.grey.shade200,
        child: const Center(child: CircularProgressIndicator(strokeWidth: 2)),
      ),
      errorWidget: (_, _, _) => Container(
        color: Colors.grey.shade200,
        child: const Icon(Icons.broken_image_outlined, size: 32),
      ),
    );
  }

  void _showBoardRenameDialog(Board board) {
    final controller = TextEditingController(text: board.title);
    String? errorText;
    showStyledBottomSheet(
      context: context,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setModalState) => StyledBottomSheetContent(
          title: 'Rename Board',
          showClose: true,
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              StyledTextField(
                controller: controller,
                autofocus: true,
                labelText: 'Board Name',
                prefixIcon: Icons.edit_outlined,
                onChanged: (_) {
                  if (errorText != null) {
                    setModalState(() => errorText = null);
                  }
                },
              ),
              if (errorText != null)
                Padding(
                  padding: const EdgeInsets.only(top: 6, left: 4),
                  child: Align(
                    alignment: Alignment.centerLeft,
                    child: Text(
                      errorText!,
                      style: TextStyle(
                        color: Theme.of(context).colorScheme.error,
                        fontSize: 12,
                      ),
                    ),
                  ),
                ),
              const SizedBox(height: 20),
              GradientButton(
                label: 'Rename',
                onPressed: () async {
                  final newTitle = controller.text.trim();
                  if (newTitle.isEmpty) {
                    setModalState(() => errorText = 'Name cannot be empty');
                    return;
                  }
                  Navigator.pop(ctx);
                  await ref
                      .read(boardActionsProvider)
                      .renameBoard(board.id, newTitle);
                },
              ),
            ],
          ),
        ),
      ),
    ).whenComplete(controller.dispose);
  }

  void _showBoardSettingsDialog(Board board) {
    var requireVotes = board.requireVotes;
    var voteThreshold = board.voteThreshold;
    final memberCount = board.members.length;

    showStyledBottomSheet(
      context: context,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setModalState) => StyledBottomSheetContent(
          title: 'Board Settings',
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              if (memberCount < 2)
                Padding(
                  padding: const EdgeInsets.symmetric(vertical: 12),
                  child: Text(
                    'Add more members to enable voting',
                    style: AppTypography.bodySmall.copyWith(
                      color: Theme.of(
                        context,
                      ).colorScheme.onSurface.withValues(alpha: 0.5),
                    ),
                  ),
                )
              else ...[
                SwitchListTile(
                  title: const Text('Require votes to complete goals'),
                  subtitle: const Text(
                    'Members must approve before a goal can be marked complete',
                  ),
                  value: requireVotes,
                  onChanged: (val) => setModalState(() => requireVotes = val),
                  contentPadding: EdgeInsets.zero,
                ),
                if (requireVotes) ...[
                  const SizedBox(height: 8),
                  Row(
                    children: [
                      const Text('Approvals needed: '),
                      Text(
                        '$voteThreshold',
                        style: const TextStyle(fontWeight: FontWeight.bold),
                      ),
                    ],
                  ),
                  Slider(
                    value: voteThreshold.toDouble(),
                    min: 1,
                    max: memberCount.clamp(2, 10).toDouble(),
                    divisions: (memberCount.clamp(2, 10) - 1).toInt(),
                    label: '$voteThreshold',
                    onChanged: (val) =>
                        setModalState(() => voteThreshold = val.round()),
                  ),
                ],
              ],
              const SizedBox(height: 16),
              SizedBox(
                width: double.infinity,
                child: ElevatedButton(
                  onPressed: () async {
                    Navigator.pop(ctx);
                    try {
                      await ref
                          .read(boardActionsProvider)
                          .updateBoardVoteSettings(
                            board.id,
                            requireVotes,
                            voteThreshold,
                          );
                    } catch (_) {
                      if (mounted) {
                        ScaffoldMessenger.of(context).showSnackBar(
                          const SnackBar(
                            content: Text('Failed to update settings'),
                          ),
                        );
                      }
                    }
                  },
                  child: const Text('Save'),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Future<void> _setAsDefault(String boardId) async {
    await ref.read(boardActionsProvider).setDefaultBoard(boardId);
    if (mounted) {
      ScaffoldMessenger.of(
        context,
      ).showSnackBar(const SnackBar(content: Text('Set as default board')));
    }
  }

  void _confirmDeleteBoard(String boardId) {
    showDialog(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Delete Board?'),
        content: const Text(
          'This action cannot be undone. All goals will be deleted.',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx),
            child: const Text('Cancel'),
          ),
          ElevatedButton(
            style: ElevatedButton.styleFrom(
              backgroundColor: Theme.of(context).colorScheme.error,
            ),
            onPressed: () async {
              Navigator.pop(ctx);
              await ref.read(boardActionsProvider).deleteBoard(boardId);
              if (mounted) context.go('/');
            },
            child: const Text('Delete'),
          ),
        ],
      ),
    );
  }
}

class _ReactionRow extends ConsumerStatefulWidget {
  final String goalId;
  final ProviderListenable<BoardActions> boardActionsProvider;

  const _ReactionRow({
    required this.goalId,
    required this.boardActionsProvider,
  });

  @override
  ConsumerState<_ReactionRow> createState() => _ReactionRowState();
}

class _ReactionRowState extends ConsumerState<_ReactionRow> {
  static const _reactions = [
    ('fire', '🔥'),
    ('heart', '❤️'),
    ('clap', '👏'),
    ('star', '⭐'),
  ];

  String? _selectedType;

  @override
  Widget build(BuildContext context) {
    final colorScheme = Theme.of(context).colorScheme;
    return Row(
      mainAxisAlignment: MainAxisAlignment.center,
      children: _reactions.map((r) {
        final isSelected = _selectedType == r.$1;
        return Padding(
          padding: const EdgeInsets.symmetric(horizontal: 6),
          child: GestureDetector(
            onTap: () async {
              try {
                final result = await ref
                    .read(widget.boardActionsProvider)
                    .addReaction(widget.goalId, r.$1);
                if (mounted) {
                  final action = result['action'] as String?;
                  setState(() {
                    _selectedType = action == 'added' ? r.$1 : null;
                  });
                }
              } catch (_) {}
            },
            child: Container(
              padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
              decoration: BoxDecoration(
                color: isSelected
                    ? colorScheme.primary.withValues(alpha: 0.1)
                    : colorScheme.onSurface.withValues(alpha: 0.05),
                borderRadius: BorderRadius.circular(20),
                border: Border.all(
                  color: isSelected
                      ? colorScheme.primary.withValues(alpha: 0.3)
                      : Colors.transparent,
                ),
              ),
              child: Text(r.$2, style: const TextStyle(fontSize: 20)),
            ),
          ),
        );
      }).toList(),
    );
  }
}

class _CommentsSection extends ConsumerStatefulWidget {
  final String goalId;

  const _CommentsSection({required this.goalId});

  @override
  ConsumerState<_CommentsSection> createState() => _CommentsSectionState();
}

class _CommentsSectionState extends ConsumerState<_CommentsSection> {
  final _controller = TextEditingController();
  bool _isSubmitting = false;

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  Future<void> _submit() async {
    final text = _controller.text.trim();
    if (text.isEmpty || _isSubmitting) return;

    setState(() => _isSubmitting = true);
    try {
      await ref.read(boardActionsProvider).addComment(widget.goalId, text);
      _controller.clear();
    } catch (_) {
      if (mounted) {
        ScaffoldMessenger.of(
          context,
        ).showSnackBar(const SnackBar(content: Text('Failed to add comment')));
      }
    } finally {
      if (mounted) setState(() => _isSubmitting = false);
    }
  }

  String _formatTime(DateTime dt) {
    final diff = DateTime.now().difference(dt);
    if (diff.inMinutes < 1) return 'just now';
    if (diff.inMinutes < 60) return '${diff.inMinutes}m ago';
    if (diff.inHours < 24) return '${diff.inHours}h ago';
    if (diff.inDays < 7) return '${diff.inDays}d ago';
    return '${dt.month}/${dt.day}';
  }

  @override
  Widget build(BuildContext context) {
    final commentsAsync = ref.watch(goalCommentsProvider(widget.goalId));
    final colorScheme = Theme.of(context).colorScheme;
    final currentUserId = ref.watch(authProvider).user?.id;

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Row(
          children: [
            Icon(
              Icons.chat_bubble_outline,
              size: 16,
              color: colorScheme.primary,
            ),
            const SizedBox(width: 6),
            Text(
              'Comments',
              style: AppTypography.bodyMedium.copyWith(
                fontWeight: FontWeight.w600,
                color: colorScheme.primary,
              ),
            ),
            const SizedBox(width: 8),
            commentsAsync.when(
              data: (comments) => comments.isEmpty
                  ? const SizedBox.shrink()
                  : Container(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 6,
                        vertical: 2,
                      ),
                      decoration: BoxDecoration(
                        color: colorScheme.primaryContainer,
                        borderRadius: BorderRadius.circular(10),
                      ),
                      child: Text(
                        '${comments.length}',
                        style: AppTypography.bodySmall.copyWith(
                          color: colorScheme.onPrimaryContainer,
                          fontWeight: FontWeight.w600,
                        ),
                      ),
                    ),
              loading: () => const SizedBox.shrink(),
              error: (_, _) => const SizedBox.shrink(),
            ),
          ],
        ),
        const SizedBox(height: 12),
        Row(
          children: [
            Expanded(
              child: StyledTextField(
                controller: _controller,
                maxLines: 1,
                hintText: 'Add a comment...',
                prefixIcon: Icons.comment_outlined,
              ),
            ),
            const SizedBox(width: 8),
            IconButton(
              onPressed: _isSubmitting ? null : _submit,
              icon: _isSubmitting
                  ? const SizedBox(
                      width: 20,
                      height: 20,
                      child: CircularProgressIndicator(strokeWidth: 2),
                    )
                  : Icon(Icons.send, color: colorScheme.primary),
            ),
          ],
        ),
        const SizedBox(height: 12),
        commentsAsync.when(
          data: (comments) {
            if (comments.isEmpty) {
              return Padding(
                padding: const EdgeInsets.symmetric(vertical: 8),
                child: Text(
                  'No comments yet. Be the first!',
                  style: AppTypography.bodySmall.copyWith(
                    color: colorScheme.onSurface.withValues(alpha: 0.5),
                    fontStyle: FontStyle.italic,
                  ),
                ),
              );
            }
            return Column(
              children: comments.map((comment) {
                final isOwn = comment.userId == currentUserId;
                return Padding(
                  padding: const EdgeInsets.only(bottom: 10),
                  child: Row(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      UserAvatar(
                        initials: comment.user?.initials ?? '?',
                        imageUrl: comment.user?.avatarUrl,
                        radius: 14,
                      ),
                      const SizedBox(width: 8),
                      Expanded(
                        child: Container(
                          padding: const EdgeInsets.all(10),
                          decoration: BoxDecoration(
                            color: colorScheme.surfaceContainerHighest,
                            borderRadius: BorderRadius.circular(12),
                          ),
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Row(
                                children: [
                                  Text(
                                    comment.user?.displayLabel ?? 'Unknown',
                                    style: AppTypography.bodySmall.copyWith(
                                      fontWeight: FontWeight.w600,
                                    ),
                                  ),
                                  const SizedBox(width: 6),
                                  Text(
                                    _formatTime(comment.createdAt),
                                    style: AppTypography.bodySmall.copyWith(
                                      color: colorScheme.onSurface.withValues(
                                        alpha: 0.5,
                                      ),
                                      fontSize: 11,
                                    ),
                                  ),
                                ],
                              ),
                              const SizedBox(height: 4),
                              Text(
                                comment.text,
                                style: AppTypography.bodySmall,
                              ),
                            ],
                          ),
                        ),
                      ),
                      if (isOwn)
                        IconButton(
                          icon: Icon(
                            Icons.delete_outline,
                            size: 16,
                            color: colorScheme.onSurface.withValues(alpha: 0.4),
                          ),
                          padding: EdgeInsets.zero,
                          constraints: const BoxConstraints(),
                          onPressed: () async {
                            try {
                              await ref
                                  .read(boardActionsProvider)
                                  .deleteComment(widget.goalId, comment.id);
                            } catch (_) {
                              if (mounted) {
                                ScaffoldMessenger.of(context).showSnackBar(
                                  const SnackBar(
                                    content: Text('Failed to delete comment'),
                                  ),
                                );
                              }
                            }
                          },
                        ),
                    ],
                  ),
                );
              }).toList(),
            );
          },
          loading: () => const Center(
            child: Padding(
              padding: EdgeInsets.all(16),
              child: SizedBox(
                width: 20,
                height: 20,
                child: CircularProgressIndicator(strokeWidth: 2),
              ),
            ),
          ),
          error: (_, _) => Text(
            'Failed to load comments',
            style: AppTypography.bodySmall.copyWith(color: colorScheme.error),
          ),
        ),
      ],
    );
  }
}

class _PerspectivesSection extends ConsumerStatefulWidget {
  final String goalId;

  const _PerspectivesSection({required this.goalId});

  @override
  ConsumerState<_PerspectivesSection> createState() =>
      _PerspectivesSectionState();
}

class _PerspectivesSectionState extends ConsumerState<_PerspectivesSection> {
  final _controller = TextEditingController();
  bool _isSubmitting = false;

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  String _formatTime(DateTime dt) {
    final diff = DateTime.now().difference(dt);
    if (diff.inMinutes < 1) return 'just now';
    if (diff.inMinutes < 60) return '${diff.inMinutes}m ago';
    if (diff.inHours < 24) return '${diff.inHours}h ago';
    if (diff.inDays < 7) return '${diff.inDays}d ago';
    return '${dt.month}/${dt.day}';
  }

  Future<void> _submit() async {
    final text = _controller.text.trim();
    if (text.isEmpty || _isSubmitting) return;
    setState(() => _isSubmitting = true);
    try {
      await ref.read(boardsApiProvider).upsertPerspective(widget.goalId, text);
      ref.invalidate(goalPerspectivesProvider(widget.goalId));
    } catch (_) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('Failed to save perspective')),
        );
      }
    } finally {
      if (mounted) setState(() => _isSubmitting = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final perspectivesAsync =
        ref.watch(goalPerspectivesProvider(widget.goalId));
    final colorScheme = Theme.of(context).colorScheme;
    final currentUserId = ref.watch(authProvider).user?.id;

    // Pre-fill own perspective text when data loads
    perspectivesAsync.whenData((list) {
      final mine = list.where((p) => p.userId == currentUserId).firstOrNull;
      if (mine != null && _controller.text.isEmpty) {
        _controller.text = mine.text;
      }
    });

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Row(
          children: [
            Icon(Icons.groups_outlined, size: 16, color: colorScheme.primary),
            const SizedBox(width: 6),
            Text(
              'Perspectives',
              style: AppTypography.bodyMedium.copyWith(
                fontWeight: FontWeight.w600,
                color: colorScheme.primary,
              ),
            ),
          ],
        ),
        const SizedBox(height: 12),

        // Others' perspectives
        perspectivesAsync.when(
          data: (perspectives) {
            final others =
                perspectives.where((p) => p.userId != currentUserId).toList();
            if (others.isEmpty) {
              return Padding(
                padding: const EdgeInsets.only(bottom: 12),
                child: Text(
                  'No perspectives yet. Share yours below!',
                  style: AppTypography.bodySmall.copyWith(
                    color: colorScheme.onSurface.withValues(alpha: 0.5),
                    fontStyle: FontStyle.italic,
                  ),
                ),
              );
            }
            return Column(
              children: others.map((p) {
                return Padding(
                  padding: const EdgeInsets.only(bottom: 10),
                  child: Row(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      UserAvatar(
                        initials: p.user?.initials ?? '?',
                        imageUrl: p.user?.avatarUrl,
                        radius: 14,
                      ),
                      const SizedBox(width: 8),
                      Expanded(
                        child: Container(
                          padding: const EdgeInsets.all(10),
                          decoration: BoxDecoration(
                            color: colorScheme.surfaceContainerHighest,
                            borderRadius: BorderRadius.circular(12),
                          ),
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Row(
                                children: [
                                  Text(
                                    p.user?.displayLabel ?? 'Unknown',
                                    style: AppTypography.bodySmall.copyWith(
                                      fontWeight: FontWeight.w600,
                                    ),
                                  ),
                                  const SizedBox(width: 6),
                                  Text(
                                    _formatTime(p.createdAt),
                                    style: AppTypography.bodySmall.copyWith(
                                      color: colorScheme.onSurface
                                          .withValues(alpha: 0.5),
                                      fontSize: 11,
                                    ),
                                  ),
                                ],
                              ),
                              const SizedBox(height: 4),
                              Text(p.text, style: AppTypography.bodySmall),
                            ],
                          ),
                        ),
                      ),
                    ],
                  ),
                );
              }).toList(),
            );
          },
          loading: () => const Padding(
            padding: EdgeInsets.symmetric(vertical: 8),
            child: SizedBox(
              width: 20,
              height: 20,
              child: CircularProgressIndicator(strokeWidth: 2),
            ),
          ),
          error: (_, _) => Text(
            'Failed to load perspectives',
            style: AppTypography.bodySmall.copyWith(color: colorScheme.error),
          ),
        ),

        const SizedBox(height: 8),
        Text(
          'YOUR PERSPECTIVE',
          style: AppTypography.labelSmall.copyWith(
            letterSpacing: 1.5,
            fontWeight: FontWeight.w700,
            color: colorScheme.onSurface.withValues(alpha: 0.4),
          ),
        ),
        const SizedBox(height: 8),
        StyledTextField(
          controller: _controller,
          maxLines: 3,
          hintText: 'What are your thoughts on this goal?',
        ),
        const SizedBox(height: 8),
        SizedBox(
          width: double.infinity,
          child: ElevatedButton(
            onPressed: _isSubmitting ? null : _submit,
            style: ElevatedButton.styleFrom(
              backgroundColor: colorScheme.primary,
              foregroundColor: colorScheme.onPrimary,
              elevation: 0,
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(12),
              ),
            ),
            child: _isSubmitting
                ? const SizedBox(
                    width: 18,
                    height: 18,
                    child: CircularProgressIndicator(
                        strokeWidth: 2, color: Colors.white),
                  )
                : const Text('Share Perspective'),
          ),
        ),
      ],
    );
  }
}

class _ApprovalsSection extends ConsumerWidget {
  final String goalId;
  final String boardId;
  final int voteThreshold;
  final bool isCompleted;

  const _ApprovalsSection({
    required this.goalId,
    required this.boardId,
    required this.voteThreshold,
    required this.isCompleted,
  });

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final votesAsync = ref.watch(goalVotesProvider(goalId));
    final colorScheme = Theme.of(context).colorScheme;
    final currentUserId = ref.watch(authProvider).user?.id ?? '';

    return votesAsync.when(
      data: (votes) {
        final voteCount = votes.length;
        final userVoted = votes.any((v) => v.userId == currentUserId);
        final met = voteCount >= voteThreshold;

        return Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Padding(
              padding: const EdgeInsets.only(bottom: 10),
              child: Row(
                children: [
                  Icon(
                    met ? Icons.how_to_vote : Icons.how_to_vote_outlined,
                    size: 14,
                    color: met
                        ? colorScheme.primary
                        : colorScheme.onSurface.withValues(alpha: 0.5),
                  ),
                  const SizedBox(width: 6),
                  Text(
                    '$voteCount of $voteThreshold approval${voteThreshold == 1 ? '' : 's'}',
                    style: AppTypography.bodySmall.copyWith(
                      color: met
                          ? colorScheme.primary
                          : colorScheme.onSurface.withValues(alpha: 0.6),
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                  if (met) ...[
                    const SizedBox(width: 6),
                    Icon(
                      Icons.check_circle,
                      size: 14,
                      color: colorScheme.primary,
                    ),
                  ],
                ],
              ),
            ),
            if (votes.isNotEmpty)
              Wrap(
                spacing: 6,
                runSpacing: 4,
                children: votes.map((v) {
                  final name = v.user != null && v.user!.displayName.isNotEmpty
                      ? v.user!.displayName
                      : (v.user?.name ?? 'User');
                  return Chip(
                    avatar: CircleAvatar(
                      radius: 10,
                      backgroundColor: colorScheme.primaryContainer,
                      child: Text(
                        name.isNotEmpty ? name[0].toUpperCase() : '?',
                        style: TextStyle(
                          fontSize: 9,
                          color: colorScheme.onPrimaryContainer,
                          fontWeight: FontWeight.bold,
                        ),
                      ),
                    ),
                    label: Text(name, style: const TextStyle(fontSize: 12)),
                    padding: EdgeInsets.zero,
                    materialTapTargetSize: MaterialTapTargetSize.shrinkWrap,
                    visualDensity: VisualDensity.compact,
                  );
                }).toList(),
              ),
            const SizedBox(height: 10),
            if (!isCompleted)
              SizedBox(
                width: double.infinity,
                child: OutlinedButton.icon(
                  onPressed: () async {
                    try {
                      await ref
                          .read(boardActionsProvider)
                          .toggleVote(goalId, boardId);
                    } catch (e) {
                      if (context.mounted) {
                        ScaffoldMessenger.of(context).showSnackBar(
                          const SnackBar(
                            content: Text('Failed to update vote'),
                          ),
                        );
                      }
                    }
                  },
                  icon: Icon(
                    userVoted ? Icons.thumb_up : Icons.thumb_up_outlined,
                    size: 16,
                  ),
                  label: Text(userVoted ? 'Unapprove' : 'Approve'),
                  style: OutlinedButton.styleFrom(
                    foregroundColor: userVoted
                        ? colorScheme.primary
                        : colorScheme.onSurface.withValues(alpha: 0.7),
                    side: BorderSide(
                      color: userVoted
                          ? colorScheme.primary
                          : colorScheme.onSurface.withValues(alpha: 0.2),
                    ),
                  ),
                ),
              ),
          ],
        );
      },
      loading: () => const Padding(
        padding: EdgeInsets.symmetric(vertical: 8),
        child: SizedBox(
          width: 18,
          height: 18,
          child: CircularProgressIndicator(strokeWidth: 2),
        ),
      ),
      error: (_, _) => const SizedBox.shrink(),
    );
  }
}

const _moodColors = {
  'sage': Color(0xFF7CA982),
  'terracotta': Color(0xFFBF6B52),
  'slate': Color(0xFF6B8CAE),
  'sunrise': Color(0xFFD4A847),
};

Color _moodColor(String? mood, ColorScheme colorScheme) {
  if (mood == null) return colorScheme.primary.withValues(alpha: 0.65);
  return (_moodColors[mood] ?? colorScheme.primary).withValues(alpha: 0.85);
}

class _MoodPicker extends StatelessWidget {
  final String? currentMood;
  final void Function(String?) onMoodSelected;

  const _MoodPicker({required this.currentMood, required this.onMoodSelected});

  @override
  Widget build(BuildContext context) {
    final moods = [
      ('sage', const Color(0xFF7CA982), 'Sage'),
      ('terracotta', const Color(0xFFBF6B52), 'Terracotta'),
      ('slate', const Color(0xFF6B8CAE), 'Slate'),
      ('sunrise', const Color(0xFFD4A847), 'Sunrise'),
    ];

    return Row(
      children: moods.map((m) {
        final isSelected = currentMood == m.$1;
        return Padding(
          padding: const EdgeInsets.only(right: 10),
          child: GestureDetector(
            onTap: () => onMoodSelected(isSelected ? null : m.$1),
            child: AnimatedContainer(
              duration: const Duration(milliseconds: 180),
              width: isSelected ? 30 : 26,
              height: isSelected ? 30 : 26,
              decoration: BoxDecoration(
                color: m.$2,
                shape: BoxShape.circle,
                border: isSelected
                    ? Border.all(color: m.$2.withValues(alpha: 0.4), width: 3)
                    : null,
                boxShadow: isSelected
                    ? [
                        BoxShadow(
                          color: m.$2.withValues(alpha: 0.4),
                          blurRadius: 6,
                          spreadRadius: 1,
                        ),
                      ]
                    : null,
              ),
            ),
          ),
        );
      }).toList(),
    );
  }
}
