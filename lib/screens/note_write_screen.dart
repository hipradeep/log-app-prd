import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:intl/intl.dart' hide TextDirection;
import 'package:log/core/core_ui.dart';
import '../models/note_block.dart';
import '../models/note_color.dart';
import '../models/note_entity.dart';
import '../services/note_service.dart';
import '../widgets/note_options_sheet.dart';

class NoteWriteController extends ChangeNotifier {
  final NoteEntity? existingEntry;
  late final TextEditingController titleController;
  late final TextEditingController contentController;
  late final FocusNode titleFocusNode;
  late final FocusNode contentFocusNode;

  late DateTime timestamp;
  late String selectedMood;
  late String selectedColor;
  late bool isPinned;
  late List<String> tags;
  late String selectedType;

  String? noteId;
  String _lastSavedTitle = '';
  String _lastSavedContent = '';
  String _lastSavedMood = '';
  String _lastSavedColor = '';
  bool _lastSavedPinned = false;
  String _lastSavedType = 'note';
  DateTime? _lastSavedTimestamp;

  final List<NoteBlock> _blocks = [];
  final List<NoteBlock> _retiredBlocks = [];

  // History for content undo/redo
  final List<String> _history = [];
  int _historyIndex = -1;
  bool _isPerformingUndoRedo = false;

  NoteWriteController({this.existingEntry, String? initialTitle}) {
    noteId = existingEntry?.id;
    selectedMood = existingEntry?.mood ?? '📝';
    selectedColor = NoteColorTag.normalizeHex(existingEntry?.color) ?? '';
    isPinned = existingEntry?.isPinned ?? false;
    tags = NoteColorTag.visibleTags(existingEntry?.tags ?? const <String>[]);
    selectedType = existingEntry?.type ?? 'note';

    final titleText = existingEntry?.title ?? initialTitle ?? '';
    final contentText = existingEntry?.content ?? '';

    titleController = TextEditingController.fromValue(
      TextEditingValue(
        text: titleText,
        selection: TextSelection.collapsed(offset: titleText.length),
      ),
    );
    contentController = TextEditingController.fromValue(
      TextEditingValue(
        text: contentText,
        selection: TextSelection.collapsed(offset: contentText.length),
      ),
    );
    titleFocusNode = FocusNode();
    contentFocusNode = FocusNode();
    timestamp = existingEntry?.timestamp ?? DateTime.now();

    _lastSavedTitle = existingEntry?.title ?? '';
    _lastSavedContent = existingEntry?.content ?? '';
    _lastSavedMood = existingEntry?.mood ?? '';
    _lastSavedColor = NoteColorTag.normalizeHex(existingEntry?.color) ?? '';
    _lastSavedPinned = existingEntry?.isPinned ?? false;
    _lastSavedType = existingEntry?.type ?? 'note';
    _lastSavedTimestamp = existingEntry?.timestamp;

    // Initialize history
    _history.add(contentController.text);
    _historyIndex = 0;

    // Decode the stored plain text into editable blocks.
    for (final data in NoteBlockCodec.decode(contentController.text)) {
      final block = NoteBlock.fromData(data);
      block.controller.addListener(_onBlockChanged);
      _blocks.add(block);
    }

    contentController.addListener(_onContentChanged);
  }

  List<NoteBlock> get blocks => _blocks;

  String get serializedContent =>
      NoteBlockCodec.encode(_blocks.map((block) => block.toData()));

  int get characterCount =>
      _blocks.fold(0, (sum, block) => sum + block.controller.text.runes.length);

  String? get selectedColorHex => NoteColorTag.normalizeHex(selectedColor);

  void _onBlockChanged() {
    _syncContentFromBlocks();
    notifyListeners();
  }

  void _syncContentFromBlocks() {
    final serialized = serializedContent;
    if (contentController.text == serialized) return;
    contentController.text = serialized;
  }

