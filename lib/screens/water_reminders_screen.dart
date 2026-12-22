import 'package:flutter/material.dart';
import 'package:intl/intl.dart';
import '../controllers/water_log_controller.dart';
import '../models/water_log_entry.dart';
import '../services/notification_service.dart';
import '../theme/app_theme.dart';
import '../widgets/app_spacers.dart';
import '../widgets/full_screen_page.dart';

class WaterRemindersScreen extends StatelessWidget {
  final WaterLogController controller;

  const WaterRemindersScreen({
    super.key,
    required this.controller,
  });

  Future<void> _selectReminderTime(BuildContext context) async {
    final picked = await showTimePicker(
      context: context,
      initialTime: TimeOfDay.now(),
    );
    if (picked != null) {
      final now = DateTime.now();
      final dt = DateTime(now.year, now.month, now.day, picked.hour, picked.minute);
      final formattedTime = DateFormat.jm().format(dt);
      controller.addReminderTime(formattedTime);
    }
  }

  List<String> _computeCustomTimes(WaterSettings settings) {
    final generatedIntervalTimes = <String>[];
    if (settings.hourlyInterval > 0) {
      for (int hour = 8; hour <= 20; hour += 1) {
        final now = DateTime.now();
        final dt = DateTime(now.year, now.month, now.day, hour, 0);
        generatedIntervalTimes.add(DateFormat('hh:mm a').format(dt));
      }
    }

    String normalize(String t) {
      try {
        final parsed = NotificationService.parseTimeString(t);
        return DateFormat('hh:mm a').format(parsed);
      } catch (_) {
        return t;
      }
    }

    return settings.reminderTimes
        .where((time) => !generatedIntervalTimes.contains(normalize(time)))
        .toList();
  }

