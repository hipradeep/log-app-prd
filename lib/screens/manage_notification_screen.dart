import 'package:flutter/material.dart';
import 'package:permission_handler/permission_handler.dart';
import '../theme/app_theme.dart';
import '../widgets/full_screen_page.dart';
import '../widgets/app_spacers.dart';
import '../services/notification_service.dart';

class ManageNotificationScreen extends StatefulWidget {
  const ManageNotificationScreen({super.key});

  @override
  State<ManageNotificationScreen> createState() => _ManageNotificationScreenState();
}

class _ManageNotificationScreenState extends State<ManageNotificationScreen>
    with WidgetsBindingObserver {
  bool _enabled = false;
  bool _isLoading = true;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    _refresh();
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    super.dispose();
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.resumed) _refresh();
  }

  Future<void> _refresh() async {
    final enabled = await NotificationService.areNotificationsEnabled();
    if (mounted) {
      setState(() {
        _enabled = enabled;
        _isLoading = false;
      });
    }
  }

  Future<void> _toggleAppNotifications(bool value) async {
    if (value) {
      final status = await Permission.notification.request();
      if (!status.isGranted && status.isPermanentlyDenied) {
        await openAppSettings();
      }
    } else {
      // An app cannot revoke its own notification permission.
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('Turn off LOG notifications in system settings.')),
        );
      }
      await openAppSettings();
    }
    await _refresh();
  }

  @override
  Widget build(BuildContext context) {
    return FullScreenPage(
      title: 'Manage Notification',
      showBackButton: true,
      isScrollable: true,
      children: [
        const VGapMd(),
        _buildNotificationSection(context),
        const VGapXxl(),
      ],
    );
  }

  Widget _buildNotificationSection(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Padding(
          padding: const EdgeInsets.only(left: 4, bottom: 8),
          child: Text(
            'NOTIFICATIONS',
            style: TextStyle(
              color: AppTheme.textSecondaryColor(context).withValues(alpha: 0.8),
              fontSize: 11,
              fontWeight: FontWeight.bold,
              letterSpacing: 1.0,
            ),
          ),
        ),
        Container(
          width: double.infinity,
          decoration: BoxDecoration(
            color: AppTheme.surface(context).withValues(alpha: 0.4),
            borderRadius: BorderRadius.circular(16),
            border: Border.all(
              color: AppTheme.borderColor(context),
              width: 1,
            ),
          ),
          child: Column(
            children: [
              _SwitchItem(
                icon: Icons.notifications_active_outlined,
                iconBgColor: AppTheme.primaryColor,
                title: 'App Notifications',
                subtitle: 'Allow LOG to show reminders and alerts',
                value: _enabled,
                onChanged: _isLoading ? null : _toggleAppNotifications,
              ),
              const _Divider(),
              _MenuItem(
                icon: Icons.alarm_rounded,
                iconBgColor: AppTheme.warningColor,
                title: 'Exact Reminder Timing',
                subtitle: 'Allow reminders to fire at the exact scheduled minute',
                onTap: () async {
                  final granted = await NotificationService.requestExactAlarmsPermission();
                  if (!context.mounted) return;
                  ScaffoldMessenger.of(context).showSnackBar(
                    SnackBar(
                      content: Text(
                        granted
                            ? 'Exact reminders allowed.'
                            : 'Exact reminders not allowed - reminders may arrive late.',
                      ),
                      backgroundColor: granted ? AppTheme.successColor : AppTheme.warningColor,
                    ),
                  );
                },
              ),
              const _Divider(),
              _MenuItem(
                icon: Icons.settings_outlined,
                iconBgColor: AppTheme.secondaryColor,
                title: 'System Settings',
                subtitle: 'Manage notification channels, sounds and importance',
                onTap: openAppSettings,
              ),
              const _Divider(),
              _MenuItem(
                icon: Icons.notifications_active_rounded,
                iconBgColor: AppTheme.secondaryColor,
                title: 'Trigger Test Notification',
                subtitle: 'Test banner notifications immediately (instant trigger)',
                onTap: () async {
                  await NotificationService.showInstantNotification(
                    id: 9999,
                    title: 'Test Notification 🔔',
                    body: 'If you see this, your reminders are working perfectly!',
                  );
                  if (!context.mounted) return;
                  ScaffoldMessenger.of(context).showSnackBar(
                    const SnackBar(
                      content: Text('Test notification triggered instantly!'),
                      backgroundColor: AppTheme.successColor,
                    ),
                  );
                },
              ),
              const _Divider(),
              _MenuItem(
                icon: Icons.timer_rounded,
                iconBgColor: AppTheme.primaryColor,
                title: 'Test Scheduled Notification (10s)',
                subtitle: 'Schedule a test notification to trigger in 10 seconds',
                onTap: () async {
                  final triggerTime = DateTime.now().add(const Duration(seconds: 10));
                  await NotificationService.scheduleOneShotNotification(
                    id: 889,
                    title: 'Scheduled Test ⏰',
                    body: 'If you see this, scheduled alarms are working!',
                    dateTime: triggerTime,
                  );
                  if (!context.mounted) return;
                  ScaffoldMessenger.of(context).showSnackBar(
                    const SnackBar(
                      content: Text('Test notification scheduled for 10 seconds from now!'),
                      backgroundColor: AppTheme.successColor,
                    ),
                  );
                },
              ),
              const _Divider(),
              _MenuItem(
                icon: Icons.av_timer_rounded,
                iconBgColor: AppTheme.warningColor,
                title: 'Test Running Timer Notification',
                subtitle: 'Show the ongoing focus timer with a live 5-minute countdown',
                onTap: () async {
                  await NotificationService.showSessionTimerNotification(
                    title: 'Focusing: Test Activity',
                    subtitle: 'Session is running in the background.',
                    remainingSeconds: 300,
                  );
                  if (!context.mounted) return;
                  ScaffoldMessenger.of(context).showSnackBar(
                    const SnackBar(
                      content: Text('Running timer notification shown - try pause/play!'),
                      backgroundColor: AppTheme.successColor,
                    ),
                  );
                },
              ),
              const _Divider(),
              _MenuItem(
                icon: Icons.timer_off_rounded,
                iconBgColor: AppTheme.errorColor,
                title: 'Dismiss Timer Notification',
                subtitle: 'Remove the ongoing timer notification',
                onTap: () async {
                  await NotificationService.dismissSessionTimerNotification();
                  if (!context.mounted) return;
                  ScaffoldMessenger.of(context).showSnackBar(
                    const SnackBar(
                      content: Text('Timer notification dismissed.'),
                      backgroundColor: AppTheme.successColor,
                    ),
                  );
                },
              ),
            ],
          ),
        ),
      ],
    );
  }
}

