import 'package:flutter/material.dart';
import 'package:intl/intl.dart';
import '../controllers/day_planner_controller.dart';
import '../models/activity.dart';
import '../models/day_plan_item.dart';
import '../theme/app_theme.dart';
import '../widgets/app_spacers.dart';
import '../widgets/full_screen_page.dart';

class DayPlannerScreen extends StatefulWidget {
  const DayPlannerScreen({super.key});

  @override
  State<DayPlannerScreen> createState() => _DayPlannerScreenState();
}

class _DayPlannerScreenState extends State<DayPlannerScreen> {
  static final DateFormat _dateLabelFormat = DateFormat('EEE, d MMM yyyy');

  late final DayPlannerController _controller;
  final TextEditingController _inputController = TextEditingController();
  final FocusNode _inputFocus = FocusNode();

  @override
  void initState() {
    super.initState();
    _controller = DayPlannerController();
  }

  @override
  void dispose() {
    _controller.dispose();
    _inputController.dispose();
    _inputFocus.dispose();
    super.dispose();
  }

  void _unfocus() => FocusScope.of(context).unfocus();

  void _submitNewTask() {
    final text = _inputController.text.trim();
    if (text.isEmpty) return;
    _inputController.clear();
    _controller.addNewTask(text);
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      resizeToAvoidBottomInset: false,
      backgroundColor: Colors.transparent,
      body: GestureDetector(
        onTap: _unfocus,
        child: Stack(
          children: [
            FullScreenPage(
              title: 'Day Planner',
              showBackButton: true,
              showScaffold: false,
              isScrollable: false,
              padding: EdgeInsets.zero,
              children: [
                _DayPlannerHeader(
                  dateLabel: _dateLabelFormat.format(_controller.today).toUpperCase(),
                ),
                const VGapXs(),
                Expanded(
                  child: _DayPlannerBoard(controller: _controller),
                ),
              ],
            ),
            _KeyboardPositionedAddBar(
              controller: _controller,
              inputController: _inputController,
              focusNode: _inputFocus,
              onSubmit: _submitNewTask,
            ),
          ],
        ),
      ),
    );
  }
}

class _DayPlannerHeader extends StatelessWidget {
  final String dateLabel;

  const _DayPlannerHeader({required this.dateLabel});

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 4),
      child: Row(
        mainAxisAlignment: MainAxisAlignment.spaceBetween,
        children: [
          Text(
            dateLabel,
            style: AppTheme.bodySmall.copyWith(
              color: AppTheme.primaryAccentColor(context),
              fontWeight: FontWeight.bold,
              letterSpacing: 1.1,
            ),
          ),
          Text(
            'Drag to prioritize',
            style: AppTheme.bodySmall.copyWith(
              color: AppTheme.textSecondaryColor(context),
              fontSize: 11,
            ),
          ),
        ],
      ),
    );
  }
}

class _DayPlannerBoard extends StatelessWidget {
  final DayPlannerController controller;

  const _DayPlannerBoard({required this.controller});

  @override
  Widget build(BuildContext context) {
    final bottomSafe = MediaQuery.paddingOf(context).bottom;
    return Padding(
      padding: EdgeInsets.fromLTRB(12, 0, 12, bottomSafe + 102),
      child: ListenableBuilder(
        listenable: controller,
        builder: (context, _) {
          return Row(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Expanded(
                flex: 4,
                child: _LeftActivitiesColumn(
                  dueItems: controller.dueItems,
                  activities: controller.todayActivities,
                  placedActivityIds: controller.placedActivityIds,
                  completedActivityIds: controller.completedActivityIds,
                ),
              ),
              const HGapSm(),
              Expanded(
                flex: 6,
                child: Column(
                  children: [
                    Expanded(
                      child: _PriorityBucket(
                        priority: DayPlanPriority.high,
                        title: 'HIGH PRIORITY',
                        accentColor: AppTheme.errorColor,
                        items: controller.highItems,
                        completedActivityIds: controller.completedActivityIds,
                        onAccept: (data) =>
                            controller.handleDrop(data, DayPlanPriority.high),
                        onDelete: controller.deleteItem,
                      ),
                    ),
                    const VGapSm(),
                    Expanded(
                      child: _PriorityBucket(
                        priority: DayPlanPriority.medium,
                        title: 'MEDIUM PRIORITY',
                        accentColor: AppTheme.warningColor,
                        items: controller.mediumItems,
                        completedActivityIds: controller.completedActivityIds,
                        onAccept: (data) =>
                            controller.handleDrop(data, DayPlanPriority.medium),
                        onDelete: controller.deleteItem,
                      ),
                    ),
                    const VGapSm(),
                    Expanded(
                      child: _PriorityBucket(
                        priority: DayPlanPriority.low,
                        title: 'LOW PRIORITY',
                        accentColor: AppTheme.primaryColor,
                        items: controller.lowItems,
                        completedActivityIds: controller.completedActivityIds,
                        onAccept: (data) =>
                            controller.handleDrop(data, DayPlanPriority.low),
                        onDelete: controller.deleteItem,
                      ),
                    ),
                  ],
                ),
              ),
            ],
          );
        },
      ),
    );
  }
}

