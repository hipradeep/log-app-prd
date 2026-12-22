import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:intl/intl.dart' hide TextDirection;
import '../theme/app_theme.dart';
import '../widgets/app_spacers.dart';
import '../widgets/full_screen_page.dart';
import '../widgets/expandable_description.dart';
import '../models/activity.dart';
import '../widgets/app_popup_menu_button.dart';
import '../widgets/app_text_action_button.dart';
import '../widgets/duration_preset_selector.dart';
import '../widgets/emoji_picker.dart';
import '../widgets/pause_activity_sheet.dart';
import 'manage_labels_screen.dart';

class AddActivityScreen extends StatefulWidget {
  final Function(String name, String trackingType, int targetCount, {
    List<int> repeatDays,
    String? scheduledTime,
    DateTime? startDate,
    DateTime? endDate,
    List<String> subTaskTemplates,
    String? description,
    bool reminderEnabled,
    double weight,
    int points,
    int focusDuration,
    int? defaultDurationMinutes,
    bool isPomodoroFocusEnabled,
    String? symbolType,
    String? symbolValue,
  }) onAdd;
  final Activity? initialActivity;
  final String? initialTrackingType;
  final Function(String name, String trackingType, int targetCount, {
    List<int> repeatDays,
    String? scheduledTime,
    DateTime? startDate,
    DateTime? endDate,
    List<String> subTaskTemplates,
    String? description,
    bool reminderEnabled,
    double weight,
    int points,
    int focusDuration,
    int? defaultDurationMinutes,
    bool isPomodoroFocusEnabled,
    String? symbolType,
    String? symbolValue,
  })? onEdit;
  final VoidCallback? onDelete;
  final VoidCallback? onToggleActive;
  final ValueChanged<DateTime?>? onPause;

  const AddActivityScreen({
    super.key,
    required this.onAdd,
    this.initialActivity,
    this.initialTrackingType,
    this.onEdit,
    this.onDelete,
    this.onToggleActive,
    this.onPause,
  });

  @override
  State<AddActivityScreen> createState() => _AddActivityScreenState();
}

class _AddActivityScreenState extends State<AddActivityScreen> with WidgetsBindingObserver {
  final TextEditingController _activityNameController = TextEditingController();
  final TextEditingController _descriptionController = TextEditingController();
  final TextEditingController _subTaskInputController = TextEditingController();
  final List<String> _subTasks = [];
  final FocusNode _focusNode = FocusNode();
  String _trackingType = 'single'; // 'single' or 'multiple'
  bool _canUnfocus = false;
  final Set<int> _draggedIndices = {};
  bool _dragSelectMode = true;
  bool _reminderEnabled = true;
  double _weight = 1.0;
  int _points = 10;
  int _focusDuration = 25;
  int? _defaultDurationMinutes;
  bool _defaultDurationExpanded = false;
  bool _isPomodoroFocusEnabled = false;
  bool _dateRangeExpanded = false;
  bool _optionsExpanded = false;
  bool _weightExpanded = false;
  bool _rewardExpanded = false;
  String? _symbolValue;

  // Schedule fields
  List<int> _repeatDays = [1, 2, 3, 4, 5, 6, 7];
  TimeOfDay? _scheduledTime;
  DateTime? _startDate;
  DateTime? _endDate;
  TimeOfDay? _subTaskTime;

