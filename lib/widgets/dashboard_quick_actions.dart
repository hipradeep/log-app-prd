import 'dart:async';
import 'dart:math';
import 'package:flutter/material.dart';
import '../models/budget.dart';
import '../models/water_log_entry.dart';
import '../models/fasting_entry.dart';
import '../models/hour_log_entry.dart';
import '../theme/app_theme.dart';
import '../screens/activity_grid_screen.dart';
import '../screens/day_planner_screen.dart';
import '../screens/fasting_screen.dart';
import '../screens/hour_log_screen.dart';
import '../screens/manage_budget_screen.dart';
import '../screens/water_log_screen.dart';
import '../services/budget_service.dart';
import '../services/cache_service.dart';
import '../services/fasting_service.dart';
import '../services/hour_log_service.dart';
import '../services/pomodoro_history_service.dart';
import '../services/service_locator.dart';
import '../services/water_service.dart';
import '../services/home_widget_service.dart';
import 'app_spacers.dart';
import 'log_hours_sheet.dart';

class DashboardQuickActions extends StatefulWidget {
  final VoidCallback onFocus;
  final VoidCallback onWater;
  final VoidCallback onNewJournal;
  final VoidCallback onAddTransaction;
  final int dayPlannerCompleted;
  final int dayPlannerTotal;

  const DashboardQuickActions({
    super.key,
    required this.onFocus,
    required this.onWater,
    required this.onNewJournal,
    required this.onAddTransaction,
    this.dayPlannerCompleted = 0,
    this.dayPlannerTotal = 0,
  });

  @override
  State<DashboardQuickActions> createState() => _DashboardQuickActionsState();
}

class _DashboardQuickActionsState extends State<DashboardQuickActions> {
  final CacheService _cacheService = CacheService();
  final BudgetService _budgetService = BudgetService();
  List<String>? _enabledActions;
  StreamSubscription<List<String>>? _subscription;
  StreamSubscription<List<Transaction>>? _transactionSubscription;
  StreamSubscription<List<WaterLogEntry>>? _waterLogsSubscription;
  StreamSubscription<WaterSettings>? _waterSettingsSubscription;
  StreamSubscription<List<FastingEntry>>? _fastingSubscription;
  StreamSubscription<List<PomodoroSessionRecord>>? _focusSessionsSubscription;
  StreamSubscription<List<HourLogEntry>>? _hourLogsSubscription;
  Timer? _dataFlipTimer;
  String? _dataFlashAction;
  final Random _random = Random();
  double? _todayExpense;
  double? _waterTodayMl;
  double _waterGoal = 2000;
  FastingEntry? _activeFast;
  int? _focusTodayMinutes;
  int? _hourLogTodayMinutes;

  @override
  void initState() {
    super.initState();
    _loadActions();
    _subscription = _cacheService.quickActionsStream.listen((actions) {
      if (mounted) {
        setState(() {
          _enabledActions = actions;
        });
      }
    });
    _transactionSubscription = _budgetService.getTransactionsStream().listen(
          _onTransactions,
          onError: (_) {},
        );
    final waterService = getIt<WaterService>();
    _waterLogsSubscription = waterService.getWaterLogsStream().listen(
      _onWaterLogs,
      onError: (_) {},
    );
    _waterSettingsSubscription = waterService.getWaterSettingsStream().listen(
      (settings) {
        if (mounted) {
          setState(() {
            _waterGoal = settings.dailyGoal;
          });
          if (_waterTodayMl != null) {
            HomeWidgetService.updateWaterLog(
              todayMl: _waterTodayMl!.round(),
              dailyGoalMl: _waterGoal.round(),
            );
          }
        }
      },
      onError: (_) {},
    );
    final now = DateTime.now();
    _fastingSubscription = getIt<FastingService>().getFastingLogsStream().listen(
      (logs) {
        if (!mounted) return;
        FastingEntry? active;
        for (final entry in logs) {
          if (entry.isActive) {
            active = entry;
            break;
          }
        }
        setState(() => _activeFast = active);
      },
      onError: (_) {},
    );
    _focusSessionsSubscription = PomodoroHistoryService.watchSessionsSince(
      DateTime(now.year, now.month, now.day),
    ).listen(
      _onFocusSessions,
      onError: (_) {},
    );
    _hourLogsSubscription = getIt<HourLogService>().getHourLogsStream().listen(
          _onHourLogs,
          onError: (_) {},
        );
    _dataFlipTimer = Timer.periodic(const Duration(milliseconds: 1500), (_) {
      if (!mounted) return;
      setState(() {
        // Icons stay visible by default; one action shows its data for 1.5s.
        if (_dataFlashAction != null) {
          _dataFlashAction = null;
          return;
        }
        final dataActions = (_enabledActions ?? []).where(_dataActions.contains).toList();
        if (dataActions.isEmpty) return;
        if (dataActions.length == 1) {
          _dataFlashAction = dataActions.first;
          return;
        }
        _dataFlashAction = dataActions[_random.nextInt(dataActions.length)];
      });
    });
  }