  void addBlock(NoteBlockKind kind) {
    final block = NoteBlock.fromData(NoteBlockData(kind: kind, text: ''));
    block.controller.addListener(_onBlockChanged);
    _blocks.add(block);
    _syncContentFromBlocks();
    notifyListeners();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (_blocks.contains(block)) block.focusNode.requestFocus();
    });
  }

  void removeBlock(NoteBlock block) {
    if (!_blocks.remove(block)) return;
    block.controller.removeListener(_onBlockChanged);
    _retiredBlocks.add(block);
    if (_blocks.isEmpty) {
      final replacement = NoteBlock.fromData(
        const NoteBlockData(kind: NoteBlockKind.text, text: ''),
      );
      replacement.controller.addListener(_onBlockChanged);
      _blocks.add(replacement);
    }
    _syncContentFromBlocks();
    notifyListeners();
  }

  void toggleChecklist(NoteBlock block) {
    if (block.kind != NoteBlockKind.checklist) return;
    block.isChecked = !block.isChecked;
    _syncContentFromBlocks();
    notifyListeners();
  }

  void _onContentChanged() {
    if (_isPerformingUndoRedo) return;

    final currentText = contentController.text;
    if (_historyIndex >= 0 && currentText == _history[_historyIndex]) return;

    // Clear redo history
    if (_historyIndex < _history.length - 1) {
      _history.removeRange(_historyIndex + 1, _history.length);
    }

    _history.add(currentText);
    if (_history.length > 50) {
      _history.removeAt(0);
    }
    _historyIndex = _history.length - 1;
    notifyListeners();
  }

  bool get canUndo => _historyIndex > 0;
  bool get canRedo => _historyIndex < _history.length - 1;

  void undo() {
    if (!canUndo) return;
    _isPerformingUndoRedo = true;
    _historyIndex--;
    contentController.text = _history[_historyIndex];
    contentController.selection = TextSelection.fromPosition(
      TextPosition(offset: contentController.text.length),
    );
    _isPerformingUndoRedo = false;
    notifyListeners();
  }

  void redo() {
    if (!canRedo) return;
    _isPerformingUndoRedo = true;
    _historyIndex++;
    contentController.text = _history[_historyIndex];
    contentController.selection = TextSelection.fromPosition(
      TextPosition(offset: contentController.text.length),
    );
    _isPerformingUndoRedo = false;
    notifyListeners();
  }

  void updateMood(String mood) {
    selectedMood = mood;
    notifyListeners();
  }

  void updateType(String type) {
    if (selectedType == type) return;
    selectedType = type;
    notifyListeners();
  }

  void updateTags(List<String> newTags) {
    tags = NoteColorTag.visibleTags(newTags);
    notifyListeners();
  }

  void updateColor(String? hex) {
    selectedColor = NoteColorTag.normalizeHex(hex) ?? '';
    notifyListeners();
  }

  void togglePin() {
    isPinned = !isPinned;
    notifyListeners();
  }

  void updateTimestamp(DateTime newDate) {
    timestamp = newDate;
    notifyListeners();
  }

  void markAsSaved({
    required String id,
    required String title,
    required String content,
    required String mood,
    required bool pinned,
    required DateTime time,
    String color = '',
    String type = 'note',
  }) {
    noteId = id;
    _lastSavedTitle = title;
    _lastSavedContent = content;
    _lastSavedMood = mood;
    _lastSavedColor = color;
    _lastSavedPinned = pinned;
    _lastSavedType = type;
    _lastSavedTimestamp = time;
  }

  /// Whether the user actually typed a heading or description.
  bool get hasUserContent =>
      titleController.text.trim().isNotEmpty || contentController.text.trim().isNotEmpty;

  bool get isDirty {
    final currentTitle = titleController.text.trim();
    final currentContent = contentController.text.trim();
    final currentMood = selectedMood;
    final currentColor = selectedColor;
    final currentPinned = isPinned;
    final currentType = selectedType;
    final currentTime = timestamp;

    if (noteId == null) {
      return currentTitle.isNotEmpty || currentContent.isNotEmpty;
    }

    return currentTitle != _lastSavedTitle ||
        currentContent != _lastSavedContent ||
        currentMood != _lastSavedMood ||
        currentColor != _lastSavedColor ||
        currentPinned != _lastSavedPinned ||
        currentType != _lastSavedType ||
        (currentTime.millisecondsSinceEpoch != _lastSavedTimestamp?.millisecondsSinceEpoch);
  }

  @override
  void dispose() {
    contentController.removeListener(_onContentChanged);
    for (final block in _blocks) {
      block.controller.removeListener(_onBlockChanged);
      block.dispose();
    }
    _blocks.clear();
    for (final block in _retiredBlocks) {
      block.dispose();
    }
    _retiredBlocks.clear();
    titleController.dispose();
    contentController.dispose();
    titleFocusNode.dispose();
    contentFocusNode.dispose();
    super.dispose();
  }
}

