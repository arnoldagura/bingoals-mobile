import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../core/constants/board_categories.dart';
import '../../../core/theme/typography.dart';
import '../../../data/models/models.dart';
import '../../../data/providers/boards_provider.dart';
import '../../../data/providers/onboarding_provider.dart';
import '../../widgets/common/feedback.dart';
import '../../widgets/common/gradient_mesh_background.dart';
import 'pick_focus_step.dart';
import 'pick_goals_step.dart';

/// Two choices, and the user starts with a board of their own goals.
class OnboardingScreen extends ConsumerStatefulWidget {
  const OnboardingScreen({super.key});

  static const gridSize = 3;
  static const squares = gridSize * gridSize;

  @override
  ConsumerState<OnboardingScreen> createState() => _OnboardingScreenState();
}

class _OnboardingScreenState extends ConsumerState<OnboardingScreen> {
  BoardCategory? _focus;
  List<String> _goals = const [];
  bool _saving = false;

  /// Kept so that trying again doesn't create a second board.
  Board? _board;

  void _toggleGoal(String goal) => setState(() {
    if (_goals.contains(goal)) {
      _goals = _goals.where((g) => g != goal).toList();
    } else if (_goals.length < OnboardingScreen.squares) {
      _goals = [..._goals, goal];
    }
  });

  Future<void> _create() async {
    final focus = _focus;
    if (focus == null || _saving) return;
    setState(() => _saving = true);
    final done = await tryAction(context, () => _saveBoard(focus));
    if (!mounted) return;
    setState(() => _saving = false);
    if (done) context.go('/board/${_board!.id}');
  }

  Future<void> _saveBoard(BoardCategory focus) async {
    final actions = ref.read(boardActionsProvider);
    final board = _board ??= await actions.createBoard(
      '${focus.label} ${DateTime.now().year}',
      gridSize: OnboardingScreen.gridSize,
      category: focus.key,
    );
    for (final (position, goal) in _goals.indexed) {
      await actions.updateGoalTitle(board.id, position, goal);
    }
    await completeOnboarding(ref);
  }

  Future<void> _skip() async {
    await completeOnboarding(ref);
    if (mounted) context.go('/');
  }

  @override
  Widget build(BuildContext context) {
    final focus = _focus;
    return PopScope(
      canPop: focus == null,
      onPopInvokedWithResult: (popped, _) {
        if (!popped && !_saving) setState(() => _focus = null);
      },
      child: GradientMeshScaffold(
        body: SafeArea(
          child: Center(
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 620),
              child: Column(
                children: [
                  _topBar(focus),
                  Expanded(
                    child: focus == null
                        ? PickFocusStep(
                            onPick: (category) => setState(() {
                              if (category != _focus) _goals = const [];
                              _focus = category;
                            }),
                          )
                        : PickGoalsStep(
                            focus: focus,
                            goals: _goals,
                            onToggle: _saving ? (_) {} : _toggleGoal,
                          ),
                  ),
                  if (focus != null) _createButton(),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }

  Widget _topBar(BoardCategory? focus) => Padding(
    padding: const EdgeInsets.all(8),
    child: Row(
      children: [
        if (focus != null)
          IconButton(
            onPressed: _saving || _board != null
                ? null
                : () => setState(() => _focus = null),
            icon: const Icon(Icons.arrow_back),
            tooltip: 'Back',
          ),
        const Spacer(),
        TextButton(
          onPressed: _saving ? null : _skip,
          child: const Text('Skip'),
        ),
      ],
    ),
  );

  Widget _createButton() => Padding(
    padding: const EdgeInsets.fromLTRB(24, 8, 24, 20),
    child: Column(
      spacing: 10,
      children: [
        Text(
          _goals.length == OnboardingScreen.squares
              ? 'Your board is full'
              : '${_goals.length} of ${OnboardingScreen.squares} squares '
                    'filled. You can add more later.',
          style: AppTypography.bodyMedium.copyWith(
            color: Theme.of(context).colorScheme.onSurfaceVariant,
          ),
          textAlign: TextAlign.center,
        ),
        SizedBox(
          width: double.infinity,
          height: 52,
          child: ElevatedButton(
            onPressed: _goals.isEmpty || _saving ? null : _create,
            child: _saving
                ? const SizedBox.square(
                    dimension: 22,
                    child: CircularProgressIndicator(strokeWidth: 2),
                  )
                : const Text('Create my board'),
          ),
        ),
      ],
    ),
  );
}
