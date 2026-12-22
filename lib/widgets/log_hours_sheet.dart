import 'package:flutter/material.dart';
import 'package:intl/intl.dart' hide TextDirection;
import '../models/hour_log_entry.dart';
import '../screens/manage_labels_screen.dart';
import '../services/cache_service.dart';
import '../services/hour_log_service.dart';
import '../services/service_locator.dart';
import '../theme/app_theme.dart';
import 'app_action_buttons.dart';
import 'app_spacers.dart';
import 'app_title_input.dart';
import 'app_toast.dart';
import 'duration_preset_selector.dart';
import 'wheel_time_picker_sheet.dart';

/// Modal sheet used to create or edit a manual / app usage [HourLogEntry].
///
/// Styled after [AddTransactionSheet]: a draggable sheet with a close header,
/// title inputs, choice chips and shared action buttons.
class LogHoursSheet extends StatefulWidget {
  final HourLogEntry? entry;
  final DateTime? initialStartTime;
  final DateTime? initialEndTime;
  final String? initialLabel;
  final String? initialSource;
  final String? initialActivityId;
  final bool defaultCustom;

  const LogHoursSheet({
    super.key,
    this.entry,
    this.initialStartTime,
    this.initialEndTime,
    this.initialLabel,
    this.initialSource,
    this.initialActivityId,
    this.defaultCustom = false,
  });

  @override
  State<LogHoursSheet> createState() => _LogHoursSheetState();
}

class _LogHoursSheetState extends State<LogHoursSheet> {
  static final DateFormat _dayFormat = DateFormat('MMM d');
  static final DateFormat _timeFormat = DateFormat('h:mm a');

  static const List<int> _presetMinutes =
      DurationPresetSelector.defaultPresetMinutes;

  final DraggableScrollableController _sheetController =
      DraggableScrollableController();

  late String _source;
  late DateTime _startTime;
  late DateTime _endTime;
  late final TextEditingController _labelController;
  Map<String, int> _labelCounts = const {};
  List<HourLogLabelConfig> _managedLabels = const [];
  bool _showCustomInput = false;
  bool _showCustomTimeRange = false;
  bool _saving = false;
  bool _deleting = false;

  bool get _isEditing => widget.entry != null;

  Duration get _duration => _endTime.difference(_startTime);

  bool get _isAppUsage => _source == HourLogSource.appUsage;

  static const List<({String label, IconData icon, Color color})> _appUsagePresets = [
    (label: 'Scroll', icon: Icons.swipe_rounded, color: Color(0xFFF59E0B)),
    (label: 'YouTube', icon: Icons.play_circle_outline_rounded, color: Color(0xFFEF4444)),
    (label: 'Instagram', icon: Icons.photo_camera_outlined, color: Color(0xFFEC4899)),
    (label: 'Work', icon: Icons.work_outline_rounded, color: Color(0xFF14B8A6)),
    (label: 'Reading', icon: Icons.auto_stories_rounded, color: Color(0xFFA855F7)),
  ];

  List<({String label, IconData icon, String? iconName, Color color})> get _labelPresets {
    final List<({String label, IconData icon, String? iconName, Color color})> base;
    if (_isAppUsage) {
      base = _appUsagePresets
          .map((e) => (label: e.label, icon: e.icon, iconName: null, color: e.color))
          .toList();
    } else if (_managedLabels.isNotEmpty) {
      base = _managedLabels
          .map(
            (e) => (
              label: e.label,
              icon: HourLogLabelConfig.iconForName(e.iconName),
              iconName: e.iconName,
              color: Color(e.colorValue),
            ),
          )
          .toList();
    } else {
      base = HourLogLabelConfig.defaults
          .map(
            (e) => (
              label: e.label,
              icon: HourLogLabelConfig.iconForName(e.iconName),
              iconName: e.iconName,
              color: Color(e.colorValue),
            ),
          )
          .toList();
    }
    final items = List<({String label, IconData icon, String? iconName, Color color})>.from(base);
    if (_isAppUsage) {
      final knownLower = {for (final item in items) item.label.toLowerCase()};
      for (final entry in _labelCounts.entries) {
        if (entry.value > 0 && !knownLower.contains(entry.key.toLowerCase())) {
          items.add((
            label: entry.key,
            icon: Icons.smartphone_rounded,
            iconName: null,
            color: AppTheme.primaryColor,
          ));
          knownLower.add(entry.key.toLowerCase());
        }
      }
    }

    int countFor(String label) {
      final lower = label.toLowerCase();
      for (final entry in _labelCounts.entries) {
        if (entry.key.toLowerCase() == lower) return entry.value;
      }
      return 0;
    }

    items.sort((a, b) => countFor(b.label).compareTo(countFor(a.label)));
    return items;
  }

