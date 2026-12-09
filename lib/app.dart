import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import 'core/theme/app_theme.dart';
import 'core/theme/theme_controller.dart';
import 'core/theme/theme_presets.dart';
import 'router/app_router.dart';

class BingoalsApp extends ConsumerWidget {
  const BingoalsApp({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final preset = ref.watch(themePresetProvider);

    return MaterialApp.router(
      title: 'Bingoals',
      debugShowCheckedModeBanner: false,
      theme: AppTheme.fromPreset(preset ?? ThemePreset.light),
      darkTheme: AppTheme.fromPreset(preset ?? ThemePreset.dark),
      routerConfig: ref.watch(appRouterProvider),
    );
  }
}
