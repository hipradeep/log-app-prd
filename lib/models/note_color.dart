import 'package:flutter/material.dart';

/// A selectable accent color for a note.
class NoteColorOption {
  final String name;
  final String hex;
  final Color color;

  const NoteColorOption({
    required this.name,
    required this.hex,
    required this.color,
  });
}

/// Helpers for a note's dedicated accent color field.
///
/// New notes persist color in [NoteEntity.color] as a hex string. The legacy
/// `color:<hex>` tag prefix is only filtered out of label lists so old notes
/// never show it as a label.
class NoteColorTag {
  static const String legacyPrefix = 'color:';

  static const List<NoteColorOption> options = [
    NoteColorOption(name: 'Default', hex: '', color: Color(0xFF8B5CF6)),
    NoteColorOption(name: 'Amber', hex: 'F59E0B', color: Color(0xFFF59E0B)),
    NoteColorOption(name: 'Rose', hex: 'F43F5E', color: Color(0xFFF43F5E)),
    NoteColorOption(name: 'Emerald', hex: '10B981', color: Color(0xFF10B981)),
    NoteColorOption(name: 'Sky', hex: '3B82F6', color: Color(0xFF3B82F6)),
    NoteColorOption(name: 'Violet', hex: '8B5CF6', color: Color(0xFF8B5CF6)),
    NoteColorOption(name: 'Slate', hex: '64748B', color: Color(0xFF64748B)),
  ];

  /// Normalizes a stored color value to an uppercase 6-digit hex string.
  static String? normalizeHex(String? raw) {
    if (raw == null) return null;
    var hex = raw.trim();
    if (hex.startsWith('#')) hex = hex.substring(1);
    if (hex.isEmpty) return null;
    if (!RegExp(r'^[0-9a-fA-F]{6}$').hasMatch(hex)) return null;
    if (hex == '000000') return null;
    return hex.toUpperCase();
  }

  /// Tags without legacy reserved color entries, for label display.
  static List<String> visibleTags(Iterable<String> tags) =>
      tags.where((tag) => !tag.startsWith(legacyPrefix)).toList();

  static Color? colorFromHex(String? raw) {
    final hex = normalizeHex(raw);
    if (hex == null) return null;
    final value = int.tryParse(hex, radix: 16);
    if (value == null) return null;
    return Color(0xFF000000 | value);
  }

  /// Subtle tint for card backgrounds / accents.
  static Color surfaceTint(BuildContext context, String? raw) {
    final color = colorFromHex(raw);
    if (color == null) return Colors.transparent;
    final isDark = Theme.of(context).brightness == Brightness.dark;
    return color.withValues(alpha: isDark ? 0.16 : 0.10);
  }
}