  @override
  Widget build(BuildContext context) {
    return AnimatedBuilder(
      animation: controller,
      builder: (context, _) {
        final settings = controller.settings;
        final displayTimes = _computeCustomTimes(settings);

        return FullScreenPage(
          title: 'Water Reminders',
          showBackButton: true,
          padding: const EdgeInsets.symmetric(horizontal: 20),
          children: [
            const VGapSm(),
            _CompactReminderCard(
              child: Row(
                children: [
                  Container(
                    width: 34,
                    height: 34,
                    decoration: BoxDecoration(
                      color: AppTheme.primaryColor.withValues(alpha: 0.12),
                      borderRadius: BorderRadius.circular(10),
                    ),
                    child: Icon(
                      Icons.notifications_active_outlined,
                      color: AppTheme.primaryColor,
                      size: 18,
                    ),
                  ),
                  const HGapMd(),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Text(
                          'Drink Water Alerts',
                          style: AppTheme.bodyMedium.copyWith(
                            fontWeight: FontWeight.w600,
                            color: AppTheme.textPrimaryColor(context),
                          ),
                        ),
                        Text(
                          'Receive reminders during the day',
                          style: AppTheme.bodySmall.copyWith(
                            color: AppTheme.textSecondaryColor(context),
                            fontSize: 11.5,
                          ),
                        ),
                      ],
                    ),
                  ),
                  const HGapSm(),
                  Switch(
                    value: settings.notificationsEnabled,
                    activeThumbColor: AppTheme.primaryAccentColor(context),
                    onChanged: controller.toggleNotifications,
                  ),
                ],
              ),
            ),
            if (settings.notificationsEnabled) ...[
              const VGapMd(),
              Text(
                'INTERVAL FREQUENCY',
                style: AppTheme.bodySmall.copyWith(
                  fontWeight: FontWeight.w700,
                  letterSpacing: 0.8,
                  fontSize: 11.5,
                  color: AppTheme.textSecondaryColor(context),
                ),
              ),
              const VGapXs(),
              Row(
                children: [
                  Expanded(
                    child: _IntervalChip(
                      label: 'Every 1h',
                      isSelected: settings.hourlyInterval == 1,
                      onTap: () => controller.updateHourlyInterval(
                        settings.hourlyInterval == 1 ? 0 : 1,
                      ),
                    ),
                  ),
                  const HGapSm(),
                  Expanded(
                    child: _IntervalChip(
                      label: 'Every 2h',
                      isSelected: settings.hourlyInterval == 2,
                      onTap: () => controller.updateHourlyInterval(
                        settings.hourlyInterval == 2 ? 0 : 2,
                      ),
                    ),
                  ),
                  const HGapSm(),
                  Expanded(
                    child: _IntervalChip(
                      label: 'Every 3h',
                      isSelected: settings.hourlyInterval == 3,
                      onTap: () => controller.updateHourlyInterval(
                        settings.hourlyInterval == 3 ? 0 : 3,
                      ),
                    ),
                  ),
                ],
              ),
              if (settings.hourlyInterval > 0) ...[
                const VGapSm(),
                _CompactReminderCard(
                  child: Row(
                    children: [
                      Icon(
                        Icons.info_outline_rounded,
                        color: AppTheme.primaryColor,
                        size: 18,
                      ),
                      const HGapSm(),
                      Expanded(
                        child: Text(
                          'Auto-alerts every ${settings.hourlyInterval}h between 8:00 AM and 8:00 PM.',
                          style: AppTheme.bodySmall.copyWith(
                            color: AppTheme.textSecondaryColor(context),
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
              ],
              const VGapMd(),
              Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  Text(
                    'CUSTOM ALERT TIMES',
                    style: AppTheme.bodySmall.copyWith(
                      fontWeight: FontWeight.w700,
                      letterSpacing: 0.8,
                      fontSize: 11.5,
                      color: AppTheme.textSecondaryColor(context),
                    ),
                  ),
                  TextButton.icon(
                    onPressed: () => _selectReminderTime(context),
                    icon: const Icon(Icons.add_rounded, size: 16),
                    label: const Text('Add'),
                    style: TextButton.styleFrom(
                      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
                      minimumSize: Size.zero,
                      tapTargetSize: MaterialTapTargetSize.shrinkWrap,
                    ),
                  ),
                ],
              ),
              const VGapXs(),
              if (displayTimes.isEmpty)
                _CompactReminderCard(
                  child: Row(
                    children: [
                      Icon(
                        Icons.alarm_off_rounded,
                        size: 20,
                        color: AppTheme.textSecondaryColor(context),
                      ),
                      const HGapSm(),
                      Expanded(
                        child: Text(
                          'No custom alert times scheduled.',
                          style: AppTheme.bodySmall.copyWith(
                            color: AppTheme.textSecondaryColor(context),
                          ),
                        ),
                      ),
                    ],
                  ),
                )
              else
                ListView.builder(
                  shrinkWrap: true,
                  physics: const NeverScrollableScrollPhysics(),
                  padding: EdgeInsets.zero,
                  itemCount: displayTimes.length,
                  itemBuilder: (context, index) {
                    final time = displayTimes[index];
                    return Padding(
                      padding: const EdgeInsets.only(bottom: 8),
                      child: _CompactReminderCard(
                        child: Row(
                          children: [
                            Container(
                              width: 32,
                              height: 32,
                              decoration: BoxDecoration(
                                color: AppTheme.primaryColor.withValues(alpha: 0.12),
                                borderRadius: BorderRadius.circular(10),
                              ),
                              child: Icon(
                                Icons.access_time_rounded,
                                color: AppTheme.primaryColor,
                                size: 17,
                              ),
                            ),
                            const HGapMd(),
                            Expanded(
                              child: Text(
                                time,
                                style: AppTheme.bodyMedium.copyWith(
                                  fontWeight: FontWeight.w600,
                                  color: AppTheme.textPrimaryColor(context),
                                ),
                              ),
                            ),
                            IconButton(
                              icon: const Icon(
                                Icons.delete_outline_rounded,
                                color: AppTheme.errorColor,
                                size: 18,
                              ),
                              onPressed: () => controller.removeReminderTime(time),
                              padding: EdgeInsets.zero,
                              constraints: const BoxConstraints(),
                            ),
                          ],
                        ),
                      ),
                    );
                  },
                ),
            ] else ...[
              const VGapMd(),
              _CompactReminderCard(
                borderColor: AppTheme.warningColor.withValues(alpha: 0.3),
                child: Row(
                  children: [
                    const Icon(
                      Icons.info_outline_rounded,
                      color: AppTheme.warningColor,
                      size: 18,
                    ),
                    const HGapSm(),
                    Expanded(
                      child: Text(
                        'Reminders are turned off. Toggle the switch above to activate daily alerts.',
                        style: AppTheme.bodySmall.copyWith(
                          color: AppTheme.textSecondaryColor(context),
                        ),
                      ),
                    ),
                  ],
                ),
              ),
            ],
            const VGapXl(),
          ],
        );
      },
    );
  }
}

class _CompactReminderCard extends StatelessWidget {
  final Widget child;
  final Color? borderColor;

  const _CompactReminderCard({
    required this.child,
    this.borderColor,
  });

  @override
  Widget build(BuildContext context) {
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
      decoration: BoxDecoration(
        color: AppTheme.surface(context),
        borderRadius: BorderRadius.circular(AppTheme.defaultBorderRadius),
        border: Border.all(color: borderColor ?? AppTheme.borderColor(context)),
        boxShadow: [
          BoxShadow(
            color: AppTheme.shadowColor(context),
            blurRadius: 6,
            offset: const Offset(0, 2),
          ),
        ],
      ),
      child: child,
    );
  }
}

class _IntervalChip extends StatelessWidget {
  final String label;
  final bool isSelected;
  final VoidCallback onTap;

  const _IntervalChip({
    required this.label,
    required this.isSelected,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    return InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(10),
      child: Container(
        height: 34,
        alignment: Alignment.center,
        decoration: BoxDecoration(
          color: isSelected
              ? AppTheme.primaryColor.withValues(alpha: 0.2)
              : AppTheme.surface(context),
          borderRadius: BorderRadius.circular(10),
          border: Border.all(
            color: isSelected ? AppTheme.primaryColor : AppTheme.borderColor(context),
          ),
        ),
        child: Text(
          label,
          style: TextStyle(
            color: isSelected
                ? AppTheme.primaryColor
                : AppTheme.textPrimaryColor(context),
            fontSize: 12,
            fontWeight: isSelected ? FontWeight.w600 : FontWeight.w500,
          ),
        ),
      ),
    );
  }
}
