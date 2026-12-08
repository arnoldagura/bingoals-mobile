import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/theme/theme_controller.dart';
import '../../../core/theme/theme_presets.dart';
import '../../../core/theme/typography.dart';

class ThemePicker extends ConsumerWidget {
  const ThemePicker({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final selected = ref.watch(themePresetProvider);
    final select = ref.read(themePresetProvider.notifier).select;

    return Column(
      children: [
        SwitchListTile(
          title: const Text('Match device'),
          subtitle: const Text('Light by day, dark when your device is'),
          value: selected == null,
          onChanged: (on) => select(
            on
                ? null
                : Theme.of(context).brightness == Brightness.dark
                ? ThemePreset.dark
                : ThemePreset.light,
          ),
        ),
        Padding(
          padding: const EdgeInsets.fromLTRB(8, 0, 8, 12),
          child: Wrap(
            alignment: WrapAlignment.center,
            children: [
              for (final preset in ThemePreset.values)
                _Swatch(
                  preset: preset,
                  isSelected: preset == selected,
                  onTap: () => select(preset),
                ),
            ],
          ),
        ),
      ],
    );
  }
}

class _Swatch extends StatelessWidget {
  final ThemePreset preset;
  final bool isSelected;
  final VoidCallback onTap;

  const _Swatch({
    required this.preset,
    required this.isSelected,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final colors = ThemePresetColors.forPreset(preset);

    return Semantics(
      button: true,
      selected: isSelected,
      label: '${preset.displayName} theme',
      excludeSemantics: true,
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(12),
        child: SizedBox(
          width: 84,
          child: Padding(
            padding: const EdgeInsets.symmetric(vertical: 8),
            child: Column(
              children: [
                Container(
                  width: 44,
                  height: 44,
                  alignment: Alignment.center,
                  decoration: BoxDecoration(
                    color: colors.background,
                    shape: BoxShape.circle,
                    border: Border.all(
                      color: isSelected ? scheme.primary : scheme.outline,
                      width: isSelected ? 3 : 1.5,
                    ),
                  ),
                  child: CircleAvatar(radius: 10, backgroundColor: colors.ink),
                ),
                const SizedBox(height: 6),
                Text(
                  preset.displayName,
                  style: AppTypography.bodySmall.copyWith(
                    color: isSelected ? scheme.onSurface : null,
                    fontWeight: isSelected ? FontWeight.w600 : null,
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
