import 'package:flutter/material.dart';
import '../theme/app_theme.dart';
import '../widgets/app_spacers.dart';

/// A tappable grid of predefined emojis. Displays a highlight on the
/// currently-selected emoji and calls [onChanged] when a new one is tapped.
class EmojiPicker extends StatelessWidget {
  /// The currently selected emoji string.
  final String selected;

  /// Called with the new emoji when the user taps one.
  final ValueChanged<String> onChanged;

  /// Optional label rendered above the grid. Defaults to 'Pick an Emoji'.
  final String? label;

  /// Categorized emoji sets used across the app.
  static const Map<String, List<String>> kEmojiCategories = {
    'Focus & Study': [
      '🎯', '📚', '📖', '📝', '✍️', '💻', '🧠', '🔬',
      '🎓', '📊', '📈', '📉', '💡', '🔍', '📐', '🧮',
      '🗂️', '🗒️', '🖊️', '📌', '📎', '⏳', '⏰', '🔔',
    ],
    'Fitness & Health': [
      '🏋️', '🏃', '🚶', '🚴', '🏊', '🧘', '🧘‍♂️', '🧘‍♀️',
      '🤸', '🧗', '⚽', '🏀', '🎾', '🏸', '🥊', '💪',
      '🩺', '💊', '🦷', '😴', '🛏️', '🚿', '🧴', '💧',
    ],
    'Food & Drink': [
      '☕', '🍵', '🥤', '🧃', '🍎', '🍌', '🥑', '🥗',
      '🥦', '🥕', '🍳', '🍞', '🍔', '🍕', '🍜', '🍱',
      '🍫', '🍪', '🍰', '🍽️',
    ],
    'Money & Shopping': [
      '💰', '💵', '💳', '🏦', '🪙', '🧾', '🛒', '🛍️',
      '🎁', '📦', '🏷️', '💎', '💼', '🏢', '⚖️', '🔐',
    ],
    'Travel & Places': [
      '🏠', '🏡', '🚗', '🚕', '🚌', '🚆', '✈️', '🚀',
      '🛵', '🚲', '⛽', '🗺️', '🧭', '🏖️', '⛰️', '🏕️',
      '🧳', '🎒',
    ],
    'Hobbies & Media': [
      '🎮', '🕹️', '🎨', '🎵', '🎶', '🎧', '🎤', '🎹',
      '🎸', '📷', '🎬', '📺', '📱', '🧩', '♟️', '🎲',
      '🛠️', '🔧',
    ],
    'Mood & Nature': [
      '🔥', '⚡', '⭐', '🌟', '✅', '🏆', '🥇', '✨',
      '🌱', '🌿', '🌻', '🌞', '🌙', '🌧️', '❄️', '🌈',
      '❤️', '🙏', '😊', '😎', '🥳', '🐶', '🐱', '🚭',
      '🧹', '🧺', '🗓️',
    ],
  };

  /// Flattened predefined emoji list used across the app.
  static final List<String> kEmojis =
      kEmojiCategories.values.expand((list) => list).toList();

  const EmojiPicker({
    super.key,
    required this.selected,
    required this.onChanged,
    this.label,
  });

  /// Opens a bottom sheet with the emoji grid and returns the selected emoji.
  /// Returns null if the user dismisses without selecting.
  static Future<String?> showAsBottomSheet(
    BuildContext context, {
    required String currentEmoji,
  }) {
    return showModalBottomSheet<String>(
      context: context,
      backgroundColor: Colors.transparent,
      isScrollControlled: true,
      builder: (_) => DraggableScrollableSheet(
        initialChildSize: 0.55,
        minChildSize: 0.4,
        maxChildSize: 0.92,
        expand: false,
        builder: (_, scrollController) => _EmojiPickerSheet(
          currentValue: currentEmoji,
          scrollController: scrollController,
        ),
      ),
    );
  }

