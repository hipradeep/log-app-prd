import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:log/core/core_ui.dart';
import '../models/note_color.dart';
import '../models/note_entity.dart';

/// Bottom sheet with the note's appearance, type and quick actions.
///
/// All optional callbacks are provided by the note editor; list screens keep
/// passing only [onDelete] / [onPinToggle] and the extra rows stay hidden.
class NoteOptionsSheet extends StatefulWidget {
  final NoteEntity entry;
  final VoidCallback onDelete;
  final VoidCallback? onPinToggle;
  final ValueChanged<String>? onColorSelected;
  final String? selectedColorHex;
  final ValueChanged<String>? onTypeChanged;
  final String? selectedType;
  final List<String>? tags;
  final ValueChanged<List<String>>? onTagsChanged;
  final VoidCallback? onDuplicate;

  const NoteOptionsSheet({
    super.key,
    required this.entry,
    required this.onDelete,
    this.onPinToggle,
    this.onColorSelected,
    this.selectedColorHex,
    this.onTypeChanged,
    this.selectedType,
    this.tags,
    this.onTagsChanged,
    this.onDuplicate,
  });

  @override
  State<NoteOptionsSheet> createState() => _NoteOptionsSheetState();
}

class _NoteOptionsSheetState extends State<NoteOptionsSheet> {
  static const List<({String value, String label, IconData icon})> _types = [
    (value: 'note', label: 'Note', icon: Icons.notes_rounded),
    (value: 'reminder', label: 'Reminder', icon: Icons.notifications_active_outlined),
    (value: 'hidden', label: 'Hide', icon: Icons.lock_outline_rounded),
  ];

  late String _type;
  late String? _colorHex;
  late List<String> _tags;

  @override
  void initState() {
    super.initState();
    _type = widget.selectedType ?? widget.entry.type;
    _colorHex = NoteColorTag.normalizeHex(widget.selectedColorHex ?? widget.entry.color);
    _tags = NoteColorTag.visibleTags(widget.tags ?? widget.entry.tags);
  }

  bool _isColorSelected(NoteColorOption option) {
    final selected = _colorHex?.toUpperCase();
    if (option.hex.isEmpty) return selected == null || selected.isEmpty;
    return option.hex.toUpperCase() == selected;
  }