class _KeyboardPositionedAddBar extends StatelessWidget {
  final DayPlannerController controller;
  final TextEditingController inputController;
  final FocusNode focusNode;
  final VoidCallback onSubmit;

  const _KeyboardPositionedAddBar({
    required this.controller,
    required this.inputController,
    required this.focusNode,
    required this.onSubmit,
  });

  @override
  Widget build(BuildContext context) {
    final bottomInset = MediaQuery.viewInsetsOf(context).bottom;
    return Positioned(
      left: 0,
      right: 0,
      bottom: bottomInset,
      child: ListenableBuilder(
        listenable: controller,
        builder: (context, _) {
          return _BottomAddTaskBar(
            controller: inputController,
            focusNode: focusNode,
            selectedPriority: controller.selectedPriority,
            onSelectPriority: controller.selectPriority,
            onSubmit: onSubmit,
          );
        },
      ),
    );
  }
}

class _LeftActivitiesColumn extends StatelessWidget {
  final List<DayPlanItem> dueItems;
  final List<Activity> activities;
  final Set<String> placedActivityIds;
  final Set<String> completedActivityIds;

  const _LeftActivitiesColumn({
    required this.dueItems,
    required this.activities,
    required this.placedActivityIds,
    required this.completedActivityIds,
  });

  @override
  Widget build(BuildContext context) {
    final borderColor = AppTheme.borderColor(context);
    final totalCount = dueItems.length + activities.length;
    return Container(
      decoration: BoxDecoration(
        color: AppTheme.surface(context).withValues(alpha: 0.45),
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: borderColor),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 8),
            decoration: BoxDecoration(
              border: Border(bottom: BorderSide(color: borderColor)),
            ),
            child: Text(
              'ACTIVITIES ($totalCount)',
              style: AppTheme.bodySmall.copyWith(
                color: AppTheme.textSecondaryColor(context),
                fontWeight: FontWeight.bold,
                fontSize: 10.5,
                letterSpacing: 0.8,
              ),
            ),
          ),
          Expanded(
            child: totalCount == 0
                ? Center(
                    child: Padding(
                      padding: const EdgeInsets.all(12),
                      child: Text(
                        'No activities today',
                        textAlign: TextAlign.center,
                        style: AppTheme.bodySmall.copyWith(
                          color: AppTheme.textSecondaryColor(context),
                          fontSize: 11,
                        ),
                      ),
                    ),
                  )
                : ListView.separated(
                    padding: const EdgeInsets.all(8),
                    itemCount: totalCount,
                    separatorBuilder: (_, __) => const VGapXs(),
                    itemBuilder: (context, index) {
                      if (index < dueItems.length) {
                        final item = dueItems[index];
                        return _DraggableDueTile(
                          key: ValueKey('due_${item.id}'),
                          item: item,
                        );
                      }
                      final activity = activities[index - dueItems.length];
                      return _DraggableActivityTile(
                        key: ValueKey(activity.id),
                        activity: activity,
                        isPlaced: placedActivityIds.contains(activity.id),
                        isCompleted: completedActivityIds.contains(activity.id),
                      );
                    },
                  ),
          ),
        ],
      ),
    );
  }
}

class _DraggableDueTile extends StatelessWidget {
  final DayPlanItem item;

  const _DraggableDueTile({
    super.key,
    required this.item,
  });

