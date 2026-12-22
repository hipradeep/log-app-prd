import 'package:flutter/material.dart';
import 'package:intl/intl.dart';
import '../controllers/hour_log_controller.dart';
import '../models/hour_log_entry.dart';
import '../services/app_usage_service.dart';
import '../theme/app_theme.dart';
import '../widgets/app_bar_icon_button.dart';
import '../widgets/app_provider.dart';
import '../widgets/app_spacers.dart';
import '../widgets/full_screen_page.dart';
import '../widgets/log_hours_sheet.dart';
import 'activity_streak_history_screen.dart';
import 'hour_log_history_months_screen.dart';

/// Opens the create/edit hours sheet. New entries default to the last hour.
Future<void> showLogHoursSheet(
  BuildContext context, {
  HourLogEntry? entry,
}) {
  final now = DateTime.now();
  return showModalBottomSheet<void>(
    context: context,
    isScrollControlled: true,
    backgroundColor: Colors.transparent,
    builder: (_) => LogHoursSheet(
      entry: entry,
      initialStartTime:
          entry == null ? now.subtract(const Duration(hours: 1)) : null,
      initialEndTime: entry == null ? now : null,
    ),
  );
}

String _formatMinutes(int minutes) {
  if (minutes <= 0) return '0m';
  final h = minutes ~/ 60;
  final m = minutes % 60;
  if (h == 0) return '${m}m';
  return '${h}h ${m.toString().padLeft(2, '0')}m';
}

String _formatCompactMinutes(int minutes) {
  if (minutes <= 0) return '0m';
  final h = minutes ~/ 60;
  final m = minutes % 60;
  if (h == 0) return '${m}m';
  if (m == 0) return '${h}h';
  return '${h}h ${m}m';
}

String _sourceLabel(String source) {
  switch (source) {
    case HourLogSource.focus:
      return 'Focus';
    case HourLogSource.appUsage:
      return 'App Usage';
    default:
      return 'Manual';
  }
}

Color _sourceColor(String source) {
  switch (source) {
    case HourLogSource.focus:
      return AppTheme.primaryColor;
    case HourLogSource.appUsage:
      return AppTheme.secondaryColor;
    default:
      return AppTheme.successColor;
  }
}

IconData _sourceIcon(String source) {
  switch (source) {
    case HourLogSource.focus:
      return Icons.timer_rounded;
    case HourLogSource.appUsage:
      return Icons.smartphone_rounded;
    default:
      return Icons.edit_note_rounded;
  }
}

Widget _sectionTitle(BuildContext context, String title) {
  return Padding(
    padding: const EdgeInsets.only(bottom: 8),
    child: Row(
      children: [
        Text(
          title.toUpperCase(),
          style: AppTheme.bodySmall.copyWith(
            fontWeight: FontWeight.bold,
            letterSpacing: 1.0,
            color: AppTheme.textSecondaryColor(context).withValues(alpha: 0.8),
          ),
        ),
      ],
    ),
  );
}

class HourLogScreen extends StatefulWidget {
  const HourLogScreen({super.key});

  @override
  State<HourLogScreen> createState() => _HourLogScreenState();
}

class _HourLogScreenState extends State<HourLogScreen> {
  late final HourLogController _controller;

  @override
  void initState() {
    super.initState();
    _controller = HourLogController();
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  void _openPhoneAppUsage() {
    showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
      builder: (_) => const _PhoneAppUsageSheet(),
    );
  }