  static const _dayLabels = ['M', 'T', 'W', 'T', 'F', 'S', 'S'];
  static const _dayValues = [1, 2, 3, 4, 5, 6, 7];

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    if (widget.initialActivity != null) {
      final a = widget.initialActivity!;
      _activityNameController.text = a.name;
      _descriptionController.text = a.description ?? '';
      _trackingType = a.trackingType;
      _repeatDays = List<int>.from(a.repeatDays);
      if (a.scheduledTime != null) {
        final parts = a.scheduledTime!.split(':');
        _scheduledTime = TimeOfDay(
          hour: int.parse(parts[0]),
          minute: int.parse(parts[1]),
        );
      }
      _startDate = a.startDate;
      _endDate = a.endDate;
      if (a.subTaskTemplates.isNotEmpty) {
        _subTasks.addAll(a.subTaskTemplates);
      }
      _reminderEnabled = a.reminderEnabled;
      _weight = a.weight;
      _points = a.points;
      _focusDuration = a.focusDuration;
      _defaultDurationMinutes = a.defaultDurationMinutes;
      _isPomodoroFocusEnabled = a.isPomodoroFocusEnabled;
      _symbolValue = a.symbolValue;
    } else if (widget.initialTrackingType != null) {
      _trackingType = widget.initialTrackingType!;
    }

  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    _activityNameController.dispose();
    _descriptionController.dispose();
    _subTaskInputController.dispose();
    _focusNode.dispose();
    super.dispose();
  }

  @override
  void didChangeMetrics() {
    super.didChangeMetrics();
    if (mounted) {
      final view = View.of(context);
      final bottomInset = view.viewInsets.bottom;
      if (bottomInset > 0) {
        _canUnfocus = true;
      } else if (bottomInset == 0 && _canUnfocus) {
        if (_focusNode.hasFocus) {
          _focusNode.unfocus();
        }
        _canUnfocus = false;
      }
    }
  }

  String? _formatTimeOfDay(TimeOfDay? t) {
    if (t == null) return null;
    final h = t.hour.toString().padLeft(2, '0');
    final m = t.minute.toString().padLeft(2, '0');
    return '$h:$m';
  }

  String _formatTimeForDisplay(TimeOfDay t) {
    final hour = t.hourOfPeriod == 0 ? 12 : t.hourOfPeriod;
    final minute = t.minute.toString().padLeft(2, '0');
    final period = t.period == DayPeriod.am ? 'AM' : 'PM';
    return '$hour:$minute $period';
  }

  void _submit() {
    final name = _activityNameController.text.trim();
    if (name.isEmpty) return;

    if (_trackingType == 'multiple' && _subTasks.isEmpty) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('At least one recurring task is required for Multiple activities.'),
          backgroundColor: AppTheme.errorColor,
        ),
      );
      return;
    }

    final timeStr = _trackingType == 'multiple' ? null : _formatTimeOfDay(_scheduledTime);
    final finalSubTasks = _trackingType == 'multiple'
        ? _subTasks
        : (_trackingType == 'single'
            ? <String>[timeStr != null ? '$name|$timeStr' : name]
            : <String>[]);
    final finalTargetCount = _trackingType == 'single'
        ? 1
        : (_trackingType == 'multiple' ? finalSubTasks.length : 1);

    final descriptionStr = _descriptionController.text.trim().isEmpty ? null : _descriptionController.text.trim();

    if (widget.initialActivity != null && widget.onEdit != null) {
      widget.onEdit!(
        name,
        _trackingType,
        finalTargetCount,
        repeatDays: _repeatDays,
        scheduledTime: timeStr,
        startDate: _startDate,
        endDate: _endDate,
        subTaskTemplates: finalSubTasks,
        description: descriptionStr,
        reminderEnabled: _reminderEnabled,
        weight: _weight,
        points: _points,
        focusDuration: _focusDuration,
        defaultDurationMinutes: _defaultDurationMinutes ?? 0,
        isPomodoroFocusEnabled: _isPomodoroFocusEnabled,
        symbolType: _symbolValue != null
            ? (HourLogLabelConfig.isEmoji(_symbolValue!) ? 'emoji' : 'icon')
            : null,
        symbolValue: _symbolValue,
      );
    } else {
      widget.onAdd(
        name,
        _trackingType,
        finalTargetCount,
        repeatDays: _repeatDays,
        scheduledTime: timeStr,
        startDate: _startDate,
        endDate: _endDate,
        subTaskTemplates: finalSubTasks,
        description: descriptionStr,
        reminderEnabled: _reminderEnabled,
        weight: _weight,
        points: _points,
        focusDuration: _focusDuration,
        defaultDurationMinutes: _defaultDurationMinutes ?? 0,
        isPomodoroFocusEnabled: _isPomodoroFocusEnabled,
        symbolType: _symbolValue != null
            ? (HourLogLabelConfig.isEmoji(_symbolValue!) ? 'emoji' : 'icon')
            : null,
        symbolValue: _symbolValue,
      );
    }
    Navigator.pop(context);
  }

  Future<void> _pickIcon() async {
    final picked = await EmojiPicker.showSymbolPicker(
      context,
      currentValue: _symbolValue ?? '🎯',
      iconCategories: HourLogLabelConfig.iconCategories,
      initialTab: 1,
    );
    if (picked != null && mounted) {
      setState(() => _symbolValue = picked);
    }
  }

  Future<TimeOfDay?> _showThemedTimePicker(TimeOfDay initial) {
    return showTimePicker(
      context: context,
      initialTime: initial,
      builder: (context, child) {
        final currentTheme = Theme.of(context);
        final isDark = AppTheme.isDarkMode(context);
        final surface = AppTheme.surface(context);
        final onSurface = AppTheme.textPrimaryColor(context);
        final secondary = AppTheme.textSecondaryColor(context);
        final accent = AppTheme.primaryAccentColor(context);

        return Theme(
          data: currentTheme.copyWith(
            colorScheme: currentTheme.colorScheme.copyWith(
              primary: AppTheme.primaryColor,
              onPrimary: Colors.white,
              surface: surface,
              onSurface: onSurface,
            ),
            timePickerTheme: TimePickerThemeData(
              backgroundColor: surface,
              shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(24)),
              dialBackgroundColor: AppTheme.background(context),
              dialHandColor: AppTheme.primaryColor,
              dialTextColor: onSurface,
              entryModeIconColor: accent,
              hourMinuteColor: AppTheme.primaryColor.withValues(alpha: isDark ? 0.18 : 0.1),
              hourMinuteTextColor: accent,
              dayPeriodColor: WidgetStateColor.resolveWith(
                (states) => states.contains(WidgetState.selected)
                    ? AppTheme.primaryColor.withValues(alpha: 0.2)
                    : Colors.transparent,
              ),
              dayPeriodTextColor: WidgetStateColor.resolveWith(
                (states) => states.contains(WidgetState.selected) ? accent : secondary,
              ),
              helpTextStyle: TextStyle(
                color: secondary,
                fontSize: 12,
                fontWeight: FontWeight.w600,
                letterSpacing: 0.5,
              ),
            ),
          ),
          child: child!,
        );
      },
    );
  }

  Future<void> _pickTime() async {
    final picked = await _showThemedTimePicker(_scheduledTime ?? const TimeOfDay(hour: 8, minute: 0));
    if (picked != null) {
      setState(() => _scheduledTime = picked);
    }
  }

  Future<void> _pickDate({required bool isStart}) async {
    final now = DateTime.now();
    final picked = await showDatePicker(
      context: context,
      initialDate: (isStart ? _startDate : _endDate) ?? now,
      firstDate: now.subtract(const Duration(days: 365)),
      lastDate: now.add(const Duration(days: 365 * 3)),
      builder: (context, child) {
        final currentTheme = Theme.of(context);
        return Theme(
          data: currentTheme.copyWith(
            colorScheme: currentTheme.colorScheme.copyWith(
              primary: AppTheme.primaryColor,
              surface: AppTheme.surface(context),
            ),
          ),
          child: child!,
        );
      },
    );
    if (picked != null) {
      setState(() {
        if (isStart) {
          _startDate = picked;
        } else {
          _endDate = picked;
        }
      });
    }
  }

  Future<void> _showPauseActivitySheet() async {
    final result = await PauseActivitySheet.show(context);
    if (result != null && result.confirmed) {
      if (widget.onPause != null) {
        widget.onPause!(result.resumeAt);
      } else {
        widget.onToggleActive?.call();
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    Theme.of(context); // CRITICAL: Registers this component to rebuild on theme switch
    return GestureDetector(
      onTap: () => FocusScope.of(context).unfocus(),
      child: FullScreenPage(
        showScaffold: true,
        isScrollable: true,
        title: widget.initialActivity != null ? 'Edit Activity' : 'New Activity',
        showBackButton: true,
        padding: const EdgeInsets.symmetric(horizontal: 24, vertical: 16),
        actions: [
          if (widget.initialActivity == null || widget.initialActivity!.isActive)
            AppTextActionButton(
              label: 'Save',
              onPressed: _submit,
            ),
          if (widget.initialActivity != null) ...[
            AppPopupMenuButton(
              onSelected: (value) {
                if (value == 'delete') {
                  widget.onDelete?.call();
                } else if (value == 'toggle') {
                  if (widget.initialActivity!.isActive) {
                    _showPauseActivitySheet();
                  } else {
                    widget.onToggleActive?.call();
                  }
                }
              },
              itemBuilder: (context) {
                final isInactive = !(widget.initialActivity!.isActive);
                return [
                  PopupMenuItem<String>(
                    value: 'toggle',
                    child: Row(
                      children: [
                        Icon(
                          isInactive ? Icons.play_arrow_rounded : Icons.pause_rounded,
                          color: isInactive ? AppTheme.successColor : AppTheme.warningColor,
                          size: 20,
                        ),
                        const SizedBox(width: 12),
                        Text(
                          isInactive ? 'Activate Tracking' : 'Pause Activity',
                          style: TextStyle(
                            color: isInactive ? AppTheme.successColor : AppTheme.warningColor,
                            fontWeight: isInactive ? FontWeight.bold : FontWeight.normal,
                          ),
                        ),
                      ],
                    ),
                  ),
                  const PopupMenuItem<String>(
                    value: 'delete',
                    child: Row(
                      children: [
                        Icon(Icons.delete_outline_rounded, color: Colors.red, size: 20),
                        SizedBox(width: 12),
                        Text(
                          'Delete Activity',
                          style: TextStyle(color: Colors.red),
                        ),
                      ],
                    ),
                  ),
                ];
              },
            ),
          ],
        ],

        children: [
          // Text Field
          _buildInputField(),
          const VGapLg(),

          // Activity Type
          _buildSectionLabel('ACTIVITY TYPE', icon: Icons.category_rounded),
          const VGapSm(),
          _buildTypeChips(),
          const VGapMd(),
          _buildTypeDescription(),

          // Show recurring tasks input for Multiple
          if (_trackingType == 'multiple') ...[
            const VGapLg(),
            _buildSectionLabel('RECURRING TASKS (REQUIRED)', icon: Icons.checklist_rounded),
            const VGapSm(),
            _buildSubTaskTemplatesField(),
          ],
          const VGapLg(),

          // Repeat Days
          _buildSectionLabel('REPEAT DAYS', icon: Icons.repeat_rounded),
          const VGapSm(),
          _buildRepeatDaysRow(),
          const VGapLg(),

          // Remind Me At (Only for Single activities)
          if (_trackingType == 'single') ...[
            _buildTimePickerRow(),
            const VGapLg(),
          ],

          // Description (always visible)
          _buildSectionLabel('DESCRIPTION', icon: Icons.notes_rounded),
          const VGapSm(),
          _buildDescriptionInputField(),
          const VGapLg(),

          // Settings
          _buildSectionLabel('SETTINGS', icon: Icons.settings_rounded),
          const VGapXs(),

          // Start & End Date
          _CollapsibleSection(
            icon: Icons.date_range_rounded,
            label: 'Date Range',
            summary: (_startDate != null || _endDate != null)
                ? '${_startDate != null ? DateFormat('MMM d').format(_startDate!) : 'Now'} – ${_endDate != null ? DateFormat('MMM d').format(_endDate!) : 'Ongoing'}'
                : 'Optional',
            expanded: _dateRangeExpanded,
            onToggle: () =>
                setState(() => _dateRangeExpanded = !_dateRangeExpanded),
            child: _buildDateRangeRow(),
          ),
          Divider(
            color: AppTheme.borderColor(context).withValues(alpha: 0.45),
            height: 8,
          ),

          // Options
          _CollapsibleSection(
            icon: Icons.tune_rounded,
            label: 'Options',
            summary: _reminderEnabled ? 'Reminders' : 'Custom',
            expanded: _optionsExpanded,
            onToggle: () =>
                setState(() => _optionsExpanded = !_optionsExpanded),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                _MinimalToggleRow(
                  icon: Icons.notifications_active_rounded,
                  iconColor: _reminderEnabled
                      ? AppTheme.primaryAccentColor(context)
                      : AppTheme.textSecondaryColor(context),
                  title: 'Reminders Enabled',
                  subtitle: 'Receive alarm notifications for this activity',
                  value: _reminderEnabled,
                  onChanged: (val) => setState(() => _reminderEnabled = val),
                ),
              ],
            ),
          ),

          Divider(
            color: AppTheme.borderColor(context).withValues(alpha: 0.45),
            height: 8,
          ),

          // Weight / Priority
          _CollapsibleSection(
            icon: Icons.flag_rounded,
            label: 'Weight / Priority',
            summary: '${_weight.toStringAsFixed(1)}x',
            expanded: _weightExpanded,
            onToggle: () => setState(() => _weightExpanded = !_weightExpanded),
            child: _buildWeightSelector(),
          ),

          Divider(
            color: AppTheme.borderColor(context).withValues(alpha: 0.45),
            height: 8,
          ),

          // Base Points / XP
          _CollapsibleSection(
            icon: Icons.star_rounded,
            label: 'Base Reward',
            summary: '+$_points XP',
            expanded: _rewardExpanded,
            onToggle: () => setState(() => _rewardExpanded = !_rewardExpanded),
            child: _buildPointsSelector(),
          ),
          Divider(
            color: AppTheme.borderColor(context).withValues(alpha: 0.45),
            height: 8,
          ),
          _CollapsibleSection(
            icon: Icons.schedule_rounded,
            label: 'Default Log Duration',
            summary: _defaultDurationMinutes == null
                ? 'Off'
                : (_defaultDurationMinutes! < 60
                    ? '${_defaultDurationMinutes}m'
                    : '${_defaultDurationMinutes! ~/ 60}h'),
            expanded: _defaultDurationExpanded,
            onToggle: () => setState(
              () => _defaultDurationExpanded = !_defaultDurationExpanded,
            ),
            child: _buildDefaultDurationSelector(),
          ),
          const VGapLg(),
        ],
      ),
    );
  }

  Widget _buildDefaultDurationSelector() {
    return DurationPresetSelector(
      selectedMinutes: _defaultDurationMinutes,
      onClear: () => setState(() => _defaultDurationMinutes = null),
      onSelected: (minutes) => setState(
        () => _defaultDurationMinutes =
            _defaultDurationMinutes == minutes ? null : minutes,
      ),
    );
  }

  Widget _buildDescriptionInputField() {
    final borderColor = AppTheme.borderColor(context).withValues(alpha: 0.55);
    return TextField(
      controller: _descriptionController,
      maxLines: null,
      minLines: 3,
      keyboardType: TextInputType.multiline,
      textInputAction: TextInputAction.newline,
      textCapitalization: TextCapitalization.sentences,
      style: TextStyle(
        color: AppTheme.textPrimaryColor(context),
        fontSize: 14,
      ),
      decoration: InputDecoration(
        hintText: 'Enter activity description (optional)...',
        hintStyle: TextStyle(
          color: AppTheme.hintColor(context),
          fontSize: 14,
        ),
        filled: false,
        contentPadding: const EdgeInsets.symmetric(vertical: 8),
        border: UnderlineInputBorder(
          borderSide: BorderSide(color: borderColor, width: 1),
        ),
        enabledBorder: UnderlineInputBorder(
          borderSide: BorderSide(color: borderColor, width: 1),
        ),
        focusedBorder: UnderlineInputBorder(
          borderSide: BorderSide(
            color: AppTheme.primaryColor.withValues(alpha: 0.6),
            width: 1.2,
          ),
        ),
      ),
    );
  }

  Widget _buildSectionLabel(String label, {IconData? icon}) {
    return Align(
      alignment: Alignment.centerLeft,
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          if (icon != null) ...[
            Icon(
              icon,
              color: AppTheme.primaryAccentColor(context),
              size: 16,
            ),
            const HGapSm(),
          ],
          Text(
            label,
            style: AppTheme.bodySmall.copyWith(
              color: AppTheme.primaryAccentColor(context),
              fontWeight: FontWeight.bold,
              letterSpacing: 0.5,
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildInputField() {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        _buildSectionLabel('ACTIVITY NAME', icon: Icons.edit_rounded),
        const VGapSm(),
        Row(
          crossAxisAlignment: CrossAxisAlignment.center,
          children: [
            GestureDetector(
              onTap: _pickIcon,
              onLongPress: _symbolValue != null
                  ? () => setState(() => _symbolValue = null)
                  : null,
              child: Container(
                width: 46,
                height: 46,
                alignment: Alignment.center,
                decoration: BoxDecoration(
                  color: AppTheme.subtleFillColor(context),
                  shape: BoxShape.circle,
                  border: Border.all(
                    color: AppTheme.borderColor(context).withValues(alpha: 0.6),
                  ),
                ),
                child: _symbolValue != null && _symbolValue!.isNotEmpty
                    ? HourLogLabelConfig.buildSymbol(
                        _symbolValue!,
                        size: 22,
                        color: AppTheme.primaryAccentColor(context),
                      )
                    : Icon(
                        Icons.add_reaction_outlined,
                        color: AppTheme.primaryAccentColor(context),
                        size: 22,
                      ),
              ),
            ),
            const HGapMd(),
            Expanded(
              child: TextField(
                controller: _activityNameController,
                focusNode: _focusNode,
                autofocus: false,
                style: GoogleFonts.outfit(
                  color: AppTheme.textPrimaryColor(context),
                  fontSize: 20,
                  fontWeight: FontWeight.w600,
                ),
                keyboardType: TextInputType.text,
                maxLines: 1,
                textInputAction: TextInputAction.done,
                onSubmitted: (_) => _submit(),
                decoration: InputDecoration(
                  hintText: 'Enter activity name...',
                  hintStyle: GoogleFonts.outfit(
                    color: AppTheme.hintColor(context),
                    fontSize: 20,
                    fontWeight: FontWeight.w500,
                  ),
                  contentPadding: const EdgeInsets.symmetric(vertical: 12),
                  filled: false,
                  border: UnderlineInputBorder(
                    borderSide: BorderSide(
                      color: AppTheme.inputBorderColor(context),
                      width: 1.5,
                    ),
                  ),
                  enabledBorder: UnderlineInputBorder(
                    borderSide: BorderSide(
                      color: AppTheme.inputBorderColor(context),
                      width: 1.5,
                    ),
                  ),
                  focusedBorder: UnderlineInputBorder(
                    borderSide:
                        BorderSide(color: AppTheme.primaryColor, width: 2),
                  ),
                ),
              ),
            ),
          ],
        ),
      ],
    );
  }

  Widget _buildTypeChips() {
    return Container(
      padding: const EdgeInsets.all(4),
      decoration: BoxDecoration(
        color: AppTheme.subtleFillColor(context),
        borderRadius: BorderRadius.circular(14),
        border: Border.all(
          color: AppTheme.borderColor(context).withValues(alpha: 0.5),
        ),
      ),
      child: Row(
        children: [
          _buildTypeChip('Single', 'single', Icons.bolt_rounded),
          _buildTypeChip('Multiple', 'multiple', Icons.repeat_rounded),
        ],
      ),
    );
  }

  Widget _buildTypeChip(String label, String value, IconData icon) {
    final isSelected = _trackingType == value;
    return Expanded(
      child: GestureDetector(
        onTap: () => setState(() => _trackingType = value),
        child: AnimatedContainer(
          duration: const Duration(milliseconds: 180),
          padding: const EdgeInsets.symmetric(vertical: 10),
          decoration: BoxDecoration(
            color: isSelected ? AppTheme.primaryColor : Colors.transparent,
            borderRadius: BorderRadius.circular(10),
          ),
          child: Row(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              Icon(
                icon,
                size: 16,
                color: isSelected
                    ? Colors.white
                    : AppTheme.textSecondaryColor(context),
              ),
              const HGapXs(),
              Text(
                label,
                style: TextStyle(
                  color: isSelected
                      ? Colors.white
                      : AppTheme.textSecondaryColor(context),
                  fontWeight: isSelected ? FontWeight.w700 : FontWeight.w500,
                  fontSize: 13,
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  void _handleDragStart(Offset localPosition, double rowWidth) {
    final colWidth = rowWidth / 7;
    final index = (localPosition.dx / colWidth).floor().clamp(0, 6);
    final dayValue = _dayValues[index];
    final isSelected = _repeatDays.contains(dayValue);

    _draggedIndices.clear();
    _draggedIndices.add(index);
    _dragSelectMode = !isSelected;

    setState(() {
      if (_dragSelectMode) {
        if (!_repeatDays.contains(dayValue)) {
          _repeatDays.add(dayValue);
          _repeatDays.sort();
        }
      } else {
        if (_repeatDays.length > 1) {
          _repeatDays.remove(dayValue);
        }
      }
    });
  }

  void _handleDragUpdate(Offset localPosition, double rowWidth) {
    final colWidth = rowWidth / 7;
    final index = (localPosition.dx / colWidth).floor().clamp(0, 6);
    if (!_draggedIndices.contains(index)) {
      _draggedIndices.add(index);
      final dayValue = _dayValues[index];
      setState(() {
        if (_dragSelectMode) {
          if (!_repeatDays.contains(dayValue)) {
            _repeatDays.add(dayValue);
            _repeatDays.sort();
          }
        } else {
          if (_repeatDays.length > 1) {
            _repeatDays.remove(dayValue);
          }
        }
      });
    }
  }

  Widget _buildRepeatDaysRow() {
    return LayoutBuilder(
      builder: (context, constraints) {
        final rowWidth = constraints.maxWidth;
        return Listener(
          onPointerDown: (event) => _handleDragStart(event.localPosition, rowWidth),
          onPointerMove: (event) => _handleDragUpdate(event.localPosition, rowWidth),
          child: Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: List.generate(7, (index) {
              final dayValue = _dayValues[index];
              final isSelected = _repeatDays.contains(dayValue);
              return AnimatedContainer(
                duration: const Duration(milliseconds: 200),
                width: 40,
                height: 40,
                decoration: BoxDecoration(
                  shape: BoxShape.circle,
                  color: isSelected
                      ? AppTheme.primaryColor.withValues(alpha: 0.2)
                      : AppTheme.surface(context).withValues(alpha: 0.3),
                  border: Border.all(
                    color: isSelected
                        ? AppTheme.primaryColor.withValues(alpha: 0.7)
                        : AppTheme.borderColor(context),
                    width: 1.5,
                  ),
                ),
                child: Center(
                  child: Text(
                    _dayLabels[index],
                    style: TextStyle(
                      color: isSelected ? AppTheme.textPrimaryColor(context) : AppTheme.textSecondaryColor(context),
                      fontWeight: isSelected ? FontWeight.bold : FontWeight.normal,
                      fontSize: 13,
                    ),
                  ),
                ),
              );
            }),
          ),
        );
      },
    );
  }

  Widget _buildTimePickerRow() {
    return GestureDetector(
      behavior: HitTestBehavior.opaque,
      onTap: _pickTime,
      child: Padding(
        padding: const EdgeInsets.symmetric(vertical: 8),
        child: Row(
          children: [
            Icon(
              Icons.access_time_rounded,
              color: _scheduledTime != null
                  ? AppTheme.primaryAccentColor(context)
                  : AppTheme.textSecondaryColor(context),
              size: 16,
            ),
            const HGapMd(),
            Text(
              'REMIND ME AT',
              style: TextStyle(
                color: AppTheme.textPrimaryColor(context),
                fontSize: 13.5,
                fontWeight: FontWeight.w500,
              ),
            ),
            const Spacer(),
            Text(
              _scheduledTime != null
                  ? _formatTimeForDisplay(_scheduledTime!)
                  : 'Select time',
              style: TextStyle(
                color: AppTheme.primaryAccentColor(context),
                fontSize: 13,
                fontWeight: _scheduledTime != null ? FontWeight.w600 : FontWeight.normal,
              ),
            ),
            if (_scheduledTime != null) ...[
              const HGapXs(),
              GestureDetector(
                onTap: () => setState(() => _scheduledTime = null),
                child: Icon(
                  Icons.close_rounded,
                  color: AppTheme.textSecondaryColor(context).withValues(alpha: 0.6),
                  size: 16,
                ),
              ),
            ],
          ],
        ),
      ),
    );
  }

  Widget _buildDateRangeRow() {
    return Column(
      children: [
        _buildDateField('Start Date', _startDate, isStart: true),
        Divider(
          color: AppTheme.borderColor(context).withValues(alpha: 0.45),
          height: 8,
        ),
        _buildDateField('End Date', _endDate, isStart: false),
      ],
    );
  }

  Widget _buildDateField(String label, DateTime? date, {required bool isStart}) {
    return GestureDetector(
      behavior: HitTestBehavior.opaque,
      onTap: () => _pickDate(isStart: isStart),
      child: Padding(
        padding: const EdgeInsets.symmetric(vertical: 8),
        child: Row(
          children: [
            Icon(
              Icons.calendar_today_rounded,
              color: date != null
                  ? AppTheme.primaryAccentColor(context)
                  : AppTheme.textSecondaryColor(context),
              size: 16,
            ),
            const HGapMd(),
            Text(
              label,
              style: TextStyle(
                color: AppTheme.textPrimaryColor(context),
                fontSize: 13.5,
                fontWeight: FontWeight.w500,
              ),
            ),
            const Spacer(),
            Text(
              date != null ? DateFormat('MMM d, yyyy').format(date) : 'Select date',
              style: TextStyle(
                color: AppTheme.primaryAccentColor(context),
                fontSize: 13,
                fontWeight: date != null ? FontWeight.w600 : FontWeight.w500,
              ),
            ),
            if (date != null) ...[
              const HGapXs(),
              GestureDetector(
                onTap: () {
                  setState(() {
                    if (isStart) {
                      _startDate = null;
                    } else {
                      _endDate = null;
                    }
                  });
                },
                child: Icon(
                  Icons.close_rounded,
                  color: AppTheme.textSecondaryColor(context).withValues(alpha: 0.6),
                  size: 16,
                ),
              ),
            ],
          ],
        ),
      ),
    );
  }





  void _addSubTask() {
    final text = _subTaskInputController.text.trim();
    if (text.isNotEmpty) {
      final taskWithSchedule = _subTaskTime != null
          ? '$text|${_formatTimeOfDay(_subTaskTime)}'
          : text;
      final nameExists = _subTasks.any((t) => t.split('|').first.toLowerCase() == text.toLowerCase());
      if (!nameExists) {
        setState(() {
          _subTasks.add(taskWithSchedule);
          _subTaskTime = null;
        });
      }
      _subTaskInputController.clear();
    }
  }

  Future<void> _pickSubTaskTime() async {
    final picked = await _showThemedTimePicker(_subTaskTime ?? const TimeOfDay(hour: 8, minute: 0));
    if (picked != null) {
      setState(() => _subTaskTime = picked);
    }
  }

  String _formatTimeString(String time24h) {
    try {
      final parts = time24h.split(':');
      if (parts.length != 2) return time24h;
      final hour = int.parse(parts[0]);
      final minute = int.parse(parts[1]);
      final time = TimeOfDay(hour: hour, minute: minute);
      return _formatTimeForDisplay(time);
    } catch (_) {
      return time24h;
    }
  }

  Widget _buildTypeDescription() {
    String description;
    IconData icon;
    switch (_trackingType) {
      case 'multiple':
        description = 'Multiple tracking is for activities that consist of a checklist of recurring sub-tasks that you complete individually throughout the day.';
        icon = Icons.repeat_rounded;
        break;
      case 'single':
      default:
        description = 'Single tracking is for simple habits or daily tasks that you check off once a day (e.g., gym, reading).';
        icon = Icons.bolt_rounded;
        break;
    }

    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 4),
      child: Text(
        description,
        style: TextStyle(
          color: AppTheme.textSecondaryColor(context),
          fontSize: 12,
          height: 1.35,
        ),
      ),
    );
  }

  Widget _buildSubTaskTemplatesField() {
    final borderColor = AppTheme.borderColor(context).withValues(alpha: 0.5);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Row(
          children: [
            Expanded(
              child: TextField(
                controller: _subTaskInputController,
                style: TextStyle(
                  color: AppTheme.textPrimaryColor(context),
                  fontSize: 14,
                ),
                onSubmitted: (_) => _addSubTask(),
                decoration: InputDecoration(
                  hintText: 'Add task...',
                  hintStyle: TextStyle(
                    color: AppTheme.hintColor(context),
                    fontSize: 13.5,
                  ),
                  filled: true,
                  fillColor: AppTheme.subtleFillColor(context),
                  isDense: true,
                  contentPadding: const EdgeInsets.symmetric(
                    horizontal: 14,
                    vertical: 11,
                  ),
                  border: OutlineInputBorder(
                    borderRadius: BorderRadius.circular(12),
                    borderSide: BorderSide(color: borderColor),
                  ),
                  enabledBorder: OutlineInputBorder(
                    borderRadius: BorderRadius.circular(12),
                    borderSide: BorderSide(color: borderColor),
                  ),
                  focusedBorder: OutlineInputBorder(
                    borderRadius: BorderRadius.circular(12),
                    borderSide: BorderSide(color: AppTheme.primaryColor),
                  ),
                ),
              ),
            ),
            const HGapSm(),
            GestureDetector(
              onTap: _pickSubTaskTime,
              child: Container(
                width: 40,
                height: 40,
                alignment: Alignment.center,
                decoration: BoxDecoration(
                  color: _subTaskTime != null
                      ? AppTheme.primaryColor.withValues(alpha: 0.14)
                      : AppTheme.subtleFillColor(context),
                  borderRadius: BorderRadius.circular(12),
                  border: Border.all(
                    color: _subTaskTime != null
                        ? AppTheme.primaryColor.withValues(alpha: 0.4)
                        : borderColor,
                  ),
                ),
                child: Icon(
                  Icons.access_time_rounded,
                  color: _subTaskTime != null
                      ? AppTheme.primaryAccentColor(context)
                      : AppTheme.textSecondaryColor(context),
                  size: 18,
                ),
              ),
            ),
            const HGapXs(),
            GestureDetector(
              onTap: _addSubTask,
              child: Container(
                width: 40,
                height: 40,
                alignment: Alignment.center,
                decoration: BoxDecoration(
                  color: AppTheme.primaryColor,
                  borderRadius: BorderRadius.circular(12),
                ),
                child: const Icon(
                  Icons.add_rounded,
                  color: Colors.white,
                  size: 20,
                ),
              ),
            ),
          ],
        ),
        if (_subTaskTime != null) ...[
          const VGapSm(),
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
            decoration: BoxDecoration(
              color: AppTheme.primaryColor.withValues(alpha: 0.12),
              borderRadius: BorderRadius.circular(8),
            ),
            child: Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                Icon(
                  Icons.access_time_rounded,
                  size: 12,
                  color: AppTheme.primaryAccentColor(context),
                ),
                const HGapXs(),
                Text(
                  _formatTimeForDisplay(_subTaskTime!),
                  style: TextStyle(
                    color: AppTheme.textPrimaryColor(context),
                    fontSize: 11.5,
                    fontWeight: FontWeight.w600,
                  ),
                ),
                const HGapXs(),
                GestureDetector(
                  onTap: () => setState(() => _subTaskTime = null),
                  child: Icon(
                    Icons.close_rounded,
                    size: 13,
                    color: AppTheme.textSecondaryColor(context),
                  ),
                ),
              ],
            ),
          ),
        ],
        if (_subTasks.isNotEmpty) ...[
          const VGapSm(),
          for (int index = 0; index < _subTasks.length; index++) ...[
            Builder(
              builder: (context) {
                final parts = _subTasks[index].split('|');
                final subTaskName = parts.first;
                final subTaskTimeStr = parts.length > 1 ? parts[1] : null;
                final isLast = index == _subTasks.length - 1;
                return Column(
                  children: [
                    Padding(
                      padding: const EdgeInsets.symmetric(vertical: 8),
                      child: Row(
                        children: [
                          Container(
                            width: 16,
                            height: 16,
                            decoration: BoxDecoration(
                              shape: BoxShape.circle,
                              border: Border.all(
                                color: AppTheme.primaryAccentColor(context)
                                    .withValues(alpha: 0.6),
                                width: 1.5,
                              ),
                            ),
                          ),
                          const HGapSm(),
                          Expanded(
                            child: Text(
                              subTaskName,
                              style: TextStyle(
                                color: AppTheme.textPrimaryColor(context),
                                fontSize: 14,
                                fontWeight: FontWeight.w500,
                              ),
                              overflow: TextOverflow.ellipsis,
                            ),
                          ),
                          if (subTaskTimeStr != null) ...[
                            const HGapSm(),
                            Container(
                              padding: const EdgeInsets.symmetric(
                                horizontal: 8,
                                vertical: 3,
                              ),
                              decoration: BoxDecoration(
                                color: AppTheme.primaryColor
                                    .withValues(alpha: 0.08),
                                borderRadius: BorderRadius.circular(6),
                              ),
                              child: Row(
                                mainAxisSize: MainAxisSize.min,
                                children: [
                                  Icon(
                                    Icons.access_time_rounded,
                                    size: 10,
                                    color: AppTheme.primaryAccentColor(context),
                                  ),
                                  const HGapXs(),
                                  Text(
                                    _formatTimeString(subTaskTimeStr),
                                    style: TextStyle(
                                      color:
                                          AppTheme.primaryAccentColor(context),
                                      fontSize: 10.5,
                                      fontWeight: FontWeight.bold,
                                    ),
                                  ),
                                ],
                              ),
                            ),
                          ],
                          const HGapSm(),
                          GestureDetector(
                            onTap: () =>
                                setState(() => _subTasks.removeAt(index)),
                            child: Padding(
                              padding: const EdgeInsets.all(4),
                              child: Icon(
                                Icons.close_rounded,
                                size: 16,
                                color: AppTheme.textSecondaryColor(context),
                              ),
                            ),
                          ),
                        ],
                      ),
                    ),
                    if (!isLast)
                      Divider(
                        color: borderColor,
                        height: 1,
                      ),
                  ],
                );
              },
            ),
          ],
        ],
      ],
    );
  }

  Widget _buildWeightSelector() {
    return Row(
      children: [
        _buildWeightChip('Low (1.0)', 1.0, AppTheme.successColor),
        const HGapSm(),
        _buildWeightChip('Medium (2.0)', 2.0, Colors.amber),
        const HGapSm(),
        _buildWeightChip('High (3.0)', 3.0, AppTheme.errorColor),
      ],
    );
  }

  Widget _buildWeightChip(String label, double value, Color activeColor) {
    final isSelected = _weight == value;
    return Expanded(
      child: GestureDetector(
        onTap: () => setState(() => _weight = value),
        child: AnimatedContainer(
          duration: const Duration(milliseconds: 200),
          padding: const EdgeInsets.symmetric(vertical: 8, horizontal: 2),
          decoration: BoxDecoration(
            color: isSelected
                ? activeColor.withValues(alpha: 0.12)
                : AppTheme.surface(context).withValues(alpha: 0.2),
            borderRadius: BorderRadius.circular(10),
            border: Border.all(
              color: isSelected
                  ? activeColor.withValues(alpha: 0.6)
                  : AppTheme.borderColor(context),
              width: 1.2,
            ),
          ),
          child: Center(
            child: Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                Container(
                  width: 7,
                  height: 7,
                  decoration: BoxDecoration(
                    color: activeColor,
                    shape: BoxShape.circle,
                  ),
                ),
                const SizedBox(width: 4),
                Flexible(
                  child: Text(
                    label,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(
                      color: isSelected ? AppTheme.textPrimaryColor(context) : AppTheme.textSecondaryColor(context),
                      fontWeight: isSelected ? FontWeight.bold : FontWeight.normal,
                      fontSize: 12,
                    ),
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }

  Widget _buildPointsSelector() {
    final pointOptions = [5, 10, 20, 50];
    return Row(
      children: pointOptions.map((pts) {
        final isSelected = _points == pts;
        return Expanded(
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: 2.0),
            child: GestureDetector(
              onTap: () => setState(() => _points = pts),
              child: AnimatedContainer(
                duration: const Duration(milliseconds: 200),
                padding: const EdgeInsets.symmetric(vertical: 8),
                decoration: BoxDecoration(
                  color: isSelected
                      ? AppTheme.primaryColor.withValues(alpha: 0.12)
                      : AppTheme.surface(context).withValues(alpha: 0.2),
                  borderRadius: BorderRadius.circular(10),
                  border: Border.all(
                    color: isSelected
                        ? AppTheme.primaryColor.withValues(alpha: 0.6)
                        : AppTheme.borderColor(context),
                    width: 1.2,
                  ),
                ),
                child: Center(
                  child: Text(
                    '+$pts XP',
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(
                      color: isSelected ? AppTheme.textPrimaryColor(context) : AppTheme.textSecondaryColor(context),
                      fontWeight: isSelected ? FontWeight.bold : FontWeight.normal,
                      fontSize: 12,
                    ),
                  ),
                ),
              ),
            ),
          ),
        );
      }).toList(),
    );
  }
}

class _CollapsibleSection extends StatelessWidget {
  final IconData icon;
  final String label;
  final String summary;
  final bool expanded;
  final VoidCallback onToggle;
  final Widget child;

  const _CollapsibleSection({
    required this.icon,
    required this.label,
    required this.summary,
    required this.expanded,
    required this.onToggle,
    required this.child,
  });

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        GestureDetector(
          behavior: HitTestBehavior.opaque,
          onTap: onToggle,
          child: Padding(
            padding: const EdgeInsets.symmetric(vertical: 10),
            child: Row(
              children: [
                Container(
                  width: 30,
                  height: 30,
                  alignment: Alignment.center,
                  decoration: BoxDecoration(
                    color: AppTheme.primaryColor.withValues(alpha: 0.1),
                    borderRadius: BorderRadius.circular(9),
                  ),
                  child: Icon(
                    icon,
                    size: 16,
                    color: AppTheme.primaryAccentColor(context),
                  ),
                ),
                const HGapMd(),
                Expanded(
                  child: Text(
                    label,
                    style: AppTheme.bodyMedium.copyWith(
                      color: AppTheme.textPrimaryColor(context),
                      fontWeight: FontWeight.w700,
                      fontSize: 14,
                    ),
                  ),
                ),
                if (!expanded) ...[
                  Container(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 8,
                      vertical: 3,
                    ),
                    decoration: BoxDecoration(
                      color: AppTheme.subtleFillColor(context),
                      borderRadius: BorderRadius.circular(8),
                    ),
                    child: Text(
                      summary,
                      style: AppTheme.bodySmall.copyWith(
                        color: AppTheme.textSecondaryColor(context),
                        fontSize: 11,
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                  ),
                  const HGapXs(),
                ],
                AnimatedRotation(
                  turns: expanded ? 0.5 : 0.0,
                  duration: const Duration(milliseconds: 180),
                  child: Icon(
                    Icons.keyboard_arrow_down_rounded,
                    size: 20,
                    color: AppTheme.textSecondaryColor(context),
                  ),
                ),
              ],
            ),
          ),
        ),
        if (expanded) ...[
          const VGapXs(),
          child,
          const VGapSm(),
        ],
      ],
    );
  }
}

class _MinimalToggleRow extends StatelessWidget {
  final IconData icon;
  final Color iconColor;
  final String title;
  final String subtitle;
  final bool value;
  final ValueChanged<bool> onChanged;

  const _MinimalToggleRow({
    required this.icon,
    required this.iconColor,
    required this.title,
    required this.subtitle,
    required this.value,
    required this.onChanged,
  });

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 2),
      child: Row(
        children: [
          Icon(icon, color: iconColor, size: 17),
          const HGapMd(),
          Expanded(
            child: Text(
              title,
              style: AppTheme.bodyMedium.copyWith(
                color: AppTheme.textPrimaryColor(context),
                fontWeight: FontWeight.w500,
                fontSize: 13.5,
              ),
            ),
          ),
          Transform.scale(
            scale: 0.78,
            alignment: Alignment.centerRight,
            child: Switch(
              value: value,
              onChanged: onChanged,
              materialTapTargetSize: MaterialTapTargetSize.shrinkWrap,
              activeTrackColor: AppTheme.primaryColor.withValues(alpha: 0.5),
              activeThumbColor: AppTheme.primaryColor,
              inactiveThumbColor: AppTheme.switchInactiveThumbColor(context),
              inactiveTrackColor: AppTheme.switchInactiveTrackColor(context),
            ),
          ),
        ],
      ),
    );
  }
}