class NoteWriteScreen extends StatefulWidget {
  final NoteEntity? existingEntry;
  final String? initialTitle;

  const NoteWriteScreen({
    super.key,
    this.existingEntry,
    this.initialTitle,
  });

  @override
  State<NoteWriteScreen> createState() => _NoteWriteScreenState();
}

class _NoteWriteScreenState extends State<NoteWriteScreen> with WidgetsBindingObserver {
  final _formKey = GlobalKey<FormState>();
  late final NoteWriteController _writeController;
  final NoteService _noteService = NoteService();
  bool _isExplicitlySavingOrDeleting = false;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    _writeController = NoteWriteController(
      existingEntry: widget.existingEntry,
      initialTitle: widget.initialTitle,
    );
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    _writeController.dispose();
    super.dispose();
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.inactive || state == AppLifecycleState.paused) {
      _saveOnLifecycleChange();
    }
  }

  Future<void> _saveOnLifecycleChange() async {
    if (_isExplicitlySavingOrDeleting) return;

    final id = _writeController.noteId;
    final title = _writeController.titleController.text.trim();
    final content = _writeController.contentController.text.trim();
    final mood = _writeController.selectedMood;
    final color = _writeController.selectedColor;
    final pinned = _writeController.isPinned;
    final time = _writeController.timestamp;
    final tags = _writeController.tags;
    final type = _writeController.selectedType;

    // Never create a note with an empty heading and description.
    if (_writeController.noteId == null && !_writeController.hasUserContent) return;

    if (_writeController.isDirty) {
      try {
        if (id == null) {
          final newId = await _noteService.addEntry(
            title,
            content,
            mood,
            tags,
            color: color,
            isPinned: pinned,
            type: type,
          );
          _writeController.markAsSaved(
            id: newId,
            title: title,
            content: content,
            mood: mood,
            color: color,
            pinned: pinned,
            time: time,
            type: type,
          );
        } else {
          await _noteService.updateEntry(
            id,
            title,
            content,
            mood,
            tags,
            color: color,
            isPinned: pinned,
            type: type,
            isAcknowledged: type == 'reminder' ? false : null,
          );
          _writeController.markAsSaved(
            id: id,
            title: title,
            content: content,
            mood: mood,
            color: color,
            pinned: pinned,
            time: time,
            type: type,
          );
        }
      } catch (e) {
        debugPrint('Error auto-creating/updating note on lifecycle: $e');
      }
    }
  }

  Future<void> _saveOnPop() async {
    if (_isExplicitlySavingOrDeleting) return;

    final id = _writeController.noteId;
    final title = _writeController.titleController.text.trim();
    final content = _writeController.contentController.text.trim();
    final mood = _writeController.selectedMood;
    final color = _writeController.selectedColor;
    final pinned = _writeController.isPinned;
    final tags = _writeController.tags;
    final type = _writeController.selectedType;

    // Never create a note with an empty heading and description.
    if (_writeController.noteId == null && !_writeController.hasUserContent) return;

    if (_writeController.isDirty) {
      _isExplicitlySavingOrDeleting = true;
      try {
        if (id == null) {
          await _noteService.addEntry(
            title,
            content,
            mood,
            tags,
            color: color,
            isPinned: pinned,
            type: type,
          );
        } else {
          await _noteService.updateEntry(
            id,
            title,
            content,
            mood,
            tags,
            color: color,
            isPinned: pinned,
            type: type,
            isAcknowledged: type == 'reminder' ? false : null,
          );
        }
      } catch (e) {
        debugPrint('Error auto-creating/updating note on pop: $e');
      }
    }
  }

  Future<void> _deleteNote() async {
    _isExplicitlySavingOrDeleting = true;
    final id = _writeController.noteId;
    if (id != null) {
      try {
        await _noteService.deleteEntry(id);
      } catch (e) {
        debugPrint('Error deleting note: $e');
      }
    }
    if (!mounted) return;
    AppToast.show(
      context: context,
      message: 'Note deleted 🗑️',
      backgroundColor: AppTheme.errorColor,
    );
    final route = ModalRoute.of(context);
    if (route != null) {
      Navigator.of(context).removeRoute(route);
    } else {
      Navigator.of(context).maybePop();
    }
  }

  Future<void> _duplicateNote() async {
    final title = _writeController.titleController.text.trim();
    final content = _writeController.contentController.text.trim();
    try {
      await _noteService.addEntry(
        title.isEmpty ? 'Untitled copy' : '$title (copy)',
        content,
        _writeController.selectedMood,
        List<String>.from(_writeController.tags),
        color: _writeController.selectedColor,
        isPinned: false,
        type: _writeController.selectedType,
      );
      if (!mounted) return;
      AppToast.show(context: context, message: 'Note copied');
    } catch (e) {
      if (!mounted) return;
      AppToast.show(
        context: context,
        message: 'Failed to copy note: $e',
        backgroundColor: AppTheme.errorColor,
      );
    }
  }

  Future<void> _pickDate() async {
    final picked = await showDatePicker(
      context: context,
      initialDate: _writeController.timestamp,
      firstDate: DateTime(2000),
      lastDate: DateTime(2100),
      builder: (context, child) {
        return Theme(
          data: AppTheme.isDarkMode(context)
              ? AppTheme.darkTheme.copyWith(
                  colorScheme: ColorScheme.dark(
                    primary: AppTheme.primaryColor,
                    onPrimary: Colors.white,
                    surface: AppTheme.surfaceColor,
                    onSurface: Colors.white,
                  ),
                )
              : AppTheme.lightTheme.copyWith(
                  colorScheme: ColorScheme.light(
                    primary: AppTheme.primaryColor,
                    onPrimary: Colors.white,
                    surface: AppTheme.lightSurfaceColor,
                    onSurface: AppTheme.lightTextPrimary,
                  ),
                ),
          child: child!,
        );
      },
    );
    if (picked == null) return;
    final original = _writeController.timestamp;
    _writeController.updateTimestamp(DateTime(
      picked.year,
      picked.month,
      picked.day,
      original.hour,
      original.minute,
      original.second,
    ));
  }

  Future<void> _showAddBlockSheet() async {
    final kind = await showModalBottomSheet<NoteBlockKind>(
      context: context,
      backgroundColor: Colors.transparent,
      builder: (_) => const _AddBlockSheet(),
    );
    if (kind != null) _writeController.addBlock(kind);
  }

  NoteEntity _draftEntity() {
    return NoteEntity(
      id: _writeController.noteId ?? '',
      title: _writeController.titleController.text.trim(),
      content: _writeController.contentController.text,
      timestamp: _writeController.timestamp,
      mood: _writeController.selectedMood,
      color: _writeController.selectedColor,
      tags: List<String>.from(_writeController.tags),
      isPinned: _writeController.isPinned,
      type: _writeController.selectedType,
    );
  }

  Future<void> _openOptionsSheet() async {
    await showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
      builder: (_) => NoteOptionsSheet(
        entry: _draftEntity(),
        onDelete: _deleteNote,
        onPinToggle: _writeController.togglePin,
        onDuplicate: _duplicateNote,
        selectedColorHex: _writeController.selectedColorHex,
        onColorSelected: _writeController.updateColor,
        selectedType: _writeController.selectedType,
        onTypeChanged: _writeController.updateType,
        tags: _writeController.tags,
        onTagsChanged: _writeController.updateTags,
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    Theme.of(context);

    return PopScope(
      canPop: true,
      onPopInvokedWithResult: (didPop, result) {
        if (didPop) {
          _saveOnPop();
        }
      },
      child: Scaffold(
        backgroundColor: AppTheme.background(context),
        resizeToAvoidBottomInset: true,
        body: SafeArea(
          child: Column(
            children: [
              _buildTopBar(context),
              Expanded(
                child: SingleChildScrollView(
                  physics: const BouncingScrollPhysics(),
                  padding: const EdgeInsets.fromLTRB(20, 8, 20, 24),
                  child: Form(
                    key: _formKey,
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        NoteTitleField(controller: _writeController),
                        const VGapSm(),
                        _buildMetaLine(context),
                        const VGapLg(),
                        _NoteBlocksEditor(controller: _writeController),
                      ],
                    ),
                  ),
                ),
              ),
              _buildBottomBar(context),
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildTopBar(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.fromLTRB(12, 8, 12, 4),
      child: Row(
        children: [
          _CircleIconButton(
            icon: Icons.arrow_back_ios_new_rounded,
            onTap: () => Navigator.maybePop(context),
          ),
          const Spacer(),
          ListenableBuilder(
            listenable: _writeController,
            builder: (context, _) {
              return _TypeBadge(type: _writeController.selectedType);
            },
          ),
        ],
      ),
    );
  }

  Widget _buildMetaLine(BuildContext context) {
    return ListenableBuilder(
      listenable: _writeController,
      builder: (context, _) {
        final timestamp = DateFormat('EEE, HH:mm').format(_writeController.timestamp);
        return Row(
          children: [
            Expanded(
              child: InkWell(
                onTap: _pickDate,
                borderRadius: BorderRadius.circular(8),
                child: Padding(
                  padding: const EdgeInsets.symmetric(vertical: 4),
                  child: Row(
                    children: [
                      Flexible(
                        child: Text(
                          '$timestamp  |  ${_writeController.characterCount} characters',
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: AppTheme.bodySmall.copyWith(
                            color: AppTheme.textSecondaryColor(context),
                            fontSize: 12,
                            letterSpacing: 0.2,
                          ),
                        ),
                      ),
                      const HGapXs(),
                      Icon(
                        Icons.edit_calendar_outlined,
                        size: 13,
                        color: AppTheme.textSecondaryColor(context).withValues(alpha: 0.7),
                      ),
                    ],
                  ),
                ),
              ),
            ),
            if (_writeController.isPinned)
              Icon(Icons.push_pin_rounded, size: 14, color: AppTheme.primaryColor),
          ],
        );
      },
    );
  }

  Widget _buildBottomBar(BuildContext context) {
    return Container(
      padding: const EdgeInsets.fromLTRB(16, 8, 16, 8),
      decoration: BoxDecoration(
        color: AppTheme.surface(context),
        border: Border(top: BorderSide(color: AppTheme.borderColor(context))),
      ),
      child: Row(
        children: [
          _CircleIconButton(
            icon: Icons.add_rounded,
            filled: true,
            onTap: _showAddBlockSheet,
          ),
          Expanded(
            child: ListenableBuilder(
              listenable: _writeController,
              builder: (context, _) {
                final timestamp = DateFormat('EEE, HH:mm').format(_writeController.timestamp);
                return Text(
                  '$timestamp  |  ${_writeController.characterCount} characters',
                  textAlign: TextAlign.center,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: AppTheme.bodySmall.copyWith(
                    color: AppTheme.textSecondaryColor(context),
                    fontSize: 11,
                  ),
                );
              },
            ),
          ),
          _CircleIconButton(
            icon: Icons.more_horiz_rounded,
            onTap: _openOptionsSheet,
          ),
        ],
      ),
    );
  }
}

class NoteTitleField extends StatelessWidget {
  final NoteWriteController controller;

  const NoteTitleField({
    super.key,
    required this.controller,
  });

  @override
  Widget build(BuildContext context) {
    return TextFormField(
      controller: controller.titleController,
      focusNode: controller.titleFocusNode,
      style: GoogleFonts.outfit(
        fontSize: 25,
        fontWeight: FontWeight.bold,
        height: 1.2,
        color: AppTheme.textPrimaryColor(context),
      ),
      maxLines: null,
      keyboardType: TextInputType.multiline,
      textInputAction: TextInputAction.newline,
      decoration: InputDecoration(
        hintText: 'Title',
        hintStyle: GoogleFonts.outfit(
          fontSize: 25,
          fontWeight: FontWeight.bold,
          color: AppTheme.hintColor(context),
        ),
        border: InputBorder.none,
        focusedBorder: InputBorder.none,
        enabledBorder: InputBorder.none,
        errorBorder: InputBorder.none,
        disabledBorder: InputBorder.none,
        contentPadding: EdgeInsets.zero,
        filled: false,
        isDense: true,
      ),
      validator: (val) {
        if (val == null || val.trim().isEmpty) {
          return 'Please enter a title';
        }
        return null;
      },
    );
  }
}

class _NoteBlocksEditor extends StatelessWidget {
  final NoteWriteController controller;

  const _NoteBlocksEditor({required this.controller});

  @override
  Widget build(BuildContext context) {
    return ListenableBuilder(
      listenable: controller,
      builder: (context, _) {
        return Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            for (final block in controller.blocks)
              Padding(
                key: ValueKey(block.id),
                padding: const EdgeInsets.only(bottom: 6),
                child: _NoteBlockTile(controller: controller, block: block),
              ),
          ],
        );
      },
    );
  }
}

class _NoteBlockTile extends StatelessWidget {
  final NoteWriteController controller;
  final NoteBlock block;

  const _NoteBlockTile({
    required this.controller,
    required this.block,
  });

  InputDecoration _borderless(BuildContext context, String hint) {
    return InputDecoration(
      hintText: hint,
      hintStyle: AppTheme.bodyLarge.copyWith(
        color: AppTheme.hintColor(context),
        fontSize: 16,
      ),
      border: InputBorder.none,
      focusedBorder: InputBorder.none,
      enabledBorder: InputBorder.none,
      errorBorder: InputBorder.none,
      disabledBorder: InputBorder.none,
      contentPadding: EdgeInsets.zero,
      filled: false,
      isDense: true,
    );
  }

  Widget _removeButton(BuildContext context) {
    return IconButton(
      onPressed: () => controller.removeBlock(block),
      icon: Icon(
        Icons.close_rounded,
        size: 16,
        color: AppTheme.textSecondaryColor(context).withValues(alpha: 0.5),
      ),
      constraints: const BoxConstraints(minWidth: 28, minHeight: 28),
      padding: EdgeInsets.zero,
      visualDensity: VisualDensity.compact,
    );
  }

  @override
  Widget build(BuildContext context) {
    final canRemove = block.controller.text.isEmpty && controller.blocks.length > 1;

    switch (block.kind) {
      case NoteBlockKind.checklist:
        return Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Padding(
              padding: const EdgeInsets.only(top: 4),
              child: GestureDetector(
                onTap: () => controller.toggleChecklist(block),
                child: AnimatedContainer(
                  duration: const Duration(milliseconds: 180),
                  width: 22,
                  height: 22,
                  decoration: BoxDecoration(
                    shape: BoxShape.circle,
                    color: block.isChecked ? AppTheme.primaryColor : Colors.transparent,
                    border: Border.all(
                      color: block.isChecked
                          ? AppTheme.primaryColor
                          : AppTheme.borderColor(context),
                      width: 1.6,
                    ),
                  ),
                  child: block.isChecked
                      ? const Icon(Icons.check_rounded, size: 14, color: Colors.white)
                      : null,
                ),
              ),
            ),
            const HGapSm(),
            Expanded(
              child: TextField(
                controller: block.controller,
                focusNode: block.focusNode,
                maxLines: null,
                keyboardType: TextInputType.multiline,
                style: AppTheme.bodyLarge.copyWith(
                  fontSize: 16,
                  height: 1.5,
                  color: block.isChecked
                      ? AppTheme.textSecondaryColor(context)
                      : AppTheme.textPrimaryColor(context),
                  decoration: block.isChecked ? TextDecoration.lineThrough : null,
                  decorationColor: AppTheme.textSecondaryColor(context),
                ),
                decoration: _borderless(context, 'Checklist item'),
              ),
            ),
            if (canRemove) _removeButton(context),
          ],
        );

      case NoteBlockKind.quote:
        return Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Expanded(
              child: Container(
                padding: const EdgeInsets.only(left: 12, top: 2, bottom: 2),
                decoration: BoxDecoration(
                  border: Border(
                    left: BorderSide(color: AppTheme.primaryColor, width: 3),
                  ),
                ),
                child: TextField(
                  controller: block.controller,
                  focusNode: block.focusNode,
                  maxLines: null,
                  keyboardType: TextInputType.multiline,
                  style: AppTheme.bodyLarge.copyWith(
                    fontSize: 16,
                    height: 1.55,
                    fontStyle: FontStyle.italic,
                    color: AppTheme.textSecondaryColor(context),
                  ),
                  decoration: _borderless(context, 'Quote or callout'),
                ),
              ),
            ),
            if (canRemove) _removeButton(context),
          ],
        );

      case NoteBlockKind.text:
        return Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Expanded(
              child: TextField(
                controller: block.controller,
                focusNode: block.focusNode,
                maxLines: null,
                keyboardType: TextInputType.multiline,
                style: AppTheme.bodyLarge.copyWith(
                  fontSize: 16,
                  height: 1.6,
                  color: AppTheme.textPrimaryColor(context),
                ),
                decoration: _borderless(context, 'Start writing...'),
              ),
            ),
            if (canRemove) _removeButton(context),
          ],
        );
    }
  }
}