  /// Opens a merged bottom sheet with Icons and Emojis tabs.
  /// Returns the selected icon key or emoji string, or null if dismissed.
  static Future<String?> showSymbolPicker(
    BuildContext context, {
    required String currentValue,
    Map<String, IconData>? icons,
    Map<String, Map<String, IconData>>? iconCategories,
    Color? accentColor,
    int initialTab = 0,
  }) {
    return showModalBottomSheet<String>(
      context: context,
      backgroundColor: Colors.transparent,
      isScrollControlled: true,
      builder: (_) => DraggableScrollableSheet(
        initialChildSize: 0.55,
        minChildSize: 0.4,
        maxChildSize: 0.92,
        expand: false,
        builder: (_, scrollController) => _EmojiPickerSheet(
          currentValue: currentValue,
          icons: icons,
          iconCategories: iconCategories,
          accentColor: accentColor,
          initialTab: initialTab,
          scrollController: scrollController,
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          label ?? 'Pick an Emoji',
          style: AppTheme.bodySmall.copyWith(fontWeight: FontWeight.bold),
        ),
        const VGapSm(),
        Wrap(
          spacing: 8,
          runSpacing: 8,
          children: kEmojis.map((emoji) => _EmojiChip(
            emoji: emoji,
            isSelected: emoji == selected,
            onTap: () => onChanged(emoji),
          )).toList(),
        ),
      ],
    );
  }
}

// ── Bottom Sheet ────────────────────────────────────────────────────────────

class _EmojiPickerSheet extends StatefulWidget {
  final String currentValue;
  final Map<String, IconData>? icons;
  final Map<String, Map<String, IconData>>? iconCategories;
  final Color? accentColor;
  final int initialTab;
  final ScrollController scrollController;

  const _EmojiPickerSheet({
    required this.currentValue,
    this.icons,
    this.iconCategories,
    this.accentColor,
    this.initialTab = 1,
    required this.scrollController,
  });

  @override
  State<_EmojiPickerSheet> createState() => _EmojiPickerSheetState();
}

class _EmojiPickerSheetState extends State<_EmojiPickerSheet> {
  late String _selected;
  late int _activeTab;
  PageController? _pageController;

  bool get _hasIconsTab =>
      (widget.iconCategories != null && widget.iconCategories!.isNotEmpty) ||
      (widget.icons != null && widget.icons!.isNotEmpty);

  bool _containsIconKey(String key) {
    if (widget.icons?.containsKey(key) == true) return true;
    if (widget.iconCategories != null) {
      for (final cat in widget.iconCategories!.values) {
        if (cat.containsKey(key)) return true;
      }
    }
    return false;
  }

  @override
  void initState() {
    super.initState();
    _selected = widget.currentValue;
    if (!_hasIconsTab) {
      _activeTab = 1;
    } else if (!_containsIconKey(_selected) &&
        EmojiPicker.kEmojis.contains(_selected)) {
      _activeTab = 1;
    } else {
      _activeTab = widget.initialTab;
    }
    if (_hasIconsTab) {
      _pageController = PageController(initialPage: _activeTab);
    }
  }

  @override
  void dispose() {
    _pageController?.dispose();
    super.dispose();
  }

  void _selectTab(int index) {
    setState(() => _activeTab = index);
    _pageController?.animateToPage(
      index,
      duration: const Duration(milliseconds: 220),
      curve: Curves.easeOutCubic,
    );
  }

