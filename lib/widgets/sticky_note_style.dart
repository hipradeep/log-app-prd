import 'package:flutter/material.dart';
import '../theme/app_theme.dart';

const List<Color> stickyNoteTints = [
  Color(0xFFFFF59D),
  Color(0xFFB9F6CA),
  Color(0xFFFFCCBC),
  Color(0xFFB3E5FC),
];

const List<Color> stickyNoteAccents = [
  Color(0xFFF9A825),
  Color(0xFF00C853),
  Color(0xFFFF7043),
  Color(0xFF0288D1),
];

Color stickyNoteTint(int colorIndex) =>
    stickyNoteTints[colorIndex % stickyNoteTints.length];

Color stickyNoteAccent(int colorIndex) =>
    stickyNoteAccents[colorIndex % stickyNoteAccents.length];

Color stickyNoteSurface(BuildContext context, int colorIndex) {
  final tint = stickyNoteTint(colorIndex);
  if (AppTheme.isDarkMode(context)) {
    return Color.alphaBlend(
      tint.withValues(alpha: 0.18),
      AppTheme.background(context),
    );
  }
  return tint;
}

Color stickyNoteTextColor(BuildContext context) => AppTheme.isDarkMode(context)
    ? AppTheme.textPrimaryColor(context)
    : const Color(0xFF3B3320);