  @override
  void initState() {
    super.initState();
    _loadLabelCounts();
    final entry = widget.entry;
    final now = DateTime.now();
    _endTime = entry?.endTime ?? widget.initialEndTime ?? now;
    _startTime = entry?.startTime ??
        widget.initialStartTime ??
        _endTime.subtract(const Duration(minutes: 15));
    if (!_endTime.isAfter(_startTime)) {
      _startTime = _endTime.subtract(const Duration(minutes: 15));
    }
    final effectiveSource = entry?.source ?? widget.initialSource;
    _source = effectiveSource == HourLogSource.appUsage
        ? HourLogSource.appUsage
        : HourLogSource.manual;
    final initialText = entry == null
        ? (widget.initialLabel ??
            (widget.defaultCustom ? '' : _labelPresets.first.label))
        : (entry.appName ?? entry.label);
    _labelController = TextEditingController(text: initialText);
    if (widget.defaultCustom && entry == null && widget.initialLabel == null) {
      _showCustomInput = true;
    } else if (initialText.trim().isNotEmpty) {
      final matchesPreset = _labelPresets.any(
        (p) => p.label.toLowerCase() == initialText.trim().toLowerCase(),
      );
      _showCustomInput = !matchesPreset;
    }
    if (entry != null) {
      final mins = _endTime.difference(_startTime).inMinutes;
      _showCustomTimeRange = !_presetMinutes.contains(mins);
    }
  }

  Future<void> _loadLabelCounts() async {
    final counts = await CacheService().getHourLabelCounts();
    final rawLabels = await CacheService().getHourLogLabels();
    final managed = rawLabels
        .map(HourLogLabelConfig.fromMap)
        .where((l) => l.label.isNotEmpty)
        .toList();
    if (!mounted) return;
    setState(() {
      _labelCounts = counts;
      _managedLabels = managed;
    });
  }

  @override
  void dispose() {
    _labelController.dispose();
    _sheetController.dispose();
    super.dispose();
  }

  void _applyPreset(int minutes) {
    setState(() {
      _startTime = _endTime.subtract(Duration(minutes: minutes));
    });
  }

  Future<void> _pickStart() async {
    final pickedTime = await WheelTimePickerSheet.show(
      context,
      initialTime: TimeOfDay.fromDateTime(_startTime),
      title: 'Start Time',
    );
    if (pickedTime == null || !mounted) return;
    final updated = DateTime(
      _startTime.year,
      _startTime.month,
      _startTime.day,
      pickedTime.hour,
      pickedTime.minute,
    );
    if (!updated.isBefore(_endTime)) {
      _showWarning('Start time must be before end time');
      return;
    }
    setState(() => _startTime = updated);
  }

  Future<void> _pickEnd() async {
    final pickedTime = await WheelTimePickerSheet.show(
      context,
      initialTime: TimeOfDay.fromDateTime(_endTime),
      title: 'End Time',
    );
    if (pickedTime == null || !mounted) return;
    final updated = DateTime(
      _endTime.year,
      _endTime.month,
      _endTime.day,
      pickedTime.hour,
      pickedTime.minute,
    );
    if (!updated.isAfter(_startTime)) {
      _showWarning('End time must be after start time');
      return;
    }
    setState(() => _endTime = updated);
  }

