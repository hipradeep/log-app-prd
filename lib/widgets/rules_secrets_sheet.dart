import 'dart:async';
import 'dart:ui';
import 'package:flutter/material.dart';
import '../models/note_entity.dart';
import '../services/note_service.dart';
import '../services/service_locator.dart';
import '../theme/app_theme.dart';
import 'app_spacers.dart';
import 'app_text_action_button.dart';
import 'app_toast.dart';
import 'sheet_add_button.dart';
import 'sheet_header_buttons.dart';
import 'sheet_icon_button.dart';
import 'sheet_list_row.dart';

class RulesSecretsSheet extends StatefulWidget {
  const RulesSecretsSheet({super.key});

  @override
  State<RulesSecretsSheet> createState() => _RulesSecretsSheetState();
}

class _RulesSecretsSheetState extends State<RulesSecretsSheet> {
  late final NoteService _service;
  StreamSubscription<List<NoteEntity>>? _subscription;

  final TextEditingController _titleController = TextEditingController();
  final TextEditingController _contentController = TextEditingController();
  final FocusNode _titleFocusNode = FocusNode();
  final FocusNode _contentFocusNode = FocusNode();

  List<NoteEntity> _items = const [];
  bool _isLoading = true;
  Object? _loadError;

  bool _showEditor = false;
  bool _isSaving = false;
  NoteEntity? _activeItem;
  String? _deleteCandidateId;

  String _lastSavedTitle = '';
  String _lastSavedContent = '';

  @override
  void initState() {
    super.initState();
    _service = getIt<NoteService>();
    _subscribe();
  }

  @override
  void dispose() {
    _subscription?.cancel();
    _titleController.dispose();
    _contentController.dispose();
    _titleFocusNode.dispose();
    _contentFocusNode.dispose();
    super.dispose();
  }

  void _subscribe() {
    _subscription?.cancel();
    _isLoading = true;
    _loadError = null;
    _subscription = _service.getHiddenNotesStream().listen(
      (items) {
        if (!mounted) return;
        if (_showEditor) {
          _items = items;
          _isLoading = false;
          return;
        }
        setState(() {
          _items = items;
          _isLoading = false;
        });
      },
      onError: (Object error) {
        if (!mounted) return;
        setState(() {
          _isLoading = false;
          _loadError = error;
        });
      },
    );
  }

  void _openEditor([NoteEntity? item]) {
    final title = item?.title ?? '';
    final content = item?.content ?? '';
    _titleController.text = title;
    _contentController.text = content;
    _titleController.selection = TextSelection.collapsed(offset: title.length);
    _contentController.selection = TextSelection.collapsed(offset: content.length);
    setState(() {
      _activeItem = item;
      _deleteCandidateId = null;
      _lastSavedTitle = title;
      _lastSavedContent = content;
      _showEditor = true;
    });
  }

  void _returnToList() {
    FocusScope.of(context).unfocus();
    setState(() {
      _showEditor = false;
      _isSaving = false;
      _activeItem = null;
    });
  }

  Future<void> _saveAndReturnToList() async {
    if (_isSaving) return;

    final title = _titleController.text.trim();
    final content = _contentController.text.trim();
    final isModified =
        title != _lastSavedTitle || content != _lastSavedContent;

    if ((title.isEmpty && content.isEmpty) || !isModified) {
      _returnToList();
      return;
    }

    setState(() => _isSaving = true);
    try {
      final item = _activeItem;
      if (item == null) {
        await _service.addEntry(
          title,
          content,
          '🔒',
          const <String>[],
          isPinned: false,
          type: 'hidden',
        );
      } else {
        await _service.updateEntry(
          item.id,
          title,
          content,
          item.mood,
          item.tags,
          isPinned: item.isPinned,
          type: 'hidden',
        );
      }
      if (!mounted) return;
      _returnToList();
    } catch (e) {
      if (!mounted) return;
      setState(() => _isSaving = false);
      AppToast.show(
        context: context,
        message: 'Failed to save: $e',
        backgroundColor: AppTheme.errorColor,
      );
    }
  }

