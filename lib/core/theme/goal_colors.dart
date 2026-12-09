import 'package:flutter/material.dart';

import '../../data/models/goal.dart';
import 'theme_presets.dart';

/// Ink colours a goal can be given instead of the theme's own.
const goalInks = {
  'sage': (label: 'Sage', color: Color(0xFF7CA982)),
  'terracotta': (label: 'Terracotta', color: Color(0xFFBF6B52)),
  'slate': (label: 'Slate', color: Color(0xFF6B8CAE)),
  'sunrise': (label: 'Sunrise', color: Color(0xFFD4A847)),
};

Color goalInk(BuildContext context, Goal goal) =>
    goalInks[goal.mood]?.color ?? BoardColors.of(context).ink;