  @override
  Widget build(BuildContext context) {
    final feedbackTile = Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 8),
      decoration: BoxDecoration(
        color: AppTheme.warningColor.withValues(alpha: 0.14),
        borderRadius: BorderRadius.circular(10),
        border: Border.all(
          color: AppTheme.warningColor.withValues(alpha: 0.5),
        ),
      ),
      child: Text(
        item.title,
        maxLines: 2,
        overflow: TextOverflow.ellipsis,
        style: TextStyle(
          color: AppTheme.textPrimaryColor(context),
          fontSize: 12,
          fontWeight: FontWeight.w500,
        ),
      ),
    );

    return Container(
      padding: const EdgeInsets.fromLTRB(8, 8, 2, 8),
      decoration: BoxDecoration(
        color: AppTheme.warningColor.withValues(alpha: 0.08),
        borderRadius: BorderRadius.circular(10),
        border: Border.all(
          color: AppTheme.warningColor.withValues(alpha: 0.35),
        ),
      ),
      child: Row(
        children: [
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              mainAxisSize: MainAxisSize.min,
              children: [
                Text(
                  item.title,
                  maxLines: 2,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(
                    color: AppTheme.textPrimaryColor(context),
                    fontSize: 12,
                    fontWeight: FontWeight.w500,
                  ),
                ),
                const VGapXs(),
                Container(
                  padding: const EdgeInsets.symmetric(horizontal: 5, vertical: 1),
                  decoration: BoxDecoration(
                    color: AppTheme.warningColor.withValues(alpha: 0.16),
                    borderRadius: BorderRadius.circular(4),
                  ),
                  child: const Text(
                    'Due',
                    style: TextStyle(
                      color: AppTheme.warningColor,
                      fontSize: 9.5,
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                ),
              ],
            ),
          ),
          Draggable<Object>(
            data: item,
            feedback: Material(
              color: Colors.transparent,
              child: SizedBox(
                width: 150,
                child: feedbackTile,
              ),
            ),
            child: Padding(
              padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 8),
              child: Icon(
                Icons.drag_indicator_rounded,
                size: 16,
                color: AppTheme.warningColor.withValues(alpha: 0.8),
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class _DraggableActivityTile extends StatelessWidget {
  final Activity activity;
  final bool isPlaced;
  final bool isCompleted;

  const _DraggableActivityTile({
    super.key,
    required this.activity,
    required this.isPlaced,
    required this.isCompleted,
  });

  @override
  Widget build(BuildContext context) {
    final borderColor = AppTheme.borderColor(context);
    final feedbackTile = Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 8),
      decoration: BoxDecoration(
        color: AppTheme.surface(context),
        borderRadius: BorderRadius.circular(10),
        border: Border.all(color: AppTheme.primaryColor),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          if (activity.symbolValue != null && activity.symbolValue!.isNotEmpty) ...[
            Text(activity.symbolValue!, style: const TextStyle(fontSize: 13)),
            const HGapXs(),
          ],
          Expanded(
            child: Text(
              activity.name,
              maxLines: 2,
              overflow: TextOverflow.ellipsis,
              style: TextStyle(
                color: AppTheme.textPrimaryColor(context),
                fontSize: 12,
                fontWeight: FontWeight.w500,
              ),
            ),
          ),
        ],
      ),
    );

    return Container(
      padding: const EdgeInsets.fromLTRB(8, 8, 2, 8),
      decoration: BoxDecoration(
        color: isPlaced
            ? AppTheme.primaryColor.withValues(alpha: 0.08)
            : AppTheme.surface(context).withValues(alpha: 0.7),
        borderRadius: BorderRadius.circular(10),
        border: Border.all(
          color: isPlaced
              ? AppTheme.primaryColor.withValues(alpha: 0.3)
              : borderColor,
        ),
      ),
      child: Row(
        children: [
          if (activity.symbolValue != null && activity.symbolValue!.isNotEmpty) ...[
            Text(activity.symbolValue!, style: const TextStyle(fontSize: 13)),
            const HGapXs(),
          ],
          Expanded(
            child: Text(
              activity.name,
              maxLines: 2,
              overflow: TextOverflow.ellipsis,
              style: TextStyle(
                color: isCompleted
                    ? AppTheme.textSecondaryColor(context)
                    : AppTheme.textPrimaryColor(context)
                        .withValues(alpha: isPlaced ? 0.65 : 1.0),
                decoration: isCompleted ? TextDecoration.lineThrough : null,
                fontSize: 12,
                fontWeight: FontWeight.w500,
              ),
            ),
          ),
          Draggable<Object>(
            data: activity,
            feedback: Material(
              color: Colors.transparent,
              child: SizedBox(
                width: 150,
                child: feedbackTile,
              ),
            ),
            child: Padding(
              padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 8),
              child: Icon(
                Icons.drag_indicator_rounded,
                size: 16,
                color: AppTheme.textSecondaryColor(context).withValues(alpha: 0.65),
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class _PriorityBucket extends StatelessWidget {
  final DayPlanPriority priority;
  final String title;
  final Color accentColor;
  final List<DayPlanItem> items;
  final Set<String> completedActivityIds;
  final ValueChanged<Object> onAccept;
  final Future<void> Function(String id) onDelete;

  const _PriorityBucket({
    required this.priority,
    required this.title,
    required this.accentColor,
    required this.items,
    required this.completedActivityIds,
    required this.onAccept,
    required this.onDelete,
  });

  @override
  Widget build(BuildContext context) {
    final borderColor = AppTheme.borderColor(context);

    return DragTarget<Object>(
      onAcceptWithDetails: (details) => onAccept(details.data),
      builder: (context, candidateData, rejectedData) {
        final isHovered = candidateData.isNotEmpty;
        return AnimatedContainer(
          duration: const Duration(milliseconds: 150),
          decoration: BoxDecoration(
            color: isHovered
                ? accentColor.withValues(alpha: 0.12)
                : AppTheme.surface(context).withValues(alpha: 0.45),
            borderRadius: BorderRadius.circular(14),
            border: Border.all(
              color: isHovered ? accentColor : borderColor,
              width: isHovered ? 1.8 : 1.0,
            ),
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
                decoration: BoxDecoration(
                  color: accentColor.withValues(alpha: 0.1),
                  borderRadius: const BorderRadius.vertical(top: Radius.circular(13)),
                  border: Border(bottom: BorderSide(color: borderColor)),
                ),
                child: Row(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: [
                    Text(
                      title,
                      style: TextStyle(
                        color: accentColor,
                        fontSize: 10,
                        fontWeight: FontWeight.w800,
                        letterSpacing: 0.8,
                      ),
                    ),
                    Text(
                      '${items.length}',
                      style: TextStyle(
                        color: accentColor,
                        fontSize: 10,
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                  ],
                ),
              ),
              Expanded(
                child: items.isEmpty
                    ? Center(
                        child: Text(
                          isHovered ? 'Drop here' : 'Drag or add below',
                          style: TextStyle(
                            color: isHovered
                                ? accentColor
                                : AppTheme.textSecondaryColor(context)
                                    .withValues(alpha: 0.5),
                            fontSize: 11,
                          ),
                        ),
                      )
                    : ListView.separated(
                        padding: const EdgeInsets.all(6),
                        itemCount: items.length,
                        separatorBuilder: (_, __) => const VGapXs(),
                        itemBuilder: (context, index) {
                          final item = items[index];
                          final isCompleted = item.isCompleted ||
                              (item.activityId != null &&
                                  completedActivityIds.contains(item.activityId));
                          return _PlanItemTile(
                            key: ValueKey(item.id),
                            item: item,
                            isCompleted: isCompleted,
                            onDelete: () => onDelete(item.id),
                          );
                        },
                      ),
              ),
            ],
          ),
        );
      },
    );
  }
}

class _PlanItemTile extends StatelessWidget {
  final DayPlanItem item;
  final bool isCompleted;
  final VoidCallback onDelete;

  const _PlanItemTile({
    super.key,
    required this.item,
    required this.isCompleted,
    required this.onDelete,
  });

  @override
  Widget build(BuildContext context) {
    final borderColor = AppTheme.borderColor(context);
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 7),
      decoration: BoxDecoration(
        color: isCompleted
            ? AppTheme.subtleFillColor(context)
            : AppTheme.surface(context).withValues(alpha: 0.8),
        borderRadius: BorderRadius.circular(10),
        border: Border.all(color: borderColor),
      ),
      child: Row(
        children: [
          if (item.symbolValue != null && item.symbolValue!.isNotEmpty) ...[
            Text(item.symbolValue!, style: const TextStyle(fontSize: 12)),
            const HGapXs(),
          ],
          Expanded(
            child: Text(
              item.title,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: TextStyle(
                color: isCompleted
                    ? AppTheme.textSecondaryColor(context)
                    : AppTheme.textPrimaryColor(context),
                decoration: isCompleted ? TextDecoration.lineThrough : null,
                fontSize: 12,
                fontWeight: FontWeight.w500,
              ),
            ),
          ),
          GestureDetector(
            onTap: onDelete,
            child: Padding(
              padding: const EdgeInsets.only(left: 6),
              child: Icon(
                Icons.close_rounded,
                size: 15,
                color: AppTheme.textSecondaryColor(context).withValues(alpha: 0.65),
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class _BottomAddTaskBar extends StatelessWidget {
  final TextEditingController controller;
  final FocusNode focusNode;
  final DayPlanPriority selectedPriority;
  final ValueChanged<DayPlanPriority> onSelectPriority;
  final VoidCallback onSubmit;

  const _BottomAddTaskBar({
    required this.controller,
    required this.focusNode,
    required this.selectedPriority,
    required this.onSelectPriority,
    required this.onSubmit,
  });

  @override
  Widget build(BuildContext context) {
    final borderColor = AppTheme.borderColor(context);
    final isKeyboardOpen = MediaQuery.viewInsetsOf(context).bottom > 0;
    final bottomPad = isKeyboardOpen
        ? 10.0
        : MediaQuery.paddingOf(context).bottom + 10.0;

    return Container(
      padding: EdgeInsets.fromLTRB(12, 10, 12, bottomPad),
      decoration: BoxDecoration(
        color: AppTheme.surface(context).withValues(alpha: 0.85),
        border: Border(top: BorderSide(color: borderColor)),
      ),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          Row(
            children: [
              _PriorityChoiceChip(
                label: 'High',
                color: AppTheme.errorColor,
                selected: selectedPriority == DayPlanPriority.high,
                onTap: () => onSelectPriority(DayPlanPriority.high),
              ),
              const HGapXs(),
              _PriorityChoiceChip(
                label: 'Medium',
                color: AppTheme.warningColor,
                selected: selectedPriority == DayPlanPriority.medium,
                onTap: () => onSelectPriority(DayPlanPriority.medium),
              ),
              const HGapXs(),
              _PriorityChoiceChip(
                label: 'Low',
                color: AppTheme.primaryColor,
                selected: selectedPriority == DayPlanPriority.low,
                onTap: () => onSelectPriority(DayPlanPriority.low),
              ),
            ],
          ),
          const VGapSm(),
          Row(
            children: [
              Expanded(
                child: TextField(
                  controller: controller,
                  focusNode: focusNode,
                  textInputAction: TextInputAction.done,
                  onSubmitted: (_) => onSubmit(),
                  style: TextStyle(
                    color: AppTheme.textPrimaryColor(context),
                    fontSize: 13.5,
                  ),
                  decoration: InputDecoration(
                    hintText: 'Add new task for today...',
                    hintStyle: TextStyle(
                      color: AppTheme.hintColor(context),
                      fontSize: 13,
                    ),
                    isDense: true,
                    contentPadding: const EdgeInsets.symmetric(
                      horizontal: 14,
                      vertical: 10,
                    ),
                    filled: true,
                    fillColor: AppTheme.background(context).withValues(alpha: 0.6),
                    border: OutlineInputBorder(
                      borderRadius: BorderRadius.circular(14),
                      borderSide: BorderSide(color: borderColor),
                    ),
                    enabledBorder: OutlineInputBorder(
                      borderRadius: BorderRadius.circular(14),
                      borderSide: BorderSide(color: borderColor),
                    ),
                    focusedBorder: OutlineInputBorder(
                      borderRadius: BorderRadius.circular(14),
                      borderSide: BorderSide(color: AppTheme.primaryColor),
                    ),
                  ),
                ),
              ),
              const HGapSm(),
              GestureDetector(
                onTap: onSubmit,
                child: Container(
                  width: 40,
                  height: 40,
                  decoration: BoxDecoration(
                    color: AppTheme.primaryColor,
                    borderRadius: BorderRadius.circular(12),
                  ),
                  child: const Icon(
                    Icons.add_rounded,
                    color: Colors.white,
                    size: 22,
                  ),
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }
}

class _PriorityChoiceChip extends StatelessWidget {
  final String label;
  final Color color;
  final bool selected;
  final VoidCallback onTap;

  const _PriorityChoiceChip({
    required this.label,
    required this.color,
    required this.selected,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    return GestureDetector(
      onTap: onTap,
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 5),
        decoration: BoxDecoration(
          color: selected ? color.withValues(alpha: 0.16) : Colors.transparent,
          borderRadius: BorderRadius.circular(16),
          border: Border.all(
            color: selected ? color : AppTheme.borderColor(context),
          ),
        ),
        child: Text(
          label,
          style: TextStyle(
            color: selected ? color : AppTheme.textSecondaryColor(context),
            fontSize: 11.5,
            fontWeight: selected ? FontWeight.w700 : FontWeight.w500,
          ),
        ),
      ),
    );
  }
}