  @override
  Widget build(BuildContext context) {
    return AppProvider<HourLogController>(
      notifier: _controller,
      child: AnimatedBuilder(
        animation: _controller,
        builder: (context, _) {
          return FullScreenPage(
            title: 'Hour Log',
            showBackButton: true,
            padding: const EdgeInsets.symmetric(horizontal: 20),
            actions: [
              AppBarIconButton(
                icon: Icons.smartphone_rounded,
                tooltip: 'Phone App Usage',
                onTap: _openPhoneAppUsage,
              ),
            ],
            floatingActionButton: FloatingActionButton.extended(
              onPressed: () => showLogHoursSheet(context),
              backgroundColor: AppTheme.primaryColor,
              foregroundColor: Colors.white,
              elevation: 4,
              icon: const Icon(Icons.add_rounded),
              label: const Text(
                'Log Hours',
                style: TextStyle(fontWeight: FontWeight.w700),
              ),
            ),
            children: [
              if (_controller.isLoading)
                const Center(
                  child: Padding(
                    padding: EdgeInsets.all(32.0),
                    child: CircularProgressIndicator(),
                  ),
                )
              else
                const Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    VGapMd(),
                    _SourceFilterRow(),
                    VGapMd(),
                    _TodaySummaryCard(),
                    VGapLg(),
                    _EntriesSection(),
                    VGapLg(),
                    _HourLogCurrentMonthSection(),
                    VGapXxl(),
                  ],
                ),
            ],
          );
        },
      ),
    );
  }
}

class _SourceFilterRow extends StatelessWidget {
  const _SourceFilterRow();

  static const List<List<String>> _options = [
    ['all', 'All'],
    [HourLogSource.focus, 'Focus'],
    [HourLogSource.appUsage, 'App Usage'],
    [HourLogSource.manual, 'Manual'],
  ];

  @override
  Widget build(BuildContext context) {
    final controller = AppProvider.watch<HourLogController>(context);
    return SingleChildScrollView(
      scrollDirection: Axis.horizontal,
      physics: const BouncingScrollPhysics(),
      child: Row(
        children: [
          for (int i = 0; i < _options.length; i++) ...[
            if (i > 0) const HGapSm(),
            _FilterChip(
              label: _options[i][1],
              selected: controller.selectedSource == _options[i][0],
              onTap: () => controller.selectSource(_options[i][0]),
            ),
          ],
        ],
      ),
    );
  }
}

class _FilterChip extends StatelessWidget {
  final String label;
  final bool selected;
  final VoidCallback onTap;

  const _FilterChip({
    required this.label,
    required this.selected,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    return GestureDetector(
      onTap: onTap,
      behavior: HitTestBehavior.opaque,
      child: Container(
        height: 34,
        alignment: Alignment.center,
        padding: const EdgeInsets.symmetric(horizontal: 16),
        decoration: BoxDecoration(
          color: selected
              ? AppTheme.primaryColor.withValues(alpha: 0.2)
              : AppTheme.surface(context).withValues(alpha: 0.35),
          borderRadius: BorderRadius.circular(10),
          border: Border.all(
            color: selected
                ? AppTheme.primaryColor
                : AppTheme.borderColor(context),
          ),
        ),
        child: Text(
          label,
          style: TextStyle(
            color: selected
                ? AppTheme.primaryAccentColor(context)
                : AppTheme.textPrimaryColor(context),
            fontSize: 12,
            fontWeight: selected ? FontWeight.w700 : FontWeight.w500,
          ),
        ),
      ),
    );
  }
}

class _TodaySummaryCard extends StatelessWidget {
  const _TodaySummaryCard();