  static const List<String> _dataActions = [
    'Focus 25m',
    'Water 250ml',
    'Fasting',
    'Hour Log',
    'Add transaction',
    'Priority planner',
  ];

  void _onWaterLogs(List<WaterLogEntry> logs) {
    final now = DateTime.now();
    double total = 0;
    for (final log in logs) {
      if (log.timestamp.year == now.year &&
          log.timestamp.month == now.month &&
          log.timestamp.day == now.day) {
        total += log.amount;
      }
    }
    if (mounted) {
      setState(() {
        _waterTodayMl = total;
      });
      HomeWidgetService.updateWaterLog(
        todayMl: total.round(),
        dailyGoalMl: _waterGoal.round(),
      );
    }
  }

  String _formatWater(double ml) {
    if (ml >= 1000) {
      return '${(ml / 1000).toStringAsFixed(1)}L';
    }
    return '${ml.toStringAsFixed(0)}ml';
  }

  void _onFocusSessions(List<PomodoroSessionRecord> sessions) {
    final now = DateTime.now();
    int total = 0;
    for (final session in sessions) {
      if (session.status != 'completed') continue;
      final date = session.completedAt ?? session.startedAt;
      if (date == null) continue;
      if (date.year == now.year && date.month == now.month && date.day == now.day) {
        total += session.durationMinutes;
      }
    }
    if (mounted) {
      setState(() {
        _focusTodayMinutes = total;
      });
    }
  }

  String _formatFocus(int minutes) => '${minutes}m';

  void _onHourLogs(List<HourLogEntry> logs) {
    final now = DateTime.now();
    int total = 0;
    for (final log in logs) {
      final date = log.endTime;
      if (date.year == now.year && date.month == now.month && date.day == now.day) {
        total += log.durationMinutes;
      }
    }
    if (mounted) {
      setState(() {
        _hourLogTodayMinutes = total;
      });
    }
  }

  String _formatHours(int minutes) {
    if (minutes < 60) return '${minutes}m';
    final h = minutes ~/ 60;
    final m = minutes % 60;
    return m == 0 ? '${h}h' : '${h}h${m}m';
  }

  void _onTransactions(List<Transaction> transactions) {
    final now = DateTime.now();
    double total = 0;
    for (final tx in transactions) {
      if (!tx.isValidated || tx.amount <= 0) continue;
      final date = tx.expenseDate;
      if (date.year == now.year && date.month == now.month && date.day == now.day) {
        total += tx.amount;
      }
    }
    if (mounted) {
      setState(() {
        _todayExpense = total;
      });
    }
  }

  String _formatAmount(double amount) {
    if (amount >= 1000000) {
      final value = amount / 1000000;
      final formatted = value % 1 == 0 ? value.toStringAsFixed(0) : value.toStringAsFixed(1);
      return '₹${formatted}M';
    } else if (amount >= 1000) {
      final value = amount / 1000;
      final formatted = value % 1 == 0 ? value.toStringAsFixed(0) : value.toStringAsFixed(1);
      return '₹${formatted}k';
    }
    return '₹${amount.toStringAsFixed(0)}';
  }