class _MenuItem extends StatelessWidget {
  final IconData icon;
  final Color iconBgColor;
  final String title;
  final String subtitle;
  final VoidCallback onTap;

  const _MenuItem({
    required this.icon,
    required this.iconBgColor,
    required this.title,
    required this.subtitle,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    return InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(16),
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 14),
        child: Row(
          children: [
            Container(
              padding: const EdgeInsets.all(10),
              decoration: BoxDecoration(
                color: iconBgColor.withValues(alpha: 0.12),
                shape: BoxShape.circle,
              ),
              child: Icon(icon, color: iconBgColor.withValues(alpha: 0.8), size: 20),
            ),
            const HGapMd(),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    title,
                    style: AppTheme.bodyLarge.copyWith(fontWeight: FontWeight.bold, fontSize: 14),
                  ),
                  const VGapXs(),
                  Text(
                    subtitle,
                    style: AppTheme.bodySmall.copyWith(fontSize: 11),
                  ),
                ],
              ),
            ),
            Icon(
              Icons.arrow_forward_ios_rounded,
              color: AppTheme.textSecondaryColor(context),
              size: 14,
            ),
          ],
        ),
      ),
    );
  }
}

class _SwitchItem extends StatelessWidget {
  final IconData icon;
  final Color iconBgColor;
  final String title;
  final String subtitle;
  final bool value;
  final ValueChanged<bool>? onChanged;

  const _SwitchItem({
    required this.icon,
    required this.iconBgColor,
    required this.title,
    required this.subtitle,
    required this.value,
    required this.onChanged,
  });

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 14),
      child: Row(
        children: [
          Container(
            padding: const EdgeInsets.all(10),
            decoration: BoxDecoration(
              color: iconBgColor.withValues(alpha: 0.12),
              shape: BoxShape.circle,
            ),
            child: Icon(icon, color: iconBgColor.withValues(alpha: 0.8), size: 20),
          ),
          const HGapMd(),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  title,
                  style: AppTheme.bodyLarge.copyWith(fontWeight: FontWeight.bold, fontSize: 14),
                ),
                const VGapXs(),
                Text(
                  subtitle,
                  style: AppTheme.bodySmall.copyWith(fontSize: 11),
                ),
              ],
            ),
          ),
          Switch(
            value: value,
            activeThumbColor: AppTheme.primaryColor,
            activeTrackColor: AppTheme.primaryColor.withValues(alpha: 0.4),
            inactiveThumbColor: AppTheme.switchInactiveThumbColor(context),
            inactiveTrackColor: AppTheme.switchInactiveTrackColor(context),
            onChanged: onChanged,
          ),
        ],
      ),
    );
  }
}

class _Divider extends StatelessWidget {
  const _Divider();

  @override
  Widget build(BuildContext context) {
    return Divider(height: 1, color: AppTheme.borderColor(context));
  }
}