class _CircleIconButton extends StatelessWidget {
  final IconData icon;
  final VoidCallback onTap;
  final bool filled;

  const _CircleIconButton({
    required this.icon,
    required this.onTap,
    this.filled = false,
  });

  @override
  Widget build(BuildContext context) {
    return Material(
      color: filled ? AppTheme.primaryColor : AppTheme.surface(context),
      shape: const CircleBorder(),
      child: InkWell(
        onTap: onTap,
        customBorder: const CircleBorder(),
        child: Container(
          width: 40,
          height: 40,
          alignment: Alignment.center,
          decoration: BoxDecoration(
            shape: BoxShape.circle,
            border: filled ? null : Border.all(color: AppTheme.borderColor(context)),
          ),
          child: Icon(
            icon,
            size: 19,
            color: filled ? Colors.white : AppTheme.textPrimaryColor(context),
          ),
        ),
      ),
    );
  }
}

class _TypeBadge extends StatelessWidget {
  final String type;

  const _TypeBadge({required this.type});

  @override
  Widget build(BuildContext context) {
    late final IconData icon;
    late final String label;
    late final Color color;

    switch (type) {
      case 'reminder':
        icon = Icons.notifications_active_outlined;
        label = 'Reminder';
        color = AppTheme.warningColor;
        break;
      case 'hidden':
        icon = Icons.lock_outline_rounded;
        label = 'Hidden';
        color = AppTheme.secondaryColor;
        break;
      default:
        icon = Icons.notes_rounded;
        label = 'Note';
        color = AppTheme.primaryColor;
    }

    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
      decoration: BoxDecoration(
        color: color.withValues(alpha: 0.12),
        borderRadius: BorderRadius.circular(20),
        border: Border.all(color: color.withValues(alpha: 0.4)),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(icon, size: 13, color: color),
          const HGapXs(),
          Text(
            label,
            style: AppTheme.bodySmall.copyWith(
              fontSize: 11,
              fontWeight: FontWeight.w700,
              color: color,
            ),
          ),
        ],
      ),
    );
  }
}

