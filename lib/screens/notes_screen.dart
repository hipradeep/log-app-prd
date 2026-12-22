import 'package:flutter/material.dart';
import 'package:intl/intl.dart';
import 'package:log/core/core_ui.dart';
import 'package:log/core/core_services.dart';
import '../models/note_entity.dart';
import '../controllers/note_controller.dart';
import 'note_write_screen.dart';
import '../widgets/grid_toggle_button.dart';
import '../widgets/note_options_sheet.dart';

class NotesScreen extends StatefulWidget {
  const NotesScreen({super.key});

  @override
  State<NotesScreen> createState() => _NotesScreenState();
}

class _NotesScreenState extends State<NotesScreen> {
  late final NoteController _controller;
  bool _isGridView = true;
  final Set<String> _collapsedGroups = {};

  @override
  void initState() {
    super.initState();
    _controller = NoteController();
    _loadGridState();
  }

  Future<void> _loadGridState() async {
    final isGrid = await CacheService().getNotesGridView();
    if (mounted) {
      setState(() {
        _isGridView = isGrid;
      });
    }
  }

  void _toggleGroup(String groupKey) {
    setState(() {
      if (_collapsedGroups.contains(groupKey)) {
        _collapsedGroups.remove(groupKey);
      } else {
        _collapsedGroups.add(groupKey);
      }
    });
  }

  Future<void> _toggleGridView() async {
    final newState = !_isGridView;
    setState(() {
      _isGridView = newState;
    });
    await CacheService().saveNotesGridView(newState);
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    Theme.of(context);
    return AppProvider<NoteController>(
      notifier: _controller,
      child: Stack(
        children: [
          FullScreenPage(
            showScaffold: false,
            isScrollable: false,
            title: 'Notes',
            padding: EdgeInsets.zero,
            actions: [
              GridToggleButton(
                isGridView: _isGridView,
                onTap: _toggleGridView,
              ),
            ],
            backgroundWidgets: [
              GlowBlob(
                top: -40,
                left: -40,
                size: 220,
                color: AppTheme.primaryColor,
                opacity: 0.08,
              ),
              GlowBlob(
                bottom: -50,
                right: -50,
                size: 260,
                color: AppTheme.secondaryColor,
                opacity: 0.05,
              ),
            ],
            children: [
              Expanded(
                child: ListenableBuilder(
                  listenable: _controller,
                  builder: (context, _) => _buildBody(context),
                ),
              ),
            ],
          ),
          ListenableBuilder(
            listenable: _controller,
            builder: (context, _) {
              final hasNotes = _controller.notes.isNotEmpty;
              if (hasNotes && !_controller.isLoading && _controller.errorMessage == null) {
                return AppPremiumFab(
                  right: 24,
                  onPressed: _onFabPressed,
                );
              }
              return const SizedBox.shrink();
            },
          ),
        ],
      ),
    );
  }

  void _onFabPressed() async {
    await Navigator.push(
      context,
      MaterialPageRoute(
        builder: (_) => const NoteWriteScreen(),
      ),
    );
  }

