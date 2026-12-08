import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../data/cache/local_cache.dart';
import 'theme_presets.dart';

/// The chosen theme, or null to follow the device's light/dark setting.
final themePresetProvider = NotifierProvider<ThemeController, ThemePreset?>(
  ThemeController.new,
);

class ThemeController extends Notifier<ThemePreset?> {
  static const _system = 'system';

  @override
  ThemePreset? build() =>
      ThemePreset.values.asNameMap()[ref.read(localCacheProvider).readTheme()];

  void select(ThemePreset? preset) {
    state = preset;
    ref.read(localCacheProvider).writeTheme(preset?.name ?? _system);
  }
}