  Future<void> _loadActions() async {
    final actions = await _cacheService.getQuickActions();
    if (mounted) {
      setState(() {
        _enabledActions = actions;
      });
    }
  }

  @override
  void dispose() {
    _subscription?.cancel();
    _transactionSubscription?.cancel();
    _waterLogsSubscription?.cancel();
    _waterSettingsSubscription?.cancel();
    _fastingSubscription?.cancel();
    _focusSessionsSubscription?.cancel();
    _hourLogsSubscription?.cancel();
    _dataFlipTimer?.cancel();
    super.dispose();
  }

  Widget _buildActionButton({
    required BuildContext context,
    required String title,
    required String emoji,
    required String label,
    required Color accentColor,
    required VoidCallback onTap,
    VoidCallback? onLongPress,
    String? valueText,
    double? progress,
  }) {
    return Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        SizedBox(
          width: 58,
          height: 58,
          child: Stack(
            alignment: Alignment.center,
            children: [
              Container(
                width: 58,
                height: 58,
                decoration: BoxDecoration(
                  color: accentColor.withValues(alpha: 0.12),
                  borderRadius: BorderRadius.circular(18),
                  border: Border.all(
                    color: accentColor.withValues(alpha: 0.22),
                    width: 1.0,
                  ),
                  boxShadow: [
                    BoxShadow(
                      color: accentColor.withValues(alpha: 0.04),
                      blurRadius: 6,
                      offset: const Offset(0, 3),
                    ),
                  ],
                ),
                child: ClipRRect(
                  borderRadius: BorderRadius.circular(18),
                  child: Material(
                    color: Colors.transparent,
                    child: InkWell(
                      onTap: onTap,
                      onLongPress: onLongPress,
                      splashColor: accentColor.withValues(alpha: 0.18),
                      highlightColor: accentColor.withValues(alpha: 0.08),
                      child: Center(
                        child: AnimatedSwitcher(
                          duration: const Duration(milliseconds: 600),
                          switchInCurve: Curves.easeInOutCubic,
                          switchOutCurve: Curves.easeInOutCubic,
                          transitionBuilder: (child, animation) {
                            return FadeTransition(
                              opacity: animation,
                              child: ScaleTransition(scale: animation, child: child),
                            );
                          },
                          child: valueText != null
                              ? Padding(
                                  key: ValueKey('value_$valueText'),
                                  padding: const EdgeInsets.symmetric(horizontal: 5),
                                  child: FittedBox(
                                    fit: BoxFit.scaleDown,
                                    child: Text(
                                      valueText,
                                      maxLines: 1,
                                      style: TextStyle(
                                        fontSize: 17,
                                        fontWeight: FontWeight.w800,
                                        letterSpacing: -0.4,
                                        color: accentColor,
                                      ),
                                    ),
                                  ),
                                )
                              : Text(
                                  emoji,
                                  key: ValueKey('emoji_$emoji'),
                                  style: const TextStyle(fontSize: 24),
                                ),
                        ),
                      ),
                    ),
                  ),
                ),
              ),
              if (progress != null)
                Positioned.fill(
                  child: IgnorePointer(
                    child: TweenAnimationBuilder<double>(
                      tween: Tween<double>(begin: 0, end: progress),
                      duration: const Duration(milliseconds: 600),
                      curve: Curves.easeOutCubic,
                      builder: (context, value, _) {
                        return CustomPaint(
                          painter: _RoundedProgressPainter(
                            progress: value,
                            color: accentColor,
                            trackColor: accentColor.withValues(alpha: 0.15),
                            radius: 17,
                          ),
                        );
                      },
                    ),
                  ),
                ),
            ],
          ),
        ),
        const VGapSm(),
        Text(
          label,
          style: AppTheme.bodySmall.copyWith(
            fontSize: 11,
            fontWeight: FontWeight.bold,
            color: AppTheme.textSecondaryColor(context).withValues(alpha: 0.8),
          ),
        ),
      ],
    );
  }

  Widget? _getActionBtn(BuildContext context, String action, {bool showData = false}) {
    if (action == 'Focus 25m') {
      final focusMinutes = _focusTodayMinutes;
      return _buildActionButton(
        context: context,
        title: 'Focus 25m',
        emoji: '🎯',
        label: 'Focus',
        accentColor: AppTheme.primaryColor,
        valueText: focusMinutes != null && showData ? _formatFocus(focusMinutes) : null,
        onTap: widget.onFocus,
      );

    } else if (action == 'Water 250ml') {
      final waterMl = _waterTodayMl;
      return _buildActionButton(
        context: context,
        title: 'Water 250ml',
        emoji: '💧',
        label: 'Water',
        accentColor: AppTheme.secondaryColor,
        valueText: waterMl != null && showData ? _formatWater(waterMl) : null,
        progress: waterMl != null && _waterGoal > 0
            ? (waterMl / _waterGoal).clamp(0.0, 1.0)
            : null,
        onTap: widget.onWater,
        onLongPress: () => _pushScreen(context, const WaterLogScreen()),
      );
    } else if (action == 'Fasting') {
      final active = _activeFast;
      final String? valueText;
      final double? progress;
      if (active != null && showData) {
        final elapsed = active.elapsed;
        valueText = '${elapsed.inHours}h ${(elapsed.inMinutes % 60).toString().padLeft(2, '0')}m';
        progress = active.goalHours > 0
            ? (active.durationHours / active.goalHours).clamp(0.0, 1.0)
            : null;
      } else {
        valueText = null;
        progress = active != null && active.goalHours > 0
            ? (active.durationHours / active.goalHours).clamp(0.0, 1.0)
            : null;
      }
      return _buildActionButton(
        context: context,
        title: 'Fasting',
        emoji: '⏱️',
        label: 'Fasting',
        accentColor: AppTheme.warningColor,
        valueText: valueText,
        progress: progress,
        onTap: () => _pushScreen(context, const FastingScreen()),
      );
    } else if (action == 'Hour Log') {
      final int minutes =
          (_hourLogTodayMinutes ?? 0) + (_focusTodayMinutes ?? 0);
      final bool hasData =
          _hourLogTodayMinutes != null || _focusTodayMinutes != null;
      return _buildActionButton(
        context: context,
        title: 'Hour Log',
        emoji: '⏰',
        label: 'Hours',
        accentColor: AppTheme.secondaryColor,
        valueText: hasData && showData ? _formatHours(minutes) : null,
        progress: minutes > 0
            ? (minutes / (8 * 60)).clamp(0.0, 1.0)
            : null,
        onTap: () {
          showModalBottomSheet(
            context: context,
            isScrollControlled: true,
            backgroundColor: Colors.transparent,
            builder: (_) => const LogHoursSheet(defaultCustom: true),
          );
        },
        onLongPress: () => _pushScreen(context, const HourLogScreen()),
      );
    } else if (action == 'New Journal' || action == 'New note') {
      return _buildActionButton(
        context: context,
        title: 'New Journal',
        emoji: '📝',
        label: 'Journal',
        accentColor: AppTheme.primaryAccentColor(context),
        onTap: widget.onNewJournal,
      );
    } else if (action == 'Add transaction') {
      final todayExpense = _todayExpense;
      return _buildActionButton(
        context: context,
        title: 'Add transaction',
        emoji: '💵',
        label: 'Expense',
        accentColor: AppTheme.successColor,
        valueText: todayExpense != null && showData ? _formatAmount(todayExpense) : null,
        onTap: widget.onAddTransaction,
        onLongPress: () => _pushScreen(context, const ManageBudgetScreen()),
      );
    } else if (action == 'Day planner') {
      return _buildActionButton(
        context: context,
        title: 'Day planner',
        emoji: '📅',
        label: 'Activity Grid',
        accentColor: Colors.orange,
        onTap: () => _pushScreen(context, const ActivityGridScreen()),
      );
    } else if (action == 'Priority planner') {
      final total = widget.dayPlannerTotal;
      final done = widget.dayPlannerCompleted;
      return _buildActionButton(
        context: context,
        title: 'Priority planner',
        emoji: '📋',
        label: 'Day Planner',
        accentColor: AppTheme.primaryColor,
        valueText: total > 0 && showData ? '$done/$total' : null,
        progress: total > 0 ? (done / total).clamp(0.0, 1.0) : null,
        onTap: () => _pushScreen(context, const DayPlannerScreen()),
      );
    }
    return null;
  }

  void _pushScreen(BuildContext context, Widget screen) {
    Navigator.push(
      context,
      PageRouteBuilder(
        transitionDuration: const Duration(milliseconds: 260),
        reverseTransitionDuration: const Duration(milliseconds: 220),
        pageBuilder: (_, _, _) => screen,
        transitionsBuilder: (_, animation, _, child) {
          final curved = CurvedAnimation(
            parent: animation,
            curve: Curves.easeOutCubic,
            reverseCurve: Curves.easeInCubic,
          );
          return FadeTransition(
            opacity: curved,
            child: SlideTransition(
              position: Tween<Offset>(
                begin: const Offset(0, 0.06),
                end: Offset.zero,
              ).animate(curved),
              child: ScaleTransition(
                scale: Tween<double>(begin: 0.94, end: 1.0).animate(curved),
                child: child,
              ),
            ),
          );
        },
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final enabledActions = _enabledActions;
    if (enabledActions == null || enabledActions.isEmpty) {
      return const SizedBox.shrink();
    }

    final List<Widget> actionButtons = [];
    for (var action in enabledActions) {
      final btn = _getActionBtn(
        context,
        action,
        showData: action == _dataFlashAction,
      );
      if (btn != null) {
        actionButtons.add(btn);
      }
    }

    final List<Widget> rows = [];
    for (int i = 0; i < actionButtons.length; i += 4) {
      final List<Widget> rowItems = [];
      for (int j = 0; j < 4; j++) {
        if (i + j < actionButtons.length) {
          rowItems.add(Expanded(child: actionButtons[i + j]));
        } else {
          rowItems.add(const Expanded(child: SizedBox.shrink()));
        }
      }
      rows.add(Row(
        mainAxisAlignment: MainAxisAlignment.spaceEvenly,
        children: rowItems,
      ));
      if (i + 4 < actionButtons.length) {
        rows.add(const VGapSm());
      }
    }

    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 6),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            'Quick Actions'.toUpperCase(),
            style: AppTheme.bodySmall.copyWith(
              color: AppTheme.primaryAccentColor(context),
              fontWeight: FontWeight.bold,
              letterSpacing: 1.5,
            ),
          ),
          const VGapSm(),
          ...rows,
        ],
      ),
    );
  }
}