  Widget _buildBody(BuildContext context) {
    if (_controller.isLoading) {
      return Center(
        child: CircularProgressIndicator(color: AppTheme.primaryColor),
      );
    }

    if (_controller.errorMessage != null) {
      return Padding(
        padding: const EdgeInsets.symmetric(horizontal: 24),
        child: Center(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Text(
                'Failed to load notes:\n${_controller.errorMessage}',
                textAlign: TextAlign.center,
                style: const TextStyle(color: AppTheme.errorColor),
              ),
              const VGapMd(),
              TextButton(
                onPressed: _controller.refresh,
                child: const Text('Retry'),
              ),
            ],
          ),
        ),
      );
    }

    if (_controller.notes.isEmpty) {
      return AppEmptyState(
        icon: Icons.menu_book_rounded,
        title: 'No Notes Recorded',
        description: 'Capture thoughts, log journals, or document your progress.',
        actionLabel: 'Write a Note',
        onActionPressed: _onFabPressed,
      );
    }

    final pinnedNotes = _controller.pinnedNotes;
    final groupedJournals = _controller.groupedJournals;
    final isPinnedCollapsed = _collapsedGroups.contains('PINNED');
    final sections = <Widget>[
      if (pinnedNotes.isNotEmpty) ...[
        _NoteGroupHeader(
          title: 'PINNED',
          count: pinnedNotes.length,
          isCollapsed: isPinnedCollapsed,
          accentColor: AppTheme.primaryColor,
          onTap: () => _toggleGroup('PINNED'),
        ),
        if (!isPinnedCollapsed)
          _buildListOrGrid(context, pinnedNotes, _controller),
      ],
      ...groupedJournals.entries.expand((entry) {
        final isCollapsed = _collapsedGroups.contains(entry.key);
        return [
          _NoteGroupHeader(
            title: entry.key.toUpperCase(),
            count: entry.value.length,
            isCollapsed: isCollapsed,
            accentColor: AppTheme.primaryAccentColor(context),
            onTap: () => _toggleGroup(entry.key),
          ),
          if (!isCollapsed)
            _buildListOrGrid(context, entry.value, _controller),
        ];
      }),
    ];

    return RefreshIndicator(
      onRefresh: _controller.refresh,
      color: AppTheme.primaryColor,
      child: ListView.builder(
        padding: EdgeInsets.only(
          left: 16,
          right: 16,
          top: 4,
          bottom: MediaQuery.paddingOf(context).bottom + 100,
        ),
        physics: const BouncingScrollPhysics(parent: AlwaysScrollableScrollPhysics()),
        itemCount: sections.length,
        itemBuilder: (context, index) => sections[index],
      ),
    );
  }

  Widget _buildListOrGrid(BuildContext context, List<NoteEntity> entries, NoteController controller) {
    if (entries.isEmpty) return const SizedBox.shrink();

    if (!_isGridView) {
      return Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: List.generate(entries.length, (i) {
          return _CompactNoteRow(
            entry: entries[i],
            controller: controller,
          );
        }),
      );
    }

    final gridItems = <Widget>[];
    List<NoteEntity> currentNormalRowEntries = [];

    void flushNormalRow() {
      if (currentNormalRowEntries.isEmpty) return;

      if (currentNormalRowEntries.length == 1) {
        gridItems.add(
          _NoteCard(
            entry: currentNormalRowEntries.first,
            controller: controller,
            index: entries.indexOf(currentNormalRowEntries.first),
          ),
        );
      } else {
        final leftColumn = <Widget>[];
        final rightColumn = <Widget>[];
        for (int i = 0; i < currentNormalRowEntries.length; i++) {
          final entry = currentNormalRowEntries[i];
          final idx = entries.indexOf(entry);
          final card = _NoteCard(
            entry: entry,
            controller: controller,
            index: idx,
          );
          if (i % 2 == 0) {
            leftColumn.add(card);
          } else {
            rightColumn.add(card);
          }
        }
        gridItems.add(
          Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: leftColumn,
                ),
              ),
              const HGapMd(),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: rightColumn,
                ),
              ),
            ],
          ),
        );
      }
      currentNormalRowEntries = [];
    }

    for (int i = 0; i < entries.length; i++) {
      final entry = entries[i];
      final wordCount = RegExp(r'\S+').allMatches(entry.content).length;
      final isFullWidth = wordCount > 25;

      if (isFullWidth) {
        flushNormalRow();
        gridItems.add(
          _NoteCard(
            entry: entry,
            controller: controller,
            index: i,
          ),
        );
      } else {
        currentNormalRowEntries.add(entry);
      }
    }

    flushNormalRow();

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: List.generate(gridItems.length, (index) {
        final item = gridItems[index];
        if (item is Row) {
          return Padding(
            padding: const EdgeInsets.only(bottom: 12),
            child: item,
          );
        }
        return item;
      }),
    );
  }
}

class _NoteGroupHeader extends StatelessWidget {
  final String title;
  final int count;
  final bool isCollapsed;
  final Color accentColor;
  final VoidCallback onTap;

