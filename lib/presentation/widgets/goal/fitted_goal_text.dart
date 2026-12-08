import 'package:flutter/material.dart';

/// Goal text at the largest size that fits its square without breaking words.
class FittedGoalText extends StatefulWidget {
  final String text;
  final TextStyle style;

  const FittedGoalText(this.text, {super.key, required this.style});

  @override
  State<FittedGoalText> createState() => _FittedGoalTextState();
}

class _FittedGoalTextState extends State<FittedGoalText> {
  static const _smallest = 8.0;
  static const _step = 0.5;
  static final _wordBreaks = RegExp(r'\s+|(?<=-)');

  @override
  void initState() {
    super.initState();
    PaintingBinding.instance.systemFonts.addListener(_measureAgain);
  }

  @override
  void dispose() {
    PaintingBinding.instance.systemFonts.removeListener(_measureAgain);
    super.dispose();
  }

  /// The app's font can arrive after the first frame, with wider letters.
  void _measureAgain() => setState(() {});

  @override
  Widget build(BuildContext context) {
    final scaler = MediaQuery.textScalerOf(
      context,
    ).clamp(maxScaleFactor: 1.4);
    // Text adds the surrounding style, so measure with it too.
    final style = DefaultTextStyle.of(context).style.merge(widget.style);
    return LayoutBuilder(
      builder: (context, box) {
        final size = _fit(style, box, scaler, Directionality.of(context));
        final lineHeight = scaler.scale(size) * (style.height ?? 1.2);
        return Text(
          widget.text,
          style: style.copyWith(fontSize: size),
          textScaler: scaler,
          textAlign: TextAlign.center,
          maxLines: (box.maxHeight / lineHeight).floor().clamp(1, 12),
          overflow: TextOverflow.ellipsis,
        );
      },
    );
  }

  double _fit(
    TextStyle style,
    BoxConstraints box,
    TextScaler scaler,
    TextDirection direction,
  ) {
    final painter = TextPainter(
      textAlign: TextAlign.center,
      textDirection: direction,
      textScaler: scaler,
    );
    Size measure(String text, double size, double maxWidth) {
      painter
        ..text = TextSpan(
          text: text,
          style: style.copyWith(fontSize: size),
        )
        ..layout(maxWidth: maxWidth);
      return painter.size;
    }

    // One word per line, so the width is that of the longest word.
    final words = widget.text.trim().split(_wordBreaks).join('\n');
    final largest = (box.maxWidth * 0.15).clamp(15.0, 20.0);
    try {
      for (var size = largest; size > _smallest; size -= _step) {
        if (measure(words, size, double.infinity).width <= box.maxWidth &&
            measure(widget.text, size, box.maxWidth).height <= box.maxHeight) {
          return size;
        }
      }
      return _smallest;
    } finally {
      painter.dispose();
    }
  }
}