  Future<void> _confirmAndDelete(BuildContext context) async {
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        backgroundColor: AppTheme.surface(dialogContext),
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(AppTheme.defaultBorderRadius),
        ),
        title: Text('Delete Note?', style: AppTheme.headingSmall),
        content: Text(
          'This note will be permanently deleted. This action cannot be undone.',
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
              style: TextStyle(color: AppTheme.errorColor, fontWeight: FontWeight.bold),
            ),
          ),
        ],
      ),
    );

    if (confirmed != true || !context.mounted) return;
    Navigator.pop(context);
    widget.onDelete();
  }

  Future<void> _share(BuildContext context) async {
    final title = widget.entry.title.trim();
    final content = widget.entry.content.trim();
    final text = [
      if (title.isNotEmpty) title,
      if (content.isNotEmpty) content,
    ].join('\n\n');
    await Clipboard.setData(ClipboardData(text: text));
    if (!context.mounted) return;
    AppToast.show(context: context, message: 'Note copied to clipboard');
  }

  Future<void> _openLabels(BuildContext context) async {
    final result = await showModalBottomSheet<List<String>>(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
      builder: (_) => _LabelsSheet(initialTags: _tags),
    );
    if (result == null || !mounted) return;
    setState(() => _tags = result);
    widget.onTagsChanged?.call(result);
  }

  @override
  Widget build(BuildContext context) {
    final title = widget.entry.title.trim();
    return Container(
      decoration: BoxDecoration(
        color: AppTheme.surface(context),
        borderRadius: const BorderRadius.vertical(top: Radius.circular(24)),
        border: Border(top: BorderSide(color: AppTheme.borderColor(context))),
      ),
      child: SafeArea(
        top: false,
        child: SingleChildScrollView(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              const VGapSm(),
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
              Padding(
                padding: const EdgeInsets.symmetric(horizontal: 20),
                child: Text(
                  title.isEmpty ? 'Untitled' : title,
                  style: AppTheme.headingSmall.copyWith(fontSize: 16),
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                ),
              ),
              if (widget.onColorSelected != null) ...[
                const VGapMd(),
                _buildColorRow(context),
              ],
              if (widget.onTypeChanged != null) ...[
                const VGapMd(),
                _buildTypeRow(context),
              ],
              const VGapMd(),
              Divider(height: 1, color: AppTheme.borderColor(context)),
              if (widget.onPinToggle != null)
                _SheetAction(
                  icon: widget.entry.isPinned
                      ? Icons.push_pin_rounded
                      : Icons.push_pin_outlined,
                  label: widget.entry.isPinned ? 'Unpin note' : 'Pin note',
                  onTap: () {
                    Navigator.pop(context);
                    widget.onPinToggle!();
                  },
                ),
              if (widget.onDuplicate != null)
                _SheetAction(
                  icon: Icons.copy_rounded,
                  label: 'Make a copy',
                  onTap: () {
                    Navigator.pop(context);
                    widget.onDuplicate!();
                  },
                ),
              _SheetAction(
                icon: Icons.share_outlined,
                label: 'Share',
                onTap: () => _share(context),
              ),
              if (widget.onTagsChanged != null)
                _SheetAction(
                  icon: Icons.label_outline_rounded,
                  label: 'Labels',
                  onTap: () => _openLabels(context),
                ),
              _SheetAction(
                icon: Icons.delete_outline_rounded,
                label: 'Delete note',
                color: AppTheme.errorColor,
                onTap: () => _confirmAndDelete(context),
              ),
              const VGapSm(),
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildColorRow(BuildContext context) {
    return SizedBox(
      height: 40,
      child: ListView.separated(
        scrollDirection: Axis.horizontal,
        padding: const EdgeInsets.symmetric(horizontal: 20),
        itemCount: NoteColorTag.options.length,
        separatorBuilder: (_, _) => const HGapSm(),
        itemBuilder: (context, index) {
          final option = NoteColorTag.options[index];
          final isSelected = _isColorSelected(option);
          return GestureDetector(
            onTap: () {
              setState(() => _colorHex = option.hex.isEmpty ? null : option.hex);
              widget.onColorSelected!(option.hex);
            },
            child: Container(
              width: 36,
              height: 36,
              decoration: BoxDecoration(
                color: option.color.withValues(alpha: 0.16),
                shape: BoxShape.circle,
                border: Border.all(
                  color: isSelected ? option.color : AppTheme.borderColor(context),
                  width: isSelected ? 2 : 1,
                ),
              ),
              child: Center(
                child: isSelected
                    ? Icon(Icons.check_rounded, size: 18, color: option.color)
                    : option.hex.isEmpty
                        ? Icon(Icons.block_rounded, size: 16, color: option.color)
                        : null,
              ),
            ),
          );
        },
      ),
    );
  }

  Widget _buildTypeRow(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 20),
      child: Row(
        children: [
          for (int i = 0; i < _types.length; i++) ...[
            if (i > 0) const HGapSm(),
            _TypeChip(
              label: _types[i].label,
              icon: _types[i].icon,
              isSelected: _type == _types[i].value,
              onTap: () {
                setState(() => _type = _types[i].value);
                widget.onTypeChanged!(_types[i].value);
              },
            ),
          ],
        ],
      ),
    );
  }

}

class _TypeChip extends StatelessWidget {
  final String label;
  final IconData icon;
  final bool isSelected;
  final VoidCallback onTap;

  const _TypeChip({
    required this.label,
    required this.icon,
    required this.isSelected,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    final accent = AppTheme.primaryAccentColor(context);
    return InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(20),
      child: AnimatedContainer(
        duration: const Duration(milliseconds: 200),
        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 7),
        decoration: BoxDecoration(
          color: isSelected
              ? accent.withValues(alpha: 0.14)
              : AppTheme.surface(context).withValues(alpha: 0.4),
          borderRadius: BorderRadius.circular(20),
          border: Border.all(
            color: isSelected ? accent : AppTheme.borderColor(context),
            width: isSelected ? 1.5 : 1,
          ),
        ),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(
              icon,
              size: 15,
              color: isSelected ? accent : AppTheme.textSecondaryColor(context),
            ),
            const HGapXs(),
            Text(
              label,
              style: AppTheme.bodySmall.copyWith(
                color: isSelected ? accent : AppTheme.textSecondaryColor(context),
                fontWeight: isSelected ? FontWeight.bold : FontWeight.w500,
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _SheetAction extends StatelessWidget {
  final IconData icon;
  final String label;
  final Color? color;
  final VoidCallback onTap;

  const _SheetAction({
    required this.icon,
    required this.label,
    required this.onTap,
    this.color,
  });

  @override
  Widget build(BuildContext context) {
    final resolvedColor = color ?? AppTheme.textPrimaryColor(context);
    return InkWell(
      onTap: onTap,
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 14),
        child: Row(
          children: [
            Icon(icon, size: 20, color: resolvedColor),
            const HGapMd(),
            Expanded(
              child: Text(
                label,
                style: AppTheme.bodyLarge.copyWith(
                  fontSize: 15,
                  color: resolvedColor,
                  fontWeight: FontWeight.w500,
                ),
              ),
            ),
            Icon(
              Icons.chevron_right_rounded,
              size: 18,
              color: AppTheme.textSecondaryColor(context).withValues(alpha: 0.6),
            ),
          ],
        ),
      ),
    );
  }
}

class _LabelsSheet extends StatefulWidget {
  final List<String> initialTags;

  const _LabelsSheet({required this.initialTags});

  @override
  State<_LabelsSheet> createState() => _LabelsSheetState();
}

class _LabelsSheetState extends State<_LabelsSheet> {
  late List<String> _tags;
  final TextEditingController _input = TextEditingController();
  final FocusNode _inputFocus = FocusNode();

  @override
  void initState() {
    super.initState();
    _tags = List<String>.from(widget.initialTags);
  }

  @override
  void dispose() {
    _input.dispose();
    _inputFocus.dispose();
    super.dispose();
  }

  void _addLabel() {
    final value = _input.text.trim();
    if (value.isEmpty || _tags.contains(value)) {
      _input.clear();
      return;
    }
    setState(() => _tags.add(value));
    _input.clear();
    _inputFocus.requestFocus();
  }

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: EdgeInsets.only(bottom: MediaQuery.viewInsetsOf(context).bottom),
      child: Container(
        decoration: BoxDecoration(
          color: AppTheme.surface(context),
          borderRadius: const BorderRadius.vertical(top: Radius.circular(24)),
          border: Border(top: BorderSide(color: AppTheme.borderColor(context))),
        ),
        child: SafeArea(
          top: false,
          child: Padding(
            padding: const EdgeInsets.fromLTRB(20, 12, 20, 16),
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
                Text('Labels', style: AppTheme.headingSmall.copyWith(fontSize: 16)),
                const VGapMd(),
                if (_tags.isEmpty)
                  Text(
                    'No labels yet. Add one below.',
                    style: AppTheme.bodySmall.copyWith(
                      color: AppTheme.textSecondaryColor(context),
                    ),
                  )
                else
                  Wrap(
                    spacing: 8,
                    runSpacing: 8,
                    children: _tags
                        .map(
                          (tag) => InputChip(
                            label: Text(tag),
                            onDeleted: () => setState(() => _tags.remove(tag)),
                            backgroundColor: AppTheme.primaryColor.withValues(alpha: 0.12),
                            side: BorderSide(color: AppTheme.borderColor(context)),
                            labelStyle: AppTheme.bodySmall.copyWith(
                              color: AppTheme.textPrimaryColor(context),
                            ),
                          ),
                        )
                        .toList(),
                  ),
                const VGapMd(),
                TextField(
                  controller: _input,
                  focusNode: _inputFocus,
                  textInputAction: TextInputAction.done,
                  onSubmitted: (_) => _addLabel(),
                  style: AppTheme.bodyMedium.copyWith(
                    color: AppTheme.textPrimaryColor(context),
                  ),
                  decoration: InputDecoration(
                    hintText: 'Add a label',
                    suffixIcon: IconButton(
                      icon: const Icon(Icons.add_rounded),
                      onPressed: _addLabel,
                    ),
                  ),
                ),
                const VGapMd(),
                ElevatedButton(
                  onPressed: () => Navigator.pop(context, _tags),
                  child: const Text('Done'),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