  Future<void> _confirmDelete(NoteEntity item) async {
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        backgroundColor: AppTheme.surface(dialogContext),
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(AppTheme.defaultBorderRadius),
        ),
        title: Text('Delete Note?', style: AppTheme.headingSmall),
        content: Text(
          'Are you sure you want to delete this note? This action cannot be undone.',
          style: AppTheme.bodyMedium,
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(dialogContext, false),
            child: Text(
              'CANCEL',
              style: TextStyle(color: AppTheme.textSecondaryColor(dialogContext)),
            ),
          ),
          TextButton(
            onPressed: () => Navigator.pop(dialogContext, true),
            child: const Text(
              'DELETE',
              style: TextStyle(
                color: AppTheme.errorColor,
                fontWeight: FontWeight.bold,
              ),
            ),
          ),
        ],
      ),
    );

    if (confirmed != true) return;

    try {
      await _service.deleteEntry(item.id);
      if (!mounted) return;
      setState(() => _deleteCandidateId = null);
      AppToast.show(
        context: context,
        message: 'Note deleted',
        backgroundColor: AppTheme.errorColor,
      );
    } catch (e) {
      if (!mounted) return;
      AppToast.show(
        context: context,
        message: 'Failed to delete: $e',
        backgroundColor: AppTheme.errorColor,
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    Theme.of(context);

    return PopScope(
      canPop: !_showEditor,
      onPopInvokedWithResult: (didPop, result) {
        if (!didPop && _showEditor) {
          _saveAndReturnToList();
        }
      },
      child: Padding(
        padding: EdgeInsets.only(bottom: MediaQuery.viewInsetsOf(context).bottom),
        child: Container(
          decoration: BoxDecoration(
            color: AppTheme.background(context).withValues(alpha: 0.95),
            borderRadius: const BorderRadius.vertical(top: Radius.circular(32)),
            border: Border.all(color: AppTheme.borderColor(context), width: 1),
            boxShadow: [
              BoxShadow(
                color: AppTheme.shadowColor(context),
                blurRadius: 40,
                offset: const Offset(0, -10),
              ),
            ],
          ),
          child: ClipRRect(
            borderRadius: const BorderRadius.vertical(top: Radius.circular(32)),
            child: BackdropFilter(
              filter: ImageFilter.blur(sigmaX: 15, sigmaY: 15),
              child: SafeArea(
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    const VGapMd(),
                    Center(
                      child: Container(
                        width: 40,
                        height: 4,
                        decoration: BoxDecoration(
                          color: AppTheme.borderColor(context),
                          borderRadius: BorderRadius.circular(2),
                        ),
                      ),
                    ),
                    const VGapMd(),
                    Flexible(
                      child: AnimatedSize(
                        duration: const Duration(milliseconds: 250),
                        curve: Curves.easeOutCubic,
                        alignment: Alignment.topCenter,
                        child: AnimatedSwitcher(
                          duration: const Duration(milliseconds: 200),
                          switchInCurve: Curves.easeOut,
                          switchOutCurve: Curves.easeIn,
                          child: _showEditor ? _buildEditor(context) : _buildList(context),
                        ),
                      ),
                    ),
                    const VGapSm(),
                  ],
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }

  Widget _buildList(BuildContext context) {
    return Column(
      key: const ValueKey('list'),
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Padding(
          padding: const EdgeInsets.symmetric(horizontal: 24),
          child: Row(
            children: [
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      'Personal Notes',
                      style: AppTheme.headingMedium.copyWith(fontSize: 22),
                      overflow: TextOverflow.ellipsis,
                    ),
                    if (!_isLoading && _loadError == null) ...[
                      const VGapXs(),
                      Text(
                        _items.length == 1 ? '1 saved item' : '${_items.length} saved items',
                        style: AppTheme.bodySmall.copyWith(
                          color: AppTheme.textSecondaryColor(context),
                        ),
                      ),
                    ],
                  ],
                ),
              ),
              const SheetCloseButton(),
            ],
          ),
        ),
        const VGapMd(),
        Divider(color: AppTheme.borderColor(context), height: 1, indent: 24, endIndent: 24),
        Flexible(child: _buildListBody(context)),
        SheetAddButton(label: 'Add Note', onTap: () => _openEditor()),
      ],
    );
  }

  Widget _buildListBody(BuildContext context) {
    if (_loadError != null) {
      return Padding(
        padding: const EdgeInsets.fromLTRB(24, 24, 24, 24),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(
              Icons.cloud_off_rounded,
              size: 32,
              color: AppTheme.errorColor.withValues(alpha: 0.8),
            ),
            const VGapSm(),
            Text(
              'Could not load notes',
              textAlign: TextAlign.center,
              style: AppTheme.bodyMedium.copyWith(
                color: AppTheme.textPrimaryColor(context),
                fontWeight: FontWeight.w600,
              ),
            ),
            const VGapXs(),
            Text(
              '$_loadError',
              textAlign: TextAlign.center,
              maxLines: 3,
              overflow: TextOverflow.ellipsis,
              style: AppTheme.bodySmall.copyWith(
                color: AppTheme.textSecondaryColor(context),
              ),
            ),
            const VGapMd(),
            AppTextActionButton(
              label: 'Retry',
              onPressed: () => setState(_subscribe),
            ),
          ],
        ),
      );
    }

    if (_isLoading) {
      return const Padding(
        padding: EdgeInsets.all(32),
        child: Center(child: CircularProgressIndicator()),
      );
    }

    if (_items.isEmpty) return _buildEmptyState(context);

    return ListView.separated(
      shrinkWrap: true,
      physics: const BouncingScrollPhysics(),
      padding: EdgeInsets.zero,
      itemCount: _items.length,
      separatorBuilder: (context, index) => Divider(
        color: AppTheme.borderColor(context),
        height: 1,
        indent: 24,
        endIndent: 24,
      ),
      itemBuilder: (context, index) {
        final item = _items[index];
        final isDeleteCandidate = _deleteCandidateId == item.id;
        return SheetListRow(
          key: ValueKey(item.id),
          index: index + 1,
          title: item.title.isEmpty ? 'Untitled' : item.title,
          showDelete: isDeleteCandidate,
          onTap: () {
            if (_deleteCandidateId != null) {
              setState(() => _deleteCandidateId = null);
              return;
            }
            _openEditor(item);
          },
          onLongPress: () => setState(() {
            _deleteCandidateId = isDeleteCandidate ? null : item.id;
          }),
          onDelete: () => _confirmDelete(item),
        );
      },
    );
  }

  Widget _buildEmptyState(BuildContext context) {
    final primary = AppTheme.primaryColor;

    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 24, vertical: 28),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          Container(
            padding: const EdgeInsets.all(18),
            decoration: BoxDecoration(
              shape: BoxShape.circle,
              gradient: LinearGradient(
                begin: Alignment.topLeft,
                end: Alignment.bottomRight,
                colors: [
                  primary.withValues(alpha: 0.22),
                  primary.withValues(alpha: 0.04),
                ],
              ),
              border: Border.all(color: primary.withValues(alpha: 0.25), width: 1),
              boxShadow: [
                BoxShadow(
                  color: primary.withValues(alpha: 0.18),
                  blurRadius: 28,
                  spreadRadius: 2,
                ),
              ],
            ),
            child: Icon(Icons.menu_book_rounded, size: 32, color: primary),
          ),
          const VGapLg(),
          Text(
            'No notes yet',
            style: AppTheme.headingSmall.copyWith(fontSize: 16),
          ),
          const VGapXs(),
          Text(
            'Keep your personal notes in one place.',
            textAlign: TextAlign.center,
            style: AppTheme.bodySmall.copyWith(
              color: AppTheme.textSecondaryColor(context),
              height: 1.4,
            ),
          ),
        ],
      ),
    );
  }

  InputDecoration _borderlessInput({
    required String hint,
    required TextStyle hintStyle,
  }) {
    return InputDecoration(
      hintText: hint,
      hintStyle: hintStyle,
      border: InputBorder.none,
      focusedBorder: InputBorder.none,
      enabledBorder: InputBorder.none,
      errorBorder: InputBorder.none,
      disabledBorder: InputBorder.none,
      contentPadding: EdgeInsets.zero,
      filled: false,
    );
  }

  Widget _buildEditor(BuildContext context) {
    final isNew = _activeItem == null;

    return Column(
      key: const ValueKey('editor'),
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Padding(
          padding: const EdgeInsets.symmetric(horizontal: 16),
          child: Row(
            children: [
              SheetBackButton(onPressed: _saveAndReturnToList),
              const HGapSm(),
              Expanded(
                child: Text(
                  isNew ? 'New Note' : 'Edit Note',
                  style: AppTheme.headingMedium.copyWith(fontSize: 20),
                  overflow: TextOverflow.ellipsis,
                ),
              ),
              SheetIconButton(
                tooltip: 'Save',
                onPressed: _isSaving ? null : _saveAndReturnToList,
                gradient: _isSaving ? null : AppTheme.primaryGradient,
                backgroundColor: AppTheme.surface(context).withValues(alpha: 0.3),
                iconColor: Colors.white,
                child: _isSaving
                    ? const SizedBox(
                        width: 18,
                        height: 18,
                        child: CircularProgressIndicator(
                          strokeWidth: 2,
                          color: Colors.white,
                        ),
                      )
                    : const Icon(Icons.check_rounded, size: 20),
              ),
            ],
          ),
        ),
        const VGapSm(),
        Divider(color: AppTheme.borderColor(context), height: 1, indent: 24, endIndent: 24),
        Flexible(
          child: SingleChildScrollView(
            physics: const BouncingScrollPhysics(),
            padding: const EdgeInsets.fromLTRB(24, 16, 24, 16),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                TextField(
                  controller: _titleController,
                  focusNode: _titleFocusNode,
                  style: AppTheme.headingMedium.copyWith(fontSize: 24),
                  maxLines: null,
                  keyboardType: TextInputType.multiline,
                  textInputAction: TextInputAction.next,
                  onSubmitted: (_) => _contentFocusNode.requestFocus(),
                  decoration: _borderlessInput(
                    hint: 'Title',
                    hintStyle: AppTheme.headingMedium.copyWith(
                      fontSize: 24,
                      color: AppTheme.hintColor(context),
                    ),
                  ),
                ),
                const VGapSm(),
                Divider(color: AppTheme.borderColor(context), height: 1),
                const VGapSm(),
                TextField(
                  controller: _contentController,
                  focusNode: _contentFocusNode,
                  style: AppTheme.bodyMedium.copyWith(
                    fontSize: 16,
                    height: 1.6,
                    color: AppTheme.textPrimaryColor(context),
                  ),
                  maxLines: null,
                  minLines: 4,
                  keyboardType: TextInputType.multiline,
                  decoration: _borderlessInput(
                    hint: 'Write your note...',
                    hintStyle: AppTheme.bodyMedium.copyWith(
                      fontSize: 16,
                      color: AppTheme.hintColor(context),
                    ),
                  ),
                ),
              ],
            ),
          ),
        ),
      ],
    );
  }
}