class _AddBlockSheet extends StatelessWidget {
  const _AddBlockSheet();

  @override
  Widget build(BuildContext context) {
    return Container(
      decoration: BoxDecoration(
        color: AppTheme.surface(context),
        borderRadius: const BorderRadius.vertical(top: Radius.circular(24)),
        border: Border(top: BorderSide(color: AppTheme.borderColor(context))),
      ),
      child: SafeArea(
        top: false,
        child: Padding(
          padding: const EdgeInsets.fromLTRB(20, 12, 20, 20),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Center(
                child: Container(
                  width: 36,
                  height: 4,
                  decoration: BoxDecoration(
                    color: AppTheme.borderColor(context),
                    borderRadius: BorderRadius.circular(2),
                  ),
                ),
              ),
              const VGapMd(),
              Text('Insert block', style: AppTheme.headingSmall.copyWith(fontSize: 16)),
              const VGapSm(),
              _AddBlockOption(
                icon: Icons.notes_rounded,
                label: 'Text',
                description: 'A plain paragraph',
                onTap: () => Navigator.pop(context, NoteBlockKind.text),
              ),
              _AddBlockOption(
                icon: Icons.check_circle_outline_rounded,
                label: 'Checklist',
                description: 'A todo item with a circular checkbox',
                onTap: () => Navigator.pop(context, NoteBlockKind.checklist),
              ),
              _AddBlockOption(
                icon: Icons.format_quote_rounded,
                label: 'Quote',
                description: 'An indented callout with an accent bar',
                onTap: () => Navigator.pop(context, NoteBlockKind.quote),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _AddBlockOption extends StatelessWidget {
  final IconData icon;
  final String label;
  final String description;
  final VoidCallback onTap;

  const _AddBlockOption({
    required this.icon,
    required this.label,
    required this.description,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    return InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(12),
      child: Padding(
        padding: const EdgeInsets.symmetric(vertical: 12),
        child: Row(
          children: [
            Container(
              width: 38,
              height: 38,
              alignment: Alignment.center,
              decoration: BoxDecoration(
                color: AppTheme.primaryColor.withValues(alpha: 0.12),
                borderRadius: BorderRadius.circular(10),
              ),
              child: Icon(icon, size: 19, color: AppTheme.primaryColor),
            ),
            const HGapMd(),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    label,
                    style: AppTheme.bodyLarge.copyWith(
                      fontWeight: FontWeight.w600,
                      fontSize: 15,
                    ),
                  ),
                  const VGapXs(),
                  Text(
                    description,
                    style: AppTheme.bodySmall.copyWith(
                      color: AppTheme.textSecondaryColor(context),
                    ),
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}