  @override
  Widget build(BuildContext context) {
    final controller = AppProvider.watch<HourLogController>(context);
    final pills = controller.todayMinutesByPill.entries.toList()
      ..sort((a, b) => b.value.compareTo(a.value));

    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: AppTheme.surface(context).withValues(alpha: 0.45),
        borderRadius: BorderRadius.circular(18),
        border: Border.all(color: AppTheme.borderColor(context)),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Icon(
                Icons.today_rounded,
                size: 16,
                color: AppTheme.primaryAccentColor(context),
              ),
              const HGapSm(),
              Text(
                'TODAY',
                style: AppTheme.bodySmall.copyWith(
                  color: AppTheme.primaryAccentColor(context),
                  fontWeight: FontWeight.bold,
                  letterSpacing: 1.0,
                ),
              ),
              const Spacer(),
              Text(
                '${controller.todayLogs.length} '
                '${controller.todayLogs.length == 1 ? 'entry' : 'entries'}',
                style: AppTheme.bodySmall.copyWith(
                  color: AppTheme.textSecondaryColor(context),
                ),
              ),
            ],
          ),
          const VGapMd(),
          Row(
            crossAxisAlignment: CrossAxisAlignment.end,
            children: [
              Text(
                _formatMinutes(controller.todayTotalMinutes),
                style: AppTheme.headingMedium.copyWith(
                  fontSize: 32,
                  fontWeight: FontWeight.w800,
                  letterSpacing: -0.5,
                ),
              ),
              const HGapSm(),
              Padding(
                padding: const EdgeInsets.only(bottom: 6),
                child: Text(
                  'logged',
                  style: AppTheme.bodySmall.copyWith(
                    color: AppTheme.textSecondaryColor(context),
                  ),
                ),
              ),
            ],
          ),
          const VGapMd(),
          if (pills.isEmpty)
            Text(
              'No hours logged yet today.',
              style: AppTheme.bodySmall.copyWith(
                color: AppTheme.textSecondaryColor(context).withValues(alpha: 0.7),
              ),
            )
          else
            Wrap(
              spacing: 8,
              runSpacing: 8,
              children: pills
                  .map((e) => _BreakdownPill(label: e.key, minutes: e.value))
                  .toList(),
            ),
        ],
      ),
    );
  }
}

class _BreakdownPill extends StatelessWidget {
  final String label;
  final int minutes;

  const _BreakdownPill({required this.label, required this.minutes});

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
      decoration: BoxDecoration(
        color: AppTheme.primaryColor.withValues(alpha: 0.12),
        borderRadius: BorderRadius.circular(20),
        border: Border.all(
          color: AppTheme.primaryColor.withValues(alpha: 0.28),
        ),
      ),
      child: Text(
        '$label · ${_formatCompactMinutes(minutes)}',
        style: TextStyle(
          color: AppTheme.primaryAccentColor(context),
          fontSize: 11.5,
          fontWeight: FontWeight.w600,
        ),
      ),
    );
  }
}

class _EntriesSection extends StatelessWidget {
  const _EntriesSection();

  @override
  Widget build(BuildContext context) {
    final controller = AppProvider.watch<HourLogController>(context);
    final today = controller.todayLogs;
    final recent = controller.recentLogs;

    if (controller.filteredLogs.isEmpty) {
      return _EmptyEntries(hasAnyLogs: controller.logs.isNotEmpty);
    }

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        if (today.isNotEmpty) ...[
          _sectionTitle(context, 'Today'),
          ...today.map((entry) => _HourLogRow(entry: entry)),
          const VGapMd(),
        ],
        if (recent.isNotEmpty) ...[
          _sectionTitle(context, 'Recent'),
          ...recent.map((entry) => _HourLogRow(entry: entry)),
        ],
      ],
    );
  }
}

class _EmptyEntries extends StatelessWidget {
  final bool hasAnyLogs;

  const _EmptyEntries({required this.hasAnyLogs});

  @override
  Widget build(BuildContext context) {
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.symmetric(vertical: 28, horizontal: 16),
      decoration: BoxDecoration(
        color: AppTheme.surface(context).withValues(alpha: 0.25),
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: AppTheme.borderColor(context)),
      ),
      child: Column(
        children: [
          Icon(
            Icons.hourglass_empty_rounded,
            size: 40,
            color: AppTheme.textSecondaryColor(context).withValues(alpha: 0.4),
          ),
          const VGapSm(),
          Text(
            hasAnyLogs
                ? 'No entries for this filter.'
                : 'No hours logged yet.',
            style: AppTheme.bodyMedium.copyWith(
              color: AppTheme.textSecondaryColor(context).withValues(alpha: 0.8),
            ),
          ),
          const VGapXs(),
          Text(
            'Tap “Log Hours” to record your first entry.',
            textAlign: TextAlign.center,
            style: AppTheme.bodySmall.copyWith(
              color: AppTheme.textSecondaryColor(context).withValues(alpha: 0.6),
            ),
          ),
        ],
      ),
    );
  }
}

