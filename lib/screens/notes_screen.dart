import 'package:flutter/material.dart';
import 'package:intl/intl.dart';
import 'package:log/core/core_ui.dart';
import 'package:log/core/core_services.dart';
import '../models/note_color.dart';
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
  bool _showHiddenNotes = false;
  final Set<String> _collapsedGroups = {};

  @override
  void initState() {
    super.initState();
    _controller = NoteController();
    _loadPreferences();
  }

  Future<void> _loadPreferences() async {
    final cache = CacheService();
    final isGrid = await cache.getNotesGridView();
    final showHidden = await cache.getShowHiddenNotes();
    if (!mounted) return;
    setState(() {
      _isGridView = isGrid;
      _showHiddenNotes = showHidden;
    });
    _controller.setIncludeHidden(showHidden);
  }

  Future<void> _toggleShowHiddenNotes() async {
    final newState = !_showHiddenNotes;
    setState(() {
      _showHiddenNotes = newState;
    });
    _controller.setIncludeHidden(newState);
    await CacheService().saveShowHiddenNotes(newState);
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
              const HGapSm(),
              PopupMenuButton<bool>(
                tooltip: 'More options',
                padding: EdgeInsets.zero,
                color: AppTheme.surface(context),
                surfaceTintColor: Colors.transparent,
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(12),
                  side: BorderSide(color: AppTheme.borderColor(context)),
                ),
                itemBuilder: (context) => [
                  CheckedPopupMenuItem<bool>(
                    value: true,
                    checked: _showHiddenNotes,
                    child: Text(
                      'Show hidden notes',
                      style: AppTheme.bodyMedium.copyWith(
                        fontSize: 14,
                        color: AppTheme.textPrimaryColor(context),
                      ),
                    ),
                  ),
                ],
                onSelected: (_) => _toggleShowHiddenNotes(),
                child: Container(
                  width: 34,
                  height: 34,
                  alignment: Alignment.center,
                  decoration: BoxDecoration(
                    color: AppTheme.borderColor(context),
                    shape: BoxShape.circle,
                  ),
                  child: Icon(
                    Icons.more_vert_rounded,
                    color: AppTheme.textPrimaryColor(context),
                    size: 18,
                  ),
                ),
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

    final pinnedNotes = _notesWithPinnedFirst(_controller.pinnedNotes);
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
            title: entry.key,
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

  List<NoteEntity> _notesWithPinnedFirst(List<NoteEntity> notes) {
    final sorted = List<NoteEntity>.from(notes)
      ..sort((a, b) => b.timestamp.compareTo(a.timestamp));
    return sorted;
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
          ),
        );
      } else {
        final leftColumn = <Widget>[];
        final rightColumn = <Widget>[];
        for (int i = 0; i < currentNormalRowEntries.length; i++) {
          final entry = currentNormalRowEntries[i];
          final card = _NoteCard(
            entry: entry,
            controller: controller,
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
        padding: const EdgeInsets.fromLTRB(4, 14, 4, 10),
        child: Row(
          children: [
            Container(
              width: 6,
              height: 6,
              decoration: BoxDecoration(color: accentColor, shape: BoxShape.circle),
            ),
            const HGapSm(),
            Text(
              title.toUpperCase(),
              style: TextStyle(
                fontSize: 11,
                fontWeight: FontWeight.w700,
                color: textColor,
                letterSpacing: 1.2,
              ),
            ),
            const HGapSm(),
            Text(
              '$count',
              style: TextStyle(
                fontSize: 11,
                fontWeight: FontWeight.w600,
                color: textColor.withValues(alpha: 0.6),
              ),
            ),
            const Spacer(),
            AnimatedRotation(
              turns: isCollapsed ? 0.0 : 0.25,
              duration: const Duration(milliseconds: 200),
              curve: Curves.easeInOut,
              child: Icon(
                Icons.chevron_right_rounded,
                size: 18,
                color: textColor.withValues(alpha: 0.7),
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

  Future<void> _duplicate(BuildContext context) async {
    try {
      await controller.createEntry(
        entry.title,
        entry.content,
        entry.mood,
        entry.tags,
        color: entry.color,
        isPinned: false,
        type: entry.type,
      );
    } catch (e) {
      if (!context.mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('Failed to copy note: $e')),
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    final isReminder = entry.type == 'reminder';
    final isHidden = entry.type == 'hidden';
    final displayTitle = entry.title.trim().isNotEmpty ? entry.title.trim() : 'Untitled';
    final preview = entry.content.trim().replaceAll(RegExp(r'\s+'), ' ');
    final dateStr = _compactDateFormat.format(entry.timestamp);
    final subtitleText = preview.isNotEmpty ? '$preview  •  $dateStr' : dateStr;
    final accent = NoteColorTag.colorFromHex(entry.color);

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
                onDuplicate: () => _duplicate(context),
              ),
            ),
            borderRadius: BorderRadius.circular(AppTheme.defaultBorderRadius),
            child: Ink(
              padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
              decoration: BoxDecoration(
                color: AppTheme.surface(context),
                borderRadius: BorderRadius.circular(AppTheme.defaultBorderRadius),
                border: Border.all(color: AppTheme.borderColor(context)),
              ),
              child: Row(
                children: [
                  Container(
                    width: 3,
                    height: 34,
                    decoration: BoxDecoration(
                      color: accent ??
                          (isReminder
                              ? AppTheme.warningColor
                              : isHidden
                                  ? AppTheme.secondaryColor
                                  : AppTheme.primaryColor),
                      borderRadius: BorderRadius.circular(2),
                    ),
                  ),
                  const HGapMd(),
                  Container(
                    width: 34,
                    height: 34,
                    decoration: BoxDecoration(
                      color: AppTheme.surface(context),
                      borderRadius: BorderRadius.circular(10),
                      border: Border.all(color: AppTheme.borderColor(context)),
                    ),
                    child: Center(
                      child: isReminder
                          ? const Icon(
                              Icons.notifications_active_outlined,
                              size: 17,
                              color: AppTheme.warningColor,
                            )
                          : isHidden
                              ? Icon(
                                  Icons.lock_outline_rounded,
                                  size: 17,
                                  color: AppTheme.secondaryColor,
                                )
                              : Icon(
                                  Icons.notes_rounded,
                                  size: 17,
                                  color: AppTheme.primaryColor,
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
                                  fontSize: 14,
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
                            if (isHidden) ...[
                              const HGapXs(),
                              Container(
                                padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
                                decoration: BoxDecoration(
                                  color: AppTheme.secondaryColor.withValues(alpha: 0.15),
                                  borderRadius: BorderRadius.circular(6),
                                ),
                                child: Row(
                                  mainAxisSize: MainAxisSize.min,
                                  children: [
                                    Icon(
                                      Icons.lock_outline_rounded,
                                      size: 10,
                                      color: AppTheme.secondaryColor,
                                    ),
                                    const SizedBox(width: 3),
                                    Text(
                                      'Hidden',
                                      style: AppTheme.bodyMicro.copyWith(
                                        color: AppTheme.secondaryColor,
                                        fontWeight: FontWeight.w700,
                                        fontSize: 10,
                                      ),
                                    ),
                                  ],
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
                    color: AppTheme.textSecondaryColor(context).withValues(alpha: 0.6),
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

  _NoteCard({
    required this.entry,
    required this.controller,
  }) : super(key: ValueKey(entry.id));

  static final DateFormat _cardDateFormat = DateFormat('MMM d');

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

  @override
  Widget build(BuildContext context) {
    final tint = NoteColorTag.surfaceTint(context, entry.color);
    final accent = NoteColorTag.colorFromHex(entry.color);
    final isReminder = entry.type == 'reminder';
    final isHidden = entry.type == 'hidden';
    final visibleTags = NoteColorTag.visibleTags(entry.tags);
    final title = entry.title.trim().isNotEmpty ? entry.title.trim() : 'Untitled';
    final preview = _getDisplayContent(entry.content);

    return Container(
      margin: const EdgeInsets.only(bottom: 12),
      decoration: BoxDecoration(
        color: AppTheme.surface(context),
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: AppTheme.borderColor(context)),
      ),
      child: Material(
        color: tint,
        borderRadius: BorderRadius.circular(16),
        child: InkWell(
          borderRadius: BorderRadius.circular(16),
          onTap: () => _handleTap(context),
          onLongPress: () => _showOptions(context),
          child: Padding(
            padding: const EdgeInsets.all(16),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    if (accent != null) ...[
                      Container(
                        margin: const EdgeInsets.only(top: 6),
                        width: 8,
                        height: 8,
                        decoration: BoxDecoration(
                          color: accent,
                          shape: BoxShape.circle,
                        ),
                      ),
                      const HGapSm(),
                    ],
                    Expanded(
                      child: Text(
                        title,
                        maxLines: 2,
                        overflow: TextOverflow.ellipsis,
                        style: AppTheme.bodyLarge.copyWith(
                          fontWeight: FontWeight.w700,
                          fontSize: 16,
                          height: 1.3,
                          color: AppTheme.textPrimaryColor(context),
                        ),
                      ),
                    ),
                    if (entry.isPinned) ...[
                      const HGapSm(),
                      Icon(
                        Icons.push_pin_rounded,
                        size: 14,
                        color: AppTheme.textSecondaryColor(context),
                      ),
                    ],
                  ],
                ),
                if (preview.isNotEmpty) ...[
                  const VGapSm(),
                  Text(
                    preview,
                    maxLines: 4,
                    overflow: TextOverflow.ellipsis,
                    style: AppTheme.bodySmall.copyWith(
                      color: AppTheme.textSecondaryColor(context),
                      height: 1.5,
                      fontSize: 13,
                    ),
                  ),
                ],
                const VGapMd(),
                Row(
                  children: [
                    Text(
                      _cardDateFormat.format(entry.timestamp),
                      style: AppTheme.bodyMicro.copyWith(
                        color: AppTheme.textSecondaryColor(context),
                        fontWeight: FontWeight.w600,
                        letterSpacing: 0.2,
                      ),
                    ),
                    const Spacer(),
                    if (isReminder)
                      Container(
                        padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
                        decoration: BoxDecoration(
                          color: AppTheme.warningColor.withValues(alpha: 0.14),
                          borderRadius: BorderRadius.circular(6),
                        ),
                        child: Text(
                          'Reminder',
                          style: AppTheme.bodyMicro.copyWith(
                            color: AppTheme.warningColor,
                            fontWeight: FontWeight.w700,
                            fontSize: 9,
                          ),
                        ),
                      ),
                    if (isHidden) ...[
                      if (isReminder) const HGapXs(),
                      Container(
                        padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
                        decoration: BoxDecoration(
                          color: AppTheme.secondaryColor.withValues(alpha: 0.14),
                          borderRadius: BorderRadius.circular(6),
                        ),
                        child: Row(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            Icon(
                              Icons.lock_outline_rounded,
                              size: 9,
                              color: AppTheme.secondaryColor,
                            ),
                            const SizedBox(width: 3),
                            Text(
                              'Hidden',
                              style: AppTheme.bodyMicro.copyWith(
                                color: AppTheme.secondaryColor,
                                fontWeight: FontWeight.w700,
                                fontSize: 9,
                              ),
                            ),
                          ],
                        ),
                      ),
                    ],
                  ],
                ),
                if (visibleTags.isNotEmpty) ...[
                  const VGapSm(),
                  Wrap(
                    spacing: 6,
                    runSpacing: 6,
                    children: visibleTags.map((tag) {
                      return Container(
                        padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 2),
                        decoration: BoxDecoration(
                          color: AppTheme.subtleFillColor(context),
                          borderRadius: BorderRadius.circular(6),
                        ),
                        child: Text(
                          tag,
                          style: AppTheme.bodyMicro.copyWith(
                            color: AppTheme.textSecondaryColor(context),
                            fontWeight: FontWeight.w600,
                          ),
                        ),
                      );
                    }).toList(),
                  ),
                ],
              ],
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
        onDuplicate: () => _handleDuplicate(context),
      ),
    );
  }

  Future<void> _handleDuplicate(BuildContext context) async {
    try {
      await controller.createEntry(
        entry.title,
        entry.content,
        entry.mood,
        entry.tags,
        color: entry.color,
        isPinned: false,
        type: entry.type,
      );
    } catch (e) {
      if (context.mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('Failed to copy note: $e')),
        );
      }
    }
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