  Widget _buildIconsContent(BuildContext context, Color accent) {
    if (widget.iconCategories != null && widget.iconCategories!.isNotEmpty) {
      return Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: widget.iconCategories!.entries.map((category) {
          return Padding(
            padding: const EdgeInsets.only(bottom: 16),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  category.key.toUpperCase(),
                  style: AppTheme.bodySmall.copyWith(
                    color: AppTheme.textSecondaryColor(context),
                    fontWeight: FontWeight.bold,
                    letterSpacing: 0.9,
                    fontSize: 11,
                  ),
                ),
                const VGapSm(),
                Wrap(
                  spacing: 8,
                  runSpacing: 8,
                  children: category.value.entries
                      .map(
                        (entry) => _IconChip(
                          icon: entry.value,
                          isSelected: entry.key == _selected,
                          accentColor: accent,
                          onTap: () {
                            setState(() => _selected = entry.key);
                            Navigator.pop(context, entry.key);
                          },
                        ),
                      )
                      .toList(),
                ),
              ],
            ),
          );
        }).toList(),
      );
    }
    return Wrap(
      spacing: 8,
      runSpacing: 8,
      children: widget.icons!.entries
          .map(
            (entry) => _IconChip(
              icon: entry.value,
              isSelected: entry.key == _selected,
              accentColor: accent,
              onTap: () {
                setState(() => _selected = entry.key);
                Navigator.pop(context, entry.key);
              },
            ),
          )
          .toList(),
    );
  }

  Widget _buildEmojisContent(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: EmojiPicker.kEmojiCategories.entries.map((category) {
        return Padding(
          padding: const EdgeInsets.only(bottom: 16),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                category.key.toUpperCase(),
                style: AppTheme.bodySmall.copyWith(
                  color: AppTheme.textSecondaryColor(context),
                  fontWeight: FontWeight.bold,
                  letterSpacing: 0.9,
                  fontSize: 11,
                ),
              ),
              const VGapSm(),
              Wrap(
                spacing: 8,
                runSpacing: 8,
                children: category.value
                    .map(
                      (emoji) => _EmojiChip(
                        emoji: emoji,
                        isSelected: emoji == _selected,
                        onTap: () {
                          setState(() => _selected = emoji);
                          Navigator.pop(context, emoji);
                        },
                      ),
                    )
                    .toList(),
              ),
            ],
          ),
        );
      }).toList(),
    );
  }

  @override
  Widget build(BuildContext context) {
    final borderColor = AppTheme.borderColor(context);
    final accent = widget.accentColor ?? AppTheme.primaryColor;
    final bottomPadding = MediaQuery.paddingOf(context).bottom + 24;

    return Container(
      decoration: BoxDecoration(
        color: AppTheme.surface(context),
        borderRadius: const BorderRadius.vertical(top: Radius.circular(24)),
        border: Border.all(color: borderColor),
      ),
      child: _hasIconsTab
          ? Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                SingleChildScrollView(
                  controller: widget.scrollController,
                  physics: const ClampingScrollPhysics(),
                  padding: const EdgeInsets.fromLTRB(24, 16, 24, 12),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Center(
                        child: Container(
                          width: 36,
                          height: 4,
                          decoration: BoxDecoration(
                            color: borderColor,
                            borderRadius: BorderRadius.circular(2),
                          ),
                        ),
                      ),
                      const VGapMd(),
                      Center(
                        child: Text(
                          _activeTab == 0 ? 'Pick an Icon' : 'Pick an Emoji',
                          style: AppTheme.headingSmall
                              .copyWith(fontWeight: FontWeight.bold),
                        ),
                      ),
                      const VGapMd(),
                      Row(
                        children: [
                          _PickerTabPill(
                            label: 'Icons',
                            icon: Icons.grid_view_rounded,
                            isSelected: _activeTab == 0,
                            accentColor: accent,
                            onTap: () => _selectTab(0),
                          ),
                          const HGapSm(),
                          _PickerTabPill(
                            label: 'Emojis',
                            icon: Icons.emoji_emotions_outlined,
                            isSelected: _activeTab == 1,
                            accentColor: accent,
                            onTap: () => _selectTab(1),
                          ),
                        ],
                      ),
                    ],
                  ),
                ),
                Expanded(
                  child: PageView(
                    controller: _pageController,
                    onPageChanged: (index) =>
                        setState(() => _activeTab = index),
                    children: [
                      SingleChildScrollView(
                        physics: const BouncingScrollPhysics(),
                        padding: EdgeInsets.fromLTRB(24, 8, 24, bottomPadding),
                        child: _buildIconsContent(context, accent),
                      ),
                      SingleChildScrollView(
                        physics: const BouncingScrollPhysics(),
                        padding: EdgeInsets.fromLTRB(24, 8, 24, bottomPadding),
                        child: _buildEmojisContent(context),
                      ),
                    ],
                  ),
                ),
              ],
            )
          : SingleChildScrollView(
              controller: widget.scrollController,
              padding: EdgeInsets.fromLTRB(24, 16, 24, bottomPadding),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Center(
                    child: Container(
                      width: 36,
                      height: 4,
                      decoration: BoxDecoration(
                        color: borderColor,
                        borderRadius: BorderRadius.circular(2),
                      ),
                    ),
                  ),
                  const VGapMd(),
                  Center(
                    child: Text(
                      'Pick an Emoji',
                      style: AppTheme.headingSmall
                          .copyWith(fontWeight: FontWeight.bold),
                    ),
                  ),
                  const VGapLg(),
                  _buildEmojisContent(context),
                  const VGapLg(),
                ],
              ),
            ),
    );
  }
}