class _HourLogRow extends StatelessWidget {
  final HourLogEntry entry;

  const _HourLogRow({required this.entry});

  static final DateFormat _timeFormat = DateFormat('h:mm a');

  String get _title {
    if (entry.source == HourLogSource.appUsage) {
      final app = entry.appName?.trim();
      if (app != null && app.isNotEmpty && app != entry.label) {
        return '${entry.label} · $app';
      }
    }
    return entry.label;
  }

  @override
  Widget build(BuildContext context) {
    final accent = _sourceColor(entry.source);
    final range =
        '${_timeFormat.format(entry.startTime)} – ${_timeFormat.format(entry.endTime)}';

    return Container(
      margin: const EdgeInsets.only(bottom: 8),
      decoration: BoxDecoration(
        color: AppTheme.surface(context).withValues(alpha: 0.35),
        borderRadius: BorderRadius.circular(14),
        border: Border.all(color: AppTheme.borderColor(context)),
      ),
      child: Material(
        color: Colors.transparent,
        child: InkWell(
          onTap: entry.isReadOnly
              ? null
              : () => showLogHoursSheet(context, entry: entry),
          borderRadius: BorderRadius.circular(14),
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 12),
            child: Row(
              children: [
                Container(
                  width: 36,
                  height: 36,
                  decoration: BoxDecoration(
                    color: accent.withValues(alpha: 0.12),
                    borderRadius: BorderRadius.circular(10),
                    border: Border.all(color: accent.withValues(alpha: 0.25)),
                  ),
                  child: Icon(
                    _sourceIcon(entry.source),
                    color: accent,
                    size: 18,
                  ),
                ),
                const HGapMd(),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Row(
                        children: [
                          Flexible(
                            child: Text(
                              _title,
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: AppTheme.bodyMedium.copyWith(
                                color: AppTheme.textPrimaryColor(context),
                                fontWeight: FontWeight.w700,
                                fontSize: 13.5,
                              ),
                            ),
                          ),
                          const HGapXs(),
                          Text(
                            _sourceLabel(entry.source),
                            style: TextStyle(
                              color: accent.withValues(alpha: 0.9),
                              fontSize: 9.5,
                              fontWeight: FontWeight.w700,
                              letterSpacing: 0.4,
                            ),
                          ),
                        ],
                      ),
                      const VGapXs(),
                      Text(
                        range,
                        style: AppTheme.bodySmall.copyWith(
                          color: AppTheme.textSecondaryColor(context),
                          fontSize: 11,
                        ),
                      ),
                    ],
                  ),
                ),
                const HGapSm(),
                Container(
                  padding:
                      const EdgeInsets.symmetric(horizontal: 8, vertical: 5),
                  decoration: BoxDecoration(
                    color: accent.withValues(alpha: 0.12),
                    borderRadius: BorderRadius.circular(8),
                    border: Border.all(color: accent.withValues(alpha: 0.25)),
                  ),
                  child: Text(
                    _formatCompactMinutes(entry.durationMinutes),
                    style: TextStyle(
                      color: accent,
                      fontSize: 11,
                      fontWeight: FontWeight.w700,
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
}

class _HourLogCurrentMonthSection extends StatelessWidget {
  const _HourLogCurrentMonthSection();

  static final DateFormat _monthLabelFormat = DateFormat('MMMM yyyy');

  @override
  Widget build(BuildContext context) {
    final controller = AppProvider.watch<HourLogController>(context);
    final now = DateTime.now();
    final today = DateTime(now.year, now.month, now.day);
    final currentMonth = DateTime(now.year, now.month, 1);
    final dailyProgress = buildHourLogDailyProgressMap(controller.logs);

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Row(
          children: [
            Icon(
              Icons.calendar_month_rounded,
              color: AppTheme.primaryAccentColor(context),
              size: 16,
            ),
            const HGapSm(),
            Text(
              'THIS MONTH',
              style: AppTheme.bodySmall.copyWith(
                color: AppTheme.primaryAccentColor(context),
                fontWeight: FontWeight.bold,
                letterSpacing: 0.5,
              ),
            ),
          ],
        ),
        const VGapSm(),
        RepaintBoundary(
          child: ActivityMonthCalendarCard(
            monthDate: currentMonth,
            monthLabel: _monthLabelFormat.format(currentMonth),
            today: today,
            dailyProgress: dailyProgress,
          ),
        ),
        const VGapXs(),
        SizedBox(
          width: double.infinity,
          child: TextButton.icon(
            onPressed: () {
              Navigator.push(
                context,
                MaterialPageRoute(
                  builder: (_) => HourLogHistoryMonthsScreen(
                    logs: controller.logs,
                  ),
                ),
              );
            },
            icon: Text(
              'View All Months',
              style: TextStyle(
                color: AppTheme.primaryAccentColor(context),
                fontSize: 13,
                fontWeight: FontWeight.w600,
              ),
            ),
            label: Icon(
              Icons.arrow_forward_rounded,
              size: 16,
              color: AppTheme.primaryAccentColor(context),
            ),
          ),
        ),
      ],
    );
  }
}

class _PhoneAppUsageSheet extends StatefulWidget {
  const _PhoneAppUsageSheet();

  @override
  State<_PhoneAppUsageSheet> createState() => _PhoneAppUsageSheetState();
}

class _PhoneAppUsageSheetState extends State<_PhoneAppUsageSheet> {
  bool _loading = true;
  bool _hasPermission = false;
  List<AppUsageInfo> _apps = const [];

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    setState(() => _loading = true);
    final granted = await AppUsageService.hasUsagePermission();
    List<AppUsageInfo> apps = const [];
    if (granted) {
      apps = await AppUsageService.getTodayAppUsage();
    }
    if (!mounted) return;
    setState(() {
      _hasPermission = granted;
      _apps = apps;
      _loading = false;
    });
  }

  void _logApp(AppUsageInfo info) {
    Navigator.pop(context);
    final end = info.lastTimeUsed;
    final start = end.subtract(Duration(minutes: info.totalMinutes));
    showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
      builder: (_) => LogHoursSheet(
        initialStartTime: start,
        initialEndTime: end,
        initialLabel: info.appName,
        initialSource: HourLogSource.appUsage,
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final safeBottom = MediaQuery.paddingOf(context).bottom;
    final maxHeight = MediaQuery.sizeOf(context).height * 0.78;

    return ConstrainedBox(
      constraints: BoxConstraints(maxHeight: maxHeight),
      child: Container(
        decoration: BoxDecoration(
          color: AppTheme.background(context).withValues(alpha: 0.96),
          borderRadius: const BorderRadius.vertical(top: Radius.circular(32)),
          border: Border.all(color: AppTheme.borderColor(context)),
        ),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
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
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 24),
              child: Row(
                children: [
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          'Phone App Usage',
                          style: AppTheme.headingMedium.copyWith(fontSize: 20),
                        ),
                        const VGapXs(),
                        Text(
                          'Today\'s usage from Android Usage Stats',
                          style: AppTheme.bodySmall.copyWith(
                            color: AppTheme.textSecondaryColor(context),
                          ),
                        ),
                      ],
                    ),
                  ),
                  IconButton(
                    onPressed: _load,
                    icon: Icon(
                      Icons.refresh_rounded,
                      color: AppTheme.textSecondaryColor(context),
                    ),
                    tooltip: 'Refresh',
                  ),
                  IconButton(
                    onPressed: () => Navigator.pop(context),
                    icon: Icon(
                      Icons.close_rounded,
                      color: AppTheme.textSecondaryColor(context),
                    ),
                    tooltip: 'Close',
                  ),
                ],
              ),
            ),
            const VGapMd(),
            Divider(color: AppTheme.borderColor(context), height: 1, indent: 24, endIndent: 24),
            if (_loading)
              const Padding(
                padding: EdgeInsets.all(36),
                child: Center(child: CircularProgressIndicator()),
              )
            else if (!_hasPermission)
              Padding(
                padding: EdgeInsets.fromLTRB(24, 24, 24, safeBottom + 24),
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Icon(
                      Icons.admin_panel_settings_outlined,
                      size: 40,
                      color: AppTheme.secondaryColor,
                    ),
                    const VGapMd(),
                    Text(
                      'Usage Access Needed',
                      style: AppTheme.headingSmall,
                    ),
                    const VGapXs(),
                    Text(
                      'Allow Usage Access in Android Settings so LOG can read today\'s app usage hours.',
                      textAlign: TextAlign.center,
                      style: AppTheme.bodySmall.copyWith(
                        color: AppTheme.textSecondaryColor(context),
                      ),
                    ),
                    const VGapLg(),
                    ElevatedButton.icon(
                      onPressed: () async {
                        await AppUsageService.openUsageSettings();
                      },
                      style: ElevatedButton.styleFrom(
                        backgroundColor: AppTheme.primaryColor,
                        foregroundColor: Colors.white,
                      ),
                      icon: const Icon(Icons.settings_rounded, size: 18),
                      label: const Text('Grant Usage Access'),
                    ),
                  ],
                ),
              )
            else if (_apps.isEmpty)
              Padding(
                padding: EdgeInsets.fromLTRB(24, 24, 24, safeBottom + 24),
                child: Center(
                  child: Text(
                    'No app usage recorded for today yet.',
                    style: AppTheme.bodySmall.copyWith(
                      color: AppTheme.textSecondaryColor(context),
                    ),
                  ),
                ),
              )
            else
              Flexible(
                child: ListView.separated(
                  shrinkWrap: true,
                  physics: const BouncingScrollPhysics(),
                  padding: EdgeInsets.fromLTRB(20, 12, 20, safeBottom + 24),
                  itemCount: _apps.length,
                  separatorBuilder: (_, __) => const VGapSm(),
                  itemBuilder: (context, index) {
                    final info = _apps[index];
                    return InkWell(
                      onTap: () => _logApp(info),
                      borderRadius: BorderRadius.circular(AppTheme.defaultBorderRadius),
                      child: Container(
                        padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
                        decoration: BoxDecoration(
                          color: AppTheme.surface(context),
                          borderRadius: BorderRadius.circular(AppTheme.defaultBorderRadius),
                          border: Border.all(color: AppTheme.borderColor(context)),
                        ),
                        child: Row(
                          children: [
                            Container(
                              width: 34,
                              height: 34,
                              decoration: BoxDecoration(
                                color: AppTheme.secondaryColor.withValues(alpha: 0.14),
                                borderRadius: BorderRadius.circular(10),
                              ),
                              child: Icon(
                                Icons.smartphone_rounded,
                                color: AppTheme.secondaryColor,
                                size: 18,
                              ),
                            ),
                            const HGapMd(),
                            Expanded(
                              child: Text(
                                info.appName,
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                                style: AppTheme.bodyMedium.copyWith(
                                  fontWeight: FontWeight.w600,
                                  color: AppTheme.textPrimaryColor(context),
                                ),
                              ),
                            ),
                            const HGapSm(),
                            Text(
                              _formatCompactMinutes(info.totalMinutes),
                              style: AppTheme.bodySmall.copyWith(
                                color: AppTheme.secondaryColor,
                                fontWeight: FontWeight.w700,
                              ),
                            ),
                            const HGapXs(),
                            Icon(
                              Icons.add_circle_outline_rounded,
                              size: 18,
                              color: AppTheme.primaryAccentColor(context),
                            ),
                          ],
                        ),
                      ),
                    );
                  },
                ),
              ),
          ],
        ),
      ),
    );
  }
}