  const _NoteGroupHeader({
    required this.title,
    required this.count,
    required this.isCollapsed,
    required this.accentColor,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    final textColor = AppTheme.textSecondaryColor(context);

    return InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(AppTheme.smallBorderRadius),
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 4, vertical: 8),
        child: Row(
          children: [
            Text(
              title,
              style: TextStyle(
                fontSize: 12,
                fontWeight: FontWeight.w700,
                color: accentColor,
                letterSpacing: 0.8,
              ),
            ),
            const HGapSm(),
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 2),
              decoration: BoxDecoration(
                color: AppTheme.surface(context),
                borderRadius: BorderRadius.circular(10),
                border: Border.all(
                  color: AppTheme.borderColor(context),
                  width: 0.8,
                ),
              ),
              child: Text(
                '$count',
                style: TextStyle(
                  fontSize: 11,
                  fontWeight: FontWeight.w600,
                  color: textColor,
                  height: 1.1,
                ),
              ),
            ),
            const Spacer(),
            AnimatedRotation(
              turns: isCollapsed ? 0.0 : 0.25,
              duration: const Duration(milliseconds: 200),
              curve: Curves.easeInOut,
              child: Icon(
                Icons.chevron_right_rounded,
                size: 20,
                color: textColor,
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _CompactNoteRow extends StatelessWidget {
  final NoteEntity entry;
  final NoteController controller;

  _CompactNoteRow({
    required this.entry,
    required this.controller,
  }) : super(key: ValueKey('compact_${entry.id}'));

  static final DateFormat _compactDateFormat = DateFormat('d MMM');

  @override
  Widget build(BuildContext context) {
    final isReminder = entry.type == 'reminder';
    final displayTitle = entry.title.trim().isNotEmpty ? entry.title.trim() : 'Untitled';
    final preview = entry.content.trim().replaceAll(RegExp(r'\s+'), ' ');
    final dateStr = _compactDateFormat.format(entry.timestamp);
    final subtitleText = preview.isNotEmpty ? '$preview  •  $dateStr' : dateStr;

    return RepaintBoundary(
      child: Padding(
        padding: const EdgeInsets.only(bottom: 8.0),
        child: Material(
          color: Colors.transparent,
          child: InkWell(
            onTap: () => Navigator.push(
              context,
              MaterialPageRoute(
                builder: (_) => NoteWriteScreen(existingEntry: entry),
              ),
            ),
            onLongPress: () => showModalBottomSheet(
              context: context,
              backgroundColor: Colors.transparent,
              builder: (_) => NoteOptionsSheet(
                entry: entry,
                onDelete: () => controller.deleteEntry(entry.id),
                onPinToggle: () => controller.togglePin(entry.id, !entry.isPinned),
              ),
            ),
            borderRadius: BorderRadius.circular(AppTheme.defaultBorderRadius),
            child: Ink(
              padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
              decoration: BoxDecoration(
                color: AppTheme.surface(context),
                borderRadius: BorderRadius.circular(AppTheme.defaultBorderRadius),
                border: Border.all(
                  color: isReminder
                      ? AppTheme.warningColor.withValues(alpha: 0.35)
                      : AppTheme.borderColor(context),
                ),
                boxShadow: [
                  BoxShadow(
                    color: AppTheme.shadowColor(context),
                    blurRadius: 6,
                    offset: const Offset(0, 2),
                  ),
                ],
              ),
              child: Row(
                children: [
                  Container(
                    width: 34,
                    height: 34,
                    decoration: BoxDecoration(
                      color: isReminder
                          ? AppTheme.warningColor.withValues(alpha: 0.14)
                          : AppTheme.primaryColor.withValues(alpha: 0.1),
                      borderRadius: BorderRadius.circular(10),
                    ),
                    child: Center(
                      child: isReminder
                          ? const Icon(
                              Icons.notifications_active_outlined,
                              size: 18,
                              color: AppTheme.warningColor,
                            )
                          : Text(
                              entry.mood.isNotEmpty ? entry.mood : '📝',
                              style: const TextStyle(fontSize: 17),
                            ),
                    ),
                  ),
                  const HGapMd(),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Row(
                          children: [
                            Expanded(
                              child: Text(
                                displayTitle,
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                                style: AppTheme.bodyMedium.copyWith(
                                  fontWeight: FontWeight.w600,
                                  color: AppTheme.textPrimaryColor(context),
                                ),
                              ),
                            ),
                            if (entry.isPinned) ...[
                              const HGapXs(),
                              Icon(
                                Icons.push_pin_rounded,
                                size: 13,
                                color: AppTheme.primaryColor,
                              ),
                            ],
                            if (isReminder) ...[
                              const HGapXs(),
                              Container(
                                padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
                                decoration: BoxDecoration(
                                  color: AppTheme.warningColor.withValues(alpha: 0.15),
                                  borderRadius: BorderRadius.circular(6),
                                ),
                                child: Text(
                                  'Reminder',
                                  style: AppTheme.bodyMicro.copyWith(
                                    color: AppTheme.warningColor,
                                    fontWeight: FontWeight.w700,
                                    fontSize: 10,
                                  ),
                                ),
                              ),
                            ],
                          ],
                        ),
                        const VGapXs(),
                        Text(
                          subtitleText,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: AppTheme.bodySmall.copyWith(
                            color: AppTheme.textSecondaryColor(context),
                            fontSize: 12,
                          ),
                        ),
                      ],
                    ),
                  ),
                  const HGapSm(),
                  Icon(
                    Icons.chevron_right_rounded,
                    size: 18,
                    color: AppTheme.textSecondaryColor(context),
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}

class _NoteCard extends StatelessWidget {
  final NoteEntity entry;
  final NoteController controller;
  final int index;

  _NoteCard({
    required this.entry,
    required this.controller,
    required this.index,
  }) : super(key: ValueKey(entry.id));

  static final DateFormat _cardDateFormat = DateFormat('MMM d, yyyy');

  String _getDisplayContent(String text) {
    final trimmed = text.trim();
    if (trimmed.isEmpty) return '';
    final matches = RegExp(r'\S+').allMatches(text);
    if (matches.length > 40) {
      final match = matches.elementAt(39);
      return '${text.substring(0, match.end).trimRight()}...';
    }
    return text;
  }

  static const List<Color> _noteColors = [
    Color(0xFFD0E8FF), // Light Blue
    Color(0xFFFFF4CC), // Light Yellow
    Color(0xFFD9F4D9), // Light Green
    Color(0xFFFFD6E0), // Light Pink
    Color(0xFFEADBFF), // Light Purple
  ];

  static const Map<String, String> _moodLabels = {
    '': 'Note',
    '😊': 'Happy',
    '🚀': 'Productive',
    '🌌': 'Peaceful',
    '😔': 'Sad',
    '🔥': 'Energized',
    '💤': 'Tired',
    '🎉': 'Excited',
    '🧠': 'Focused',
    '🌳': 'Grateful',
    '❤️': 'Loved',
  };

  @override
  Widget build(BuildContext context) {
    final bgColor = _noteColors[index % _noteColors.length];

    return GestureDetector(
      onLongPress: () => _showOptions(context),
      child: Container(
        margin: const EdgeInsets.only(bottom: 12),
        decoration: BoxDecoration(
          color: bgColor,
          borderRadius: BorderRadius.circular(16),
          border: Border.all(color: AppTheme.backgroundColor.withValues(alpha: 0.05)),
        ),
        child: Material(
          color: Colors.transparent,
          child: InkWell(
            borderRadius: BorderRadius.circular(AppTheme.defaultBorderRadius),
            onTap: () => _handleTap(context),
            child: Padding(
              padding: const EdgeInsets.all(16),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Expanded(
                        child: Text(
                          entry.title,
                          style: AppTheme.bodyLarge.copyWith(
                            fontWeight: FontWeight.bold,
                            color: const Color(0xFF1A1A1A),
                          ),
                        ),
                      ),
                      // Pin badge
                      if (entry.isPinned) ...[
                        const HGapSm(),
                        const Icon(
                          Icons.push_pin_rounded,
                          size: 14,
                          color: Color(0xFF555555),
                        ),
                      ],
                    ],
                  ),
                  const VGapXs(),
                  Text(
                    _getDisplayContent(entry.content),
                    style: AppTheme.bodySmall.copyWith(
                      color: const Color(0xFF4A4A4A),
                      height: 1.4,
                    ),
                  ),
                  const VGapMd(),
                  Text(
                    _cardDateFormat.format(entry.timestamp),
                    style: AppTheme.bodyMicro.copyWith(
                      color: const Color(0xFF7A7A7A),
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                  const VGapSm(),
                  Wrap(
                    spacing: 6,
                    runSpacing: 6,
                    children: [
                      // Mood tag
                      Container(
                        padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 2),
                        decoration: BoxDecoration(
                          color: AppTheme.backgroundColor.withValues(alpha: 0.08),
                          borderRadius: BorderRadius.circular(8),
                        ),
                        child: Text(
                          '${entry.mood.isNotEmpty ? entry.mood : '📝'} ${_moodLabels[entry.mood] ?? 'Note'}',
                          style: AppTheme.bodyMicro.copyWith(
                            color: const Color(0xFF4A4A4A),
                            fontWeight: FontWeight.w600,
                          ),
                        ),
                      ),
                      // Other tags
                      ...entry.tags.map((tag) {
                        return Container(
                          padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 2),
                          decoration: BoxDecoration(
                            color: AppTheme.backgroundColor.withValues(alpha: 0.05),
                            borderRadius: BorderRadius.circular(8),
                        ),
                        child: Text(
                          tag,
                          style: AppTheme.bodyMicro.copyWith(
                            color: const Color(0xFF4A4A4A),
                            fontWeight: FontWeight.w600,
                          ),
                        ),
                      );
                    }),
                  ],
                ),
              ],
            ),
          ),
        ),
      ),
    ),
  );
}

  void _showOptions(BuildContext context) {
    showModalBottomSheet(
      context: context,
      backgroundColor: Colors.transparent,
      builder: (ctx) => NoteOptionsSheet(
        entry: entry,
        onDelete: () => _handleDelete(context),
        onPinToggle: () => _handlePinToggle(context),
      ),
    );
  }

  void _handlePinToggle(BuildContext context) async {
    try {
      await controller.togglePin(entry.id, !entry.isPinned);
    } catch (e) {
      if (context.mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('Failed to update pin: $e')),
        );
      }
    }
  }

  void _handleDelete(BuildContext context) async {
    try {
      await controller.deleteEntry(entry.id);
    } catch (e) {
      if (context.mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('Failed to delete note: $e')),
        );
      }
    }
  }

  void _handleTap(BuildContext context) async {
    await Navigator.push(
      context,
      MaterialPageRoute(
        builder: (_) => NoteWriteScreen(existingEntry: entry),
      ),
    );
  }
}