class _RoundedProgressPainter extends CustomPainter {
  final double progress;
  final Color color;
  final Color trackColor;
  final double radius;

  const _RoundedProgressPainter({
    required this.progress,
    required this.color,
    required this.trackColor,
    this.radius = 20,
  });

  final double strokeWidth = 2.5;

  @override
  void paint(Canvas canvas, Size size) {
    final rect = (Offset.zero & size).deflate(strokeWidth / 2);
    final rrect = RRect.fromRectAndRadius(rect, Radius.circular(radius));

    final trackPaint = Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = strokeWidth
      ..color = trackColor;
    canvas.drawRRect(rrect, trackPaint);

    final clamped = progress.clamp(0.0, 1.0);
    if (clamped <= 0) return;

    final path = Path()..addRRect(rrect);
    final metric = path.computeMetrics().first;
    final progressPath = metric.extractPath(0, metric.length * clamped);

    final progressPaint = Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = strokeWidth
      ..strokeCap = StrokeCap.round
      ..color = color;
    canvas.drawPath(progressPath, progressPaint);
  }

  @override
  bool shouldRepaint(covariant _RoundedProgressPainter oldDelegate) {
    return oldDelegate.progress != progress ||
        oldDelegate.color != color ||
        oldDelegate.trackColor != trackColor;
  }
}