  Future<void> _save() async {
    final entry = widget.entry;
    if (entry != null && entry.isReadOnly) {
      _showWarning('Focus sessions are managed by the focus timer');
      return;
    }
    final label = _labelController.text.trim();
    if (label.isEmpty) {
      _showWarning('Add a label or app name');
      return;
    }
    if (!_endTime.isAfter(_startTime)) {
      _showWarning('End time must be after start time');
      return;
    }

    setState(() => _saving = true);
    final service = getIt<HourLogService>();
    final updated = HourLogEntry(
      id: entry?.id ?? '',
      label: label,
      source: _source,
      appName: _isAppUsage ? label : null,
      activityId: entry?.activityId ?? widget.initialActivityId,
      startTime: _startTime,
      endTime: _endTime,
    );

    try {
      if (entry == null) {
        await service.addHourLog(updated);
      } else {
        await service.updateHourLog(updated);
      }
      await CacheService().incrementHourLabelCount(label);
      if (!mounted) return;
      AppToast.show(
        context: context,
        message: _isEditing ? 'Hours updated' : 'Hours logged',
        backgroundColor: AppTheme.successColor,
      );
      Navigator.pop(context);
    } catch (e) {
      if (!mounted) return;
      setState(() => _saving = false);
      AppToast.show(
        context: context,
        message: 'Failed to save hours: $e',
        backgroundColor: AppTheme.errorColor,
      );
    }
  }