class _PickerTabPill extends StatelessWidget {
  final String label;
  final IconData icon;
  final bool isSelected;
  final Color accentColor;
  final VoidCallback onTap;

  const _PickerTabPill({
    required this.label,
    required this.icon,
    required this.isSelected,
    required this.accentColor,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    final borderColor = AppTheme.borderColor(context);
    return GestureDetector(
      onTap: onTap,
      child: AnimatedContainer(
        duration: const Duration(milliseconds: 160),
        padding: const EdgeInsets.fromLTRB(6, 5, 12, 5),
        decoration: BoxDecoration(
          color: isSelected
              ? accentColor.withValues(alpha: 0.12)
              : AppTheme.surface(context),
          borderRadius: BorderRadius.circular(999),
          border: Border.all(
            color: isSelected
                ? accentColor.withValues(alpha: 0.6)
                : borderColor,
            width: 1,
          ),
        ),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            Container(
              width: 20,
              height: 20,
              decoration: BoxDecoration(
                shape: BoxShape.circle,
                color: isSelected
                    ? accentColor
                    : AppTheme.subtleFillColor(context),
              ),
              child: Icon(
                icon,
                size: 12,
                color: isSelected
                    ? Colors.white
                    : AppTheme.textSecondaryColor(context),
              ),
            ),
            const HGapXs(),
            Text(
              label,
              style: AppTheme.bodySmall.copyWith(
                fontWeight: isSelected ? FontWeight.w600 : FontWeight.w500,
                color: isSelected
                    ? accentColor
                    : AppTheme.textPrimaryColor(context),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _IconChip extends StatelessWidget {
  final IconData icon;
  final bool isSelected;
  final Color accentColor;
  final VoidCallback onTap;

  const _IconChip({
    required this.icon,
    required this.isSelected,
    required this.accentColor,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    return GestureDetector(
      onTap: onTap,
      child: AnimatedContainer(
        duration: const Duration(milliseconds: 150),
        width: 40,
        height: 40,
        decoration: BoxDecoration(
          color: isSelected ? accentColor : AppTheme.subtleFillColor(context),
          borderRadius: BorderRadius.circular(10),
          border: Border.all(
            color: isSelected
                ? accentColor
                : AppTheme.borderColor(context).withValues(alpha: 0.4),
            width: isSelected ? 2 : 1,
          ),
        ),
        child: Icon(
          icon,
          size: 19,
          color: isSelected
              ? Colors.white
              : AppTheme.textSecondaryColor(context),
        ),
      ),
    );
  }
}

// ── Chip ────────────────────────────────────────────────────────────────────

class _EmojiChip extends StatelessWidget {
  final String emoji;
  final bool isSelected;
  final VoidCallback onTap;

  const _EmojiChip({
    required this.emoji,
    required this.isSelected,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    return GestureDetector(
      onTap: onTap,
      child: AnimatedContainer(
        duration: const Duration(milliseconds: 150),
        width: 40,
        height: 40,
        decoration: BoxDecoration(
          color: isSelected
              ? AppTheme.primaryColor.withValues(alpha: 0.15)
              : AppTheme.subtleFillColor(context),
          borderRadius: BorderRadius.circular(10),
          border: Border.all(
            color: isSelected
                ? AppTheme.primaryColor
                : AppTheme.borderColor(context).withValues(alpha: 0.4),
            width: isSelected ? 2 : 1,
          ),
        ),
        child: Center(
          child: Text(emoji, style: const TextStyle(fontSize: 20)),
        ),
      ),
    );
  }
}
