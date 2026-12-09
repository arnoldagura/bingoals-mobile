import 'package:flutter/material.dart';

/// Soft colour behind every screen. Painted once and left still: an endlessly
/// moving background keeps the screen redrawing and drains the battery.
class GradientMeshBackground extends StatelessWidget {
  final Widget child;
  final Color primaryColor;
  final Color accentColor;
  final Color backgroundColor;

  const GradientMeshBackground({
    super.key,
    required this.child,
    required this.primaryColor,
    required this.accentColor,
    required this.backgroundColor,
  });

  Widget _glow(Alignment center, Color color) => Positioned.fill(
    child: DecoratedBox(
      decoration: BoxDecoration(
        gradient: RadialGradient(
          center: center,
          radius: 1.1,
          colors: [color, color.withValues(alpha: 0)],
        ),
      ),
    ),
  );

  @override
  Widget build(BuildContext context) => ColoredBox(
    color: backgroundColor,
    child: Stack(
      fit: StackFit.expand,
      children: [
        Positioned.fill(
          child: RepaintBoundary(
            child: Stack(
              children: [
                _glow(
                  const Alignment(0.8, -0.8),
                  accentColor.withValues(alpha: 0.10),
                ),
                _glow(
                  const Alignment(-0.8, 0.8),
                  primaryColor.withValues(alpha: 0.06),
                ),
              ],
            ),
          ),
        ),
        child,
      ],
    ),
  );
}

/// Simple wrapper for screens that need the gradient mesh background
class GradientMeshScaffold extends StatelessWidget {
  final Widget body;
  final PreferredSizeWidget? appBar;
  final Widget? floatingActionButton;

  const GradientMeshScaffold({
    super.key,
    required this.body,
    this.appBar,
    this.floatingActionButton,
  });

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final colorScheme = theme.colorScheme;

    return Scaffold(
      backgroundColor: theme.scaffoldBackgroundColor,
      extendBodyBehindAppBar: true,
      appBar: appBar,
      floatingActionButton: floatingActionButton,
      body: GradientMeshBackground(
        primaryColor: colorScheme.primary,
        accentColor: colorScheme.secondary,
        backgroundColor: theme.scaffoldBackgroundColor,
        child: body,
      ),
    );
  }
}