  Future<void> _confirmDelete() async {
    final entry = widget.entry;
    if (entry == null || entry.id.isEmpty) return;
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        backgroundColor: AppTheme.surface(dialogContext),
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
        title: Text(
          'Delete Entry',
          style: AppTheme.headingSmall.copyWith(fontWeight: FontWeight.bold),
        ),
        content: Text(
          'Remove this hour log permanently?',
          style: AppTheme.bodyMedium,
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(dialogContext, false),
            child: Text(
              'Cancel',
              style: TextStyle(color: AppTheme.textSecondaryColor(dialogContext)),
            ),
          ),
          TextButton(
            onPressed: () => Navigator.pop(dialogContext, true),
            child: const Text(
              'Delete',
              style: TextStyle(color: AppTheme.errorColor),
            ),
          ),
        ],
      ),
    );
    if (confirmed != true || !mounted) return;

    setState(() => _deleting = true);
    try {
      await getIt<HourLogService>().deleteHourLog(entry.id);
      if (!mounted) return;
      AppToast.show(
        context: context,
        message: 'Hour log deleted',
        backgroundColor: AppTheme.successColor,
      );
      Navigator.pop(context);
    } catch (e) {
      if (!mounted) return;
      setState(() => _deleting = false);
      AppToast.show(
        context: context,
        message: 'Failed to delete: $e',
        backgroundColor: AppTheme.errorColor,
      );
    }
  }

  void _showWarning(String message) {
    AppToast.show(
      context: context,
      message: message,
      backgroundColor: AppTheme.warningColor,
    );
  }

  String _formatDuration(Duration d) {
    final minutes = d.inMinutes < 0 ? 0 : d.inMinutes;
    final hours = minutes ~/ 60;
    final rem = minutes % 60;
    if (hours == 0) return '${rem}m';
    return '${hours}h ${rem.toString().padLeft(2, '0')}m';
  }

  Widget _buildHeader() {
    return Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                _isEditing ? 'Edit Hours' : 'Log Hours',
                style: AppTheme.headingMedium.copyWith(fontSize: 20),
              ),
              const VGapXs(),
              Text(
                'Track time across activities, apps or focus',
                style: AppTheme.bodyMedium.copyWith(
                  color: AppTheme.textSecondaryColor(context),
                  fontSize: 12.5,
                ),
              ),
            ],
          ),
        ),
        Container(
          decoration: BoxDecoration(
            color: AppTheme.subtleFillColor(context),
            shape: BoxShape.circle,
            border: Border.all(color: AppTheme.borderColor(context)),
          ),
          child: IconButton(
            onPressed: () => Navigator.pop(context),
            icon: Icon(
              Icons.close_rounded,
              color: AppTheme.textSecondaryColor(context),
              size: 20,
            ),
          ),
        ),
      ],
    );
  }

  Widget _buildSectionTitle(String text) {
    return Text(
      text,
      style: AppTheme.headingSmall.copyWith(
        color: AppTheme.textSecondaryColor(context),
        fontSize: 15,
      ),
    );
  }

  Widget _buildSourceSelector() {
    return Row(
      children: [
        Expanded(
          child: _HourChoiceChip(
            label: 'Manual',
            icon: Icons.edit_note_rounded,
            selected: !_isAppUsage,
            onTap: () => setState(() => _source = HourLogSource.manual),
          ),
        ),
        const HGapSm(),
        Expanded(
          child: _HourChoiceChip(
            label: 'App Usage',
            icon: Icons.smartphone_rounded,
            selected: _isAppUsage,
            onTap: () => setState(() => _source = HourLogSource.appUsage),
          ),
        ),
      ],
    );
  }

  Widget _buildLabelInput() {
    return AppTitleInput(
      controller: _labelController,
      label: _isAppUsage ? 'App Name' : 'Activity',
      hintText: _isAppUsage ? 'e.g. YouTube' : 'e.g. Study',
      icon: _isAppUsage ? Icons.smartphone_rounded : Icons.edit_note_rounded,
    );
  }

  double _measureBeveledChipWidth(String label, TextDirection textDirection) {
    final painter = TextPainter(
      text: TextSpan(
        text: label,
        style: AppTheme.bodyMedium.copyWith(
          fontSize: 13,
          fontWeight: FontWeight.w600,
        ),
      ),
      maxLines: 1,
      textDirection: textDirection,
    )..layout();
    return 46 + painter.width;
  }

  List<int> _computeTwoRowLabelIndices(
    double maxWidth,
    TextDirection textDirection,
    List<({String label, IconData icon, String? iconName, Color color})> presets,
    String currentLower,
  ) {
    const spacing = 8.0;
    final customWidth = _measureBeveledChipWidth('Custom', textDirection);
    final moreWidth = _measureBeveledChipWidth('more', textDirection);
    final manageWidth = _measureBeveledChipWidth('Manage', textDirection);

    // Check if Custom + all presets + Manage fit within 2 rows.
    int row = 1;
    double used = customWidth;
    bool allFit = true;
    for (int i = 0; i < presets.length; i++) {
      final w = _measureBeveledChipWidth(presets[i].label, textDirection);
      final needed = spacing + w;
      if (used + needed <= maxWidth) {
        used += needed;
      } else if (row == 1) {
        row = 2;
        used = w;
      } else {
        allFit = false;
        break;
      }
    }
    if (allFit) {
      if (row == 1) {
        if (used + spacing + manageWidth <= maxWidth ||
            manageWidth <= maxWidth) {
          return List<int>.generate(presets.length, (i) => i);
        }
      } else if (used + spacing + manageWidth <= maxWidth) {
        return List<int>.generate(presets.length, (i) => i);
      }
    }

    // Reserve space for 'more' at the end of row 2.
    row = 1;
    used = customWidth;
    final visible = <int>[];
    for (int i = 0; i < presets.length; i++) {
      final w = _measureBeveledChipWidth(presets[i].label, textDirection);
      final needed = spacing + w;
      if (row == 1) {
        if (used + needed <= maxWidth) {
          used += needed;
          visible.add(i);
        } else {
          row = 2;
          if (w + spacing + moreWidth <= maxWidth) {
            used = w;
            visible.add(i);
          } else {
            break;
          }
        }
      } else {
        if (used + needed + spacing + moreWidth <= maxWidth) {
          used += needed;
          visible.add(i);
        } else {
          break;
        }
      }
    }

    final selIndex =
        presets.indexWhere((p) => p.label.toLowerCase() == currentLower);
    if (selIndex >= 0 && !visible.contains(selIndex) && visible.isNotEmpty) {
      visible[visible.length - 1] = selIndex;
    }
    return visible;
  }

  Widget _buildBeveledLabelChip(
    BuildContext context, {
    required String label,
    required Widget leading,
    required Color color,
    required bool isSelected,
    required VoidCallback onTap,
  }) {
    return GestureDetector(
      onTap: onTap,
      child: AnimatedContainer(
        duration: const Duration(milliseconds: 160),
        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
        decoration: ShapeDecoration(
          color: isSelected
              ? color.withValues(alpha: 0.16)
              : AppTheme.subtleFillColor(context),
          shape: BeveledRectangleBorder(
            borderRadius: BorderRadius.circular(7),
            side: isSelected
                ? BorderSide(
                    color: color.withValues(alpha: 0.35),
                    width: 1,
                  )
                : BorderSide.none,
          ),
        ),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            leading,
            const HGapXs(),
            Text(
              label,
              style: AppTheme.bodyMedium.copyWith(
                color: isSelected
                    ? AppTheme.textPrimaryColor(context)
                    : AppTheme.textSecondaryColor(context),
                fontSize: 13,
                fontWeight: isSelected ? FontWeight.w600 : FontWeight.w500,
              ),
            ),
          ],
        ),
      ),
    );
  }

  Future<void> _openManageLabels() async {
    await Navigator.push(
      context,
      MaterialPageRoute(
        builder: (_) => const ManageLabelsScreen(initialTab: 0),
      ),
    );
    await _loadLabelCounts();
  }

  Future<void> _openAllLabelsSheet(
    List<({String label, IconData icon, String? iconName, Color color})> presets,
    String currentLower,
  ) async {
    final picked = await showModalBottomSheet<String>(
      context: context,
      backgroundColor: Colors.transparent,
      isScrollControlled: true,
      builder: (_) => DraggableScrollableSheet(
        initialChildSize: 0.5,
        minChildSize: 0.35,
        maxChildSize: 0.85,
        expand: false,
        builder: (sheetContext, scrollController) {
          final borderColor = AppTheme.borderColor(sheetContext);
          return Container(
            decoration: BoxDecoration(
              color: AppTheme.surface(sheetContext),
              borderRadius:
                  const BorderRadius.vertical(top: Radius.circular(24)),
              border: Border.all(color: borderColor),
            ),
            child: SingleChildScrollView(
              controller: scrollController,
              padding: EdgeInsets.fromLTRB(
                20,
                14,
                20,
                MediaQuery.paddingOf(sheetContext).bottom + 24,
              ),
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
                      'Select Label',
                      style: AppTheme.headingSmall
                          .copyWith(fontWeight: FontWeight.bold),
                    ),
                  ),
                  const VGapLg(),
                  Wrap(
                    spacing: 8,
                    runSpacing: 8,
                    children: [
                      ...presets.map((item) {
                        final isSelected =
                            !_showCustomInput && currentLower == item.label.toLowerCase();
                        final leading = item.iconName != null &&
                                HourLogLabelConfig.isEmoji(item.iconName!)
                            ? HourLogLabelConfig.buildSymbol(
                                item.iconName!,
                                size: 15,
                              )
                            : Icon(
                                item.icon,
                                size: 16,
                                color: isSelected
                                    ? item.color
                                    : item.color.withValues(alpha: 0.75),
                              );
                        return _buildBeveledLabelChip(
                          sheetContext,
                          label: item.label,
                          leading: leading,
                          color: item.color,
                          isSelected: isSelected,
                          onTap: () => Navigator.pop(sheetContext, item.label),
                        );
                      }),
                      _buildBeveledLabelChip(
                        sheetContext,
                        label: 'Manage',
                        leading: Icon(
                          Icons.tune_rounded,
                          size: 16,
                          color: AppTheme.textSecondaryColor(sheetContext),
                        ),
                        color: AppTheme.textSecondaryColor(sheetContext),
                        isSelected: false,
                        onTap: () async {
                          Navigator.pop(sheetContext);
                          await _openManageLabels();
                        },
                      ),
                    ],
                  ),
                ],
              ),
            ),
          );
        },
      ),
    );
    if (picked != null && mounted) {
      if (_showCustomInput) {
        setState(() => _showCustomInput = false);
      }
      _labelController.text = picked;
      _labelController.selection = TextSelection.fromPosition(
        TextPosition(offset: picked.length),
      );
    }
  }

  Widget _buildSuggestionChips() {
    return ValueListenableBuilder<TextEditingValue>(
      valueListenable: _labelController,
      builder: (context, value, _) {
        final current = value.text.trim().toLowerCase();
        final presets = _labelPresets;
        return LayoutBuilder(
          builder: (context, constraints) {
            final visibleIndices = _computeTwoRowLabelIndices(
              constraints.maxWidth,
              Directionality.of(context),
              presets,
              current,
            );
            final showMore = visibleIndices.length < presets.length;

            return Wrap(
              spacing: 8,
              runSpacing: 8,
              children: [
                _buildBeveledLabelChip(
                  context,
                  label: 'Custom',
                  leading: Icon(
                    Icons.add_rounded,
                    size: 16,
                    color: _showCustomInput
                        ? AppTheme.primaryColor
                        : AppTheme.textSecondaryColor(context),
                  ),
                  color: AppTheme.primaryColor,
                  isSelected: _showCustomInput,
                  onTap: () =>
                      setState(() => _showCustomInput = !_showCustomInput),
                ),
                ...visibleIndices.map((index) {
                  final item = presets[index];
                  final isSelected =
                      !_showCustomInput && current == item.label.toLowerCase();
                  final leading = item.iconName != null &&
                          HourLogLabelConfig.isEmoji(item.iconName!)
                      ? HourLogLabelConfig.buildSymbol(
                          item.iconName!,
                          size: 15,
                        )
                      : Icon(
                          item.icon,
                          size: 16,
                          color: isSelected
                              ? item.color
                              : item.color.withValues(alpha: 0.75),
                        );
                  return _buildBeveledLabelChip(
                    context,
                    label: item.label,
                    leading: leading,
                    color: item.color,
                    isSelected: isSelected,
                    onTap: () {
                      if (_showCustomInput) {
                        setState(() => _showCustomInput = false);
                      }
                      _labelController.text = item.label;
                      _labelController.selection = TextSelection.fromPosition(
                        TextPosition(offset: item.label.length),
                      );
                    },
                  );
                }),
                if (showMore)
                  _buildBeveledLabelChip(
                    context,
                    label: 'more',
                    leading: Icon(
                      Icons.keyboard_arrow_down_rounded,
                      size: 16,
                      color: AppTheme.textSecondaryColor(context),
                    ),
                    color: AppTheme.textSecondaryColor(context),
                    isSelected: false,
                    onTap: () => _openAllLabelsSheet(presets, current),
                  )
                else
                  _buildBeveledLabelChip(
                    context,
                    label: 'Manage',
                    leading: Icon(
                      Icons.tune_rounded,
                      size: 16,
                      color: AppTheme.textSecondaryColor(context),
                    ),
                    color: AppTheme.textSecondaryColor(context),
                    isSelected: false,
                    onTap: _openManageLabels,
                  ),
              ],
            );
          },
        );
      },
    );
  }

  Widget _buildDurationPresets() {
    return DurationPresetSelector(
      selectedMinutes: _duration.inMinutes,
      showCustomButton: true,
      isCustomSelected: _showCustomTimeRange,
      onCustomTap: () =>
          setState(() => _showCustomTimeRange = !_showCustomTimeRange),
      onSelected: (minutes) {
        setState(() => _showCustomTimeRange = false);
        _applyPreset(minutes);
      },
    );
  }

  Widget _buildTimeRange() {
    return Row(
      children: [
        Expanded(
          child: TextButton(
            onPressed: _pickStart,
            style: TextButton.styleFrom(
              padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 8),
              alignment: Alignment.centerLeft,
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              mainAxisSize: MainAxisSize.min,
              children: [
                Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Text(
                      'Start',
                      style: AppTheme.bodySmall.copyWith(
                        color: AppTheme.textSecondaryColor(context),
                        fontSize: 11,
                      ),
                    ),
                    const HGapXs(),
                    Icon(
                      Icons.edit_rounded,
                      size: 12,
                      color: AppTheme.textSecondaryColor(context),
                    ),
                  ],
                ),
                const SizedBox(height: 2),
                Text(
                  _timeFormat.format(_startTime),
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: AppTheme.bodySmall.copyWith(
                    color: AppTheme.primaryAccentColor(context),
                    fontWeight: FontWeight.w700,
                    fontSize: 13.5,
                  ),
                ),
              ],
            ),
          ),
        ),
        Container(
          padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
          decoration: BoxDecoration(
            color: AppTheme.primaryColor.withValues(alpha: 0.14),
            borderRadius: BorderRadius.circular(20),
            border: Border.all(
              color: AppTheme.primaryColor.withValues(alpha: 0.3),
            ),
          ),
          child: Text(
            _formatDuration(_duration),
            style: TextStyle(
              color: AppTheme.primaryAccentColor(context),
              fontSize: 11.5,
              fontWeight: FontWeight.w700,
            ),
          ),
        ),
        Expanded(
          child: TextButton(
            onPressed: _pickEnd,
            style: TextButton.styleFrom(
              padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 8),
              alignment: Alignment.centerRight,
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.end,
              mainAxisSize: MainAxisSize.min,
              children: [
                Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Icon(
                      Icons.edit_rounded,
                      size: 12,
                      color: AppTheme.textSecondaryColor(context),
                    ),
                    const HGapXs(),
                    Text(
                      'End',
                      style: AppTheme.bodySmall.copyWith(
                        color: AppTheme.textSecondaryColor(context),
                        fontSize: 11,
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 2),
                Text(
                  _timeFormat.format(_endTime),
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: AppTheme.bodySmall.copyWith(
                    color: AppTheme.primaryAccentColor(context),
                    fontWeight: FontWeight.w700,
                    fontSize: 13.5,
                  ),
                ),
              ],
            ),
          ),
        ),
      ],
    );
  }

  Widget _buildActionButtons() {
    return AppActionButtons(
      primaryLabel: _isEditing ? 'Save Changes' : 'Log Hours',
      onPrimaryPressed: _save,
      isPrimaryLoading: _saving,
      primaryColor: AppTheme.primaryColor,
      secondaryLabel: _isEditing ? 'Delete' : null,
      onSecondaryPressed: _isEditing ? _confirmDelete : null,
      isSecondaryLoading: _deleting,
      height: 50,
    );
  }

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: EdgeInsets.only(bottom: MediaQuery.viewInsetsOf(context).bottom),
      child: DraggableScrollableSheet(
        controller: _sheetController,
        initialChildSize: 0.72,
        minChildSize: 0.4,
        maxChildSize: 0.92,
        expand: false,
        builder: (context, scrollController) {
          return Container(
            decoration: BoxDecoration(
              color: AppTheme.background(context).withValues(alpha: 0.95),
              borderRadius: const BorderRadius.vertical(top: Radius.circular(32)),
              border: Border.all(color: AppTheme.borderColor(context), width: 1),
              boxShadow: [
                BoxShadow(
                  color: AppTheme.shadowColor(context),
                  blurRadius: 16,
                  offset: const Offset(0, -4),
                ),
              ],
            ),
            child: ClipRRect(
              borderRadius: const BorderRadius.vertical(top: Radius.circular(32)),
              child: Column(
                children: [
                  const VGapSm(),
                  Container(
                    width: 40,
                    height: 4,
                    decoration: BoxDecoration(
                      color: AppTheme.borderColor(context),
                      borderRadius: BorderRadius.circular(2),
                    ),
                  ),
                  const VGapSm(),
                  Expanded(
                    child: ListView(
                      controller: scrollController,
                      physics: const BouncingScrollPhysics(),
                      padding: const EdgeInsets.symmetric(horizontal: 20),
                      children: [
                        _buildHeader(),
                        const VGapLg(),
                        _buildSectionTitle('Duration'),
                        const VGapSm(),
                        _buildDurationPresets(),
                        if (_showCustomTimeRange) ...[
                          const VGapLg(),
                          _buildSectionTitle('Time Range'),
                          const VGapSm(),
                          _buildTimeRange(),
                        ],
                        const VGapLg(),
                        _buildSectionTitle('What did you do?'),
                        const VGapMd(),
                        _buildSuggestionChips(),
                        if (_showCustomInput) ...[
                          const VGapMd(),
                          _buildLabelInput(),
                        ],
                        const VGapLg(),
                        _buildActionButtons(),
                        const VGapXl(),
                      ],
                    ),
                  ),
                ],
              ),
            ),
          );
        },
      ),
    );
  }
}

class _HourChoiceChip extends StatelessWidget {
  final String label;
  final IconData? icon;
  final bool selected;
  final VoidCallback onTap;

  const _HourChoiceChip({
    required this.label,
    this.icon,
    required this.selected,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    return ChoiceChip(
      avatar: icon == null
          ? null
          : Icon(
              icon,
              size: 14,
              color: selected
                  ? AppTheme.primaryAccentColor(context)
                  : AppTheme.textSecondaryColor(context),
            ),
      label: Text(label),
      selected: selected,
      onSelected: (_) => onTap(),
      selectedColor: AppTheme.segmentedSelectedBgColor(context),
      backgroundColor: AppTheme.surface(context).withValues(alpha: 0.25),
      side: BorderSide(
        color: selected ? AppTheme.primaryColor : AppTheme.borderColor(context),
        width: 1.2,
      ),
      labelStyle: TextStyle(
        color: selected
            ? AppTheme.primaryAccentColor(context)
            : AppTheme.textSecondaryColor(context),
        fontSize: 12,
        fontWeight: selected ? FontWeight.bold : FontWeight.w500,
      ),
      showCheckmark: false,
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
    );
  }
}

class _TimeField extends StatelessWidget {
  final String label;
  final DateTime dateTime;
  final DateFormat dayFormat;
  final DateFormat timeFormat;
  final IconData icon;
  final VoidCallback onTap;

  const _TimeField({
    required this.label,
    required this.dateTime,
    required this.dayFormat,
    required this.timeFormat,
    required this.icon,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    return InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(12),
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
        decoration: BoxDecoration(
          color: AppTheme.subtleFillColor(context),
          borderRadius: BorderRadius.circular(12),
          border: Border.all(color: AppTheme.borderColor(context)),
        ),
        child: Row(
          children: [
            Icon(icon, size: 16, color: AppTheme.primaryAccentColor(context)),
            const HGapSm(),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    label.toUpperCase(),
                    style: AppTheme.bodySmall.copyWith(
                      color: AppTheme.textSecondaryColor(context),
                      fontWeight: FontWeight.w600,
                      letterSpacing: 0.6,
                      fontSize: 10,
                    ),
                  ),
                  const VGapXs(),
                  Text(
                    '${dayFormat.format(dateTime)} · ${timeFormat.format(dateTime)}',
                    style: TextStyle(
                      color: AppTheme.textPrimaryColor(context),
                      fontSize: 13,
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                ],
              ),
            ),
            Icon(
              Icons.edit_rounded,
              size: 14,
              color: AppTheme.textSecondaryColor(context),
            ),
          ],
        ),
      ),
    );
  }
}
