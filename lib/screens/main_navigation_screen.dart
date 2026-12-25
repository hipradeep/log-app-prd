import 'dart:async';
import 'dart:ui';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:permission_handler/permission_handler.dart';
import 'package:log/core/core_services.dart';
import '../theme/app_theme.dart';
import '../widgets/app_spacers.dart';
import '../widgets/app_provider.dart';
import '../widgets/edit_profile_sheet.dart';
import '../widgets/cloud_backup_sheet.dart';
import '../services/google_auth_service.dart';
import '../services/service_locator.dart';
import '../controllers/settings_controller.dart';
import '../controllers/theme_controller.dart';
import 'dashboard_screen.dart';
import 'budget_screen.dart';
import 'notes_screen.dart';
import 'manage_notification_screen.dart';
import 'manage_budget_screen.dart';
import 'manage_quick_actions_screen.dart';
import 'track_activities_screen.dart';
import 'log_screen.dart';
import 'water_log_screen.dart';
import 'fasting_screen.dart';
import 'hour_log_screen.dart';
import 'manage_labels_screen.dart';
import 'theme_selection_screen.dart';

class MainNavigationScreen extends StatefulWidget {
  const MainNavigationScreen({super.key});

  @override
  State<MainNavigationScreen> createState() => _MainNavigationScreenState();
}

class _MainNavigationScreenState extends State<MainNavigationScreen> with WidgetsBindingObserver {
  int _currentIndex = 0;
  final Set<int> _initializedTabs = {0};
  final GlobalKey<ScaffoldState> _scaffoldKey = GlobalKey<ScaffoldState>();
  DateTime? _lastBackPressTime;
  late final SettingsController _settingsController;
  StreamSubscription<void>? _cacheResetSub;
  StreamSubscription<dynamic>? _authSub;
  bool _isCheckingPermission = false;

  final List<Widget> _screens = [
    DashboardScreen(),
    const BudgetScreen(),
    const NotesScreen(),
  ];

  final List<_NavItem> _navItems = const [
    _NavItem(
      icon: Icons.home_outlined,
      activeIcon: Icons.home_filled,
      label: 'Home',
    ),
    _NavItem(
      icon: Icons.account_balance_wallet_outlined,
      activeIcon: Icons.account_balance_wallet,
      label: 'Budget',
    ),
    _NavItem(
      icon: Icons.book_outlined,
      activeIcon: Icons.book,
      label: 'Notes',
    ),
  ];

  @override
  void initState() {
    super.initState();
    _settingsController = SettingsController();
    _cacheResetSub = CacheService().onCacheReset.listen((_) {
      if (mounted && _currentIndex != 0) {
        setState(() {
          _currentIndex = 0;
        });
      }
    });
    if (getIt.isRegistered<GoogleAuthService>()) {
      _authSub = getIt<GoogleAuthService>().onCurrentUserChanged.listen((_) {
        if (mounted) setState(() {});
      });
    }
    WidgetsBinding.instance.addObserver(this);
    WidgetsBinding.instance.addPostFrameCallback((_) => _checkNotificationPermission());
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    // Re-check after returning from system settings or a permission reset.
    if (state == AppLifecycleState.resumed) {
      _checkNotificationPermission();
    }
  }

  /// Asks for notification permission on the main page (once per install
  /// until the user grants it or dismisses the prompt).
  Future<void> _checkNotificationPermission() async {
    if (_isCheckingPermission || !mounted) return;
    _isCheckingPermission = true;
    try {
      if (await Permission.notification.isGranted) return;
      if (await CacheService().getPermissionSkipped()) return;
      if (!mounted) return;

      await showDialog<void>(
        context: context,
        builder: (dialogContext) => AlertDialog(
          title: const Text('Enable Notifications'),
          content: const Text(
            'Allow LOG to show reminders for your activities, water intake and focus sessions.',
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(dialogContext),
              child: const Text('Not now'),
            ),
            ElevatedButton(
              onPressed: () async {
                Navigator.pop(dialogContext);
                final status = await Permission.notification.request();
                if (!status.isGranted && status.isPermanentlyDenied) {
                  await openAppSettings();
                }
              },
              child: const Text('Enable'),
            ),
          ],
        ),
      );

      if (!mounted) return;
      if (!await Permission.notification.isGranted) {
        await CacheService().savePermissionSkipped(true);
      }
    } finally {
      _isCheckingPermission = false;
    }
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    _cacheResetSub?.cancel();
    _authSub?.cancel();
    _settingsController.dispose();
    super.dispose();
  }

  void _handlePopInvoked(bool didPop, Object? result) {
    if (didPop) return;

    if (_scaffoldKey.currentState?.isDrawerOpen ?? false) {
      _scaffoldKey.currentState?.closeDrawer();
      return;
    }

    if (_currentIndex != 0) {
      setState(() {
        _currentIndex = 0;
      });
      return;
    }

    final now = DateTime.now();
    if (_lastBackPressTime == null ||
        now.difference(_lastBackPressTime!) > const Duration(seconds: 2)) {
      _lastBackPressTime = now;
      if (!mounted) return;
      ScaffoldMessenger.of(context)
        ..hideCurrentSnackBar()
        ..showSnackBar(
          SnackBar(
            content: const Text('Press back again to exit'),
            duration: const Duration(seconds: 2),
            behavior: SnackBarBehavior.floating,
            shape: RoundedRectangleBorder(
              borderRadius: BorderRadius.circular(
                AppTheme.defaultBorderRadius,
              ),
            ),
          ),
        );
      return;
    }

    SystemNavigator.pop();
  }

  @override
  Widget build(BuildContext context) {
    return PopScope(
      canPop: false,
      onPopInvokedWithResult: _handlePopInvoked,
      child: AppProvider<SettingsController>(
        notifier: _settingsController,
        child: Scaffold(
          key: _scaffoldKey,
          backgroundColor: Colors.transparent,
          resizeToAvoidBottomInset: false,
          extendBody: true,
          drawer: AnimatedBuilder(
            animation: _settingsController,
            builder: (context, _) => _buildProfileDrawer(context),
          ),
          body: IndexedStack(
            index: _currentIndex,
            children: List.generate(_screens.length, (index) {
              if (!_initializedTabs.contains(index)) {
                return const SizedBox.shrink();
              }
              return _screens[index];
            }),
          ),
          bottomNavigationBar: _buildBottomNavigationBar(context),
        ),
      ),
    );
  }

  Widget _buildBottomNavigationBar(BuildContext context) {
    final bottomPadding = MediaQuery.paddingOf(context).bottom;
    return Container(
      color: Colors.transparent,
      child: ClipRRect(
        borderRadius: const BorderRadius.vertical(top: Radius.circular(24)),
        child: BackdropFilter(
          filter: ImageFilter.blur(sigmaX: 20, sigmaY: 20),
          child: Container(
            height: 68 + bottomPadding,
            padding: EdgeInsets.only(
              left: 16,
              right: 16,
              bottom: bottomPadding,
              top: 8,
            ),
            decoration: BoxDecoration(
              color: AppTheme.surface(context).withValues(alpha: 0.85),
              borderRadius: const BorderRadius.vertical(top: Radius.circular(24)),
              border: Border(
                top: BorderSide(
                  color: AppTheme.borderColor(context),
                  width: 1,
                ),
              ),
              boxShadow: [
                BoxShadow(
                  color: AppTheme.shadowColor(context),
                  blurRadius: 20,
                  offset: const Offset(0, -4),
                ),
              ],
            ),
            child: Row(
              mainAxisAlignment: MainAxisAlignment.spaceEvenly,
              children: List.generate(_navItems.length, (index) {
                final isActive = _currentIndex == index;
                final item = _navItems[index];
                return _buildNavItem(
                  item: item,
                  isActive: isActive,
                  onTap: () => _onTabSelected(index),
                );
              }),
            ),
          ),
        ),
      ),
    );
  }

  void _onTabSelected(int index) {
    setState(() {
      _currentIndex = index;
      _initializedTabs.add(index);
    });
  }

  Widget _buildNavItem({
    required _NavItem item,
    required bool isActive,
    required VoidCallback onTap,
  }) {
    return Expanded(
      child: GestureDetector(
        onTap: onTap,
        behavior: HitTestBehavior.opaque,
        child: Column(
          mainAxisSize: MainAxisSize.min,
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Icon(
              isActive ? item.activeIcon : item.icon,
              color: isActive ? AppTheme.primaryColor : AppTheme.textSecondary,
              size: 24,
            ),
            const SizedBox(height: 4),
            // Label
            Text(
              item.label,
              style: TextStyle(
                color: isActive
                    ? AppTheme.primaryColor
                    : AppTheme.textSecondary,
                fontSize: 10,
                fontWeight: isActive ? FontWeight.w600 : FontWeight.normal,
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildProfileDrawer(BuildContext context) {
    final controller = _settingsController;
    final themeController = AppProvider.watch<ThemeController>(context);
    final isLoggedIn = getIt.isRegistered<GoogleAuthService>() &&
        getIt<GoogleAuthService>().isSignedIn;

    return Drawer(
      width: 320,
      backgroundColor: Colors.transparent,
      surfaceTintColor: Colors.transparent,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.horizontal(right: Radius.circular(24)),
      ),
      child: Container(
        decoration: BoxDecoration(
          gradient: AppTheme.resolvedBackgroundGradient(context),
          borderRadius: const BorderRadius.horizontal(right: Radius.circular(24)),
          border: Border(
            right: BorderSide(
              color: AppTheme.borderColor(context),
              width: 1.5,
            ),
          ),
        ),
        child: SafeArea(
          child: Column(
            children: [
              Padding(
                padding: const EdgeInsets.symmetric(vertical: 16),
                child: Text(
                  'Profile',
                  style: AppTheme.headingSmall.copyWith(
                    fontWeight: FontWeight.bold,
                    fontSize: 20,
                  ),
                  textAlign: TextAlign.center,
                ),
              ),
              _buildDrawerProfileCard(context, controller),
              if (!isLoggedIn) ...[
                const VGapSm(),
                _buildGoogleBackupPrompt(context),
              ],
              const VGapMd(),
              Expanded(
                child: SingleChildScrollView(
                  physics: const BouncingScrollPhysics(),
                  padding: const EdgeInsets.symmetric(horizontal: 16),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      _buildDrawerSectionTitle(context, 'Tools'),
                      _buildDrawerSectionCard(
                        context,
                        children: [
                          _buildDrawerItem(
                            context,
                            icon: Icons.check_circle_outline_rounded,
                            title: 'Track Activities',
                            onTap: () {
                              Navigator.pop(context);
                              Navigator.push(
                                context,
                                MaterialPageRoute(
                                  builder: (context) => const TrackActivitiesScreen(),
                                ),
                              );
                            },
                          ),
                          _buildDrawerDivider(context),
                          _buildDrawerItem(
                            context,
                            icon: Icons.account_balance_wallet_outlined,
                            title: 'Manage Budget',
                            onTap: () {
                              Navigator.pop(context);
                              Navigator.push(
                                context,
                                MaterialPageRoute(
                                  builder: (context) => const ManageBudgetScreen(),
                                ),
                              );
                            },
                          ),
                          _buildDrawerDivider(context),
                          _buildDrawerItem(
                            context,
                            icon: Icons.local_drink_rounded,
                            title: 'Water Log',
                            onTap: () {
                              Navigator.pop(context);
                              Navigator.push(
                                context,
                                MaterialPageRoute(
                                  builder: (context) => const WaterLogScreen(),
                                ),
                              );
                            },
                          ),
                          _buildDrawerDivider(context),
                          _buildDrawerItem(
                            context,
                            icon: Icons.timelapse_rounded,
                            title: 'Fasting',
                            onTap: () {
                              Navigator.pop(context);
                              Navigator.push(
                                context,
                                MaterialPageRoute(
                                  builder: (context) => const FastingScreen(),
                                ),
                              );
                            },
                          ),
                          _buildDrawerDivider(context),
                          _buildDrawerItem(
                            context,
                            icon: Icons.hourglass_bottom_rounded,
                            title: 'Hour Log',
                            onTap: () {
                              Navigator.pop(context);
                              Navigator.push(
                                context,
                                MaterialPageRoute(
                                  builder: (context) => const HourLogScreen(),
                                ),
                              );
                            },
                          ),
                          _buildDrawerDivider(context),
                          _buildDrawerItem(
                            context,
                            icon: Icons.bolt_rounded,
                            title: 'Quick Actions',
                            onTap: () {
                              Navigator.pop(context);
                              Navigator.push(
                                context,
                                MaterialPageRoute(
                                  builder: (context) => const ManageQuickActionsScreen(),
                                ),
                              );
                            },
                          ),
                          _buildDrawerDivider(context),
                          _buildDrawerItem(
                            context,
                            icon: Icons.history_rounded,
                            title: 'Log & Reports',
                            onTap: () {
                              Navigator.pop(context);
                              Navigator.push(
                                context,
                                MaterialPageRoute(
                                  builder: (context) => const LogScreen(),
                                ),
                              );
                            },
                          ),
                        ],
                      ),
                      const VGapMd(),
                      _buildDrawerSectionTitle(context, 'Preferences'),
                      _buildDrawerSectionCard(
                        context,
                        children: [
                          _buildDrawerItem(
                            context,
                            icon: Icons.palette_outlined,
                            title: 'Theme',
                            trailingText: _getThemeTypeName(themeController.themeType),
                            onTap: () {
                              Navigator.pop(context);
                              Navigator.push(
                                context,
                                MaterialPageRoute(
                                  builder: (context) => const ThemeSelectionScreen(),
                                ),
                              );
                            },
                          ),
                          _buildDrawerDivider(context),
                          _buildDrawerItem(
                            context,
                            icon: Icons.label_outline_rounded,
                            title: 'Manage Labels',
                            onTap: () {
                              Navigator.pop(context);
                              Navigator.push(
                                context,
                                MaterialPageRoute(
                                  builder: (context) => const ManageLabelsScreen(),
                                ),
                              );
                            },
                          ),
                          _buildDrawerDivider(context),
                          _buildDrawerItem(
                            context,
                            icon: Icons.notifications_none_rounded,
                            title: 'Notifications',
                            onTap: () {
                              Navigator.pop(context);
                              Navigator.push(
                                context,
                                MaterialPageRoute(
                                  builder: (context) => const ManageNotificationScreen(),
                                ),
                              );
                            },
                          ),
                        ],
                      ),
                      const VGapMd(),
                      _buildDrawerSectionTitle(context, 'Data & Backup'),
                      _buildDrawerSectionCard(
                        context,
                        children: [
                          _buildDrawerItem(
                            context,
                            icon: Icons.cloud_sync_outlined,
                            title: 'Cloud Backup',
                            onTap: () {
                              Navigator.pop(context);
                              CloudBackupSheet.show(context);
                            },
                          ),
                          _buildDrawerDivider(context),
                          if (isLoggedIn) ...[
                            _buildDrawerItem(
                              context,
                              icon: Icons.download_rounded,
                              title: 'Download All Data',
                              onTap: () {
                                _downloadAllData(context);
                              },
                            ),
                            _buildDrawerDivider(context),
                            _buildDrawerItem(
                              context,
                              icon: Icons.upload_file_rounded,
                              title: 'Restore Backup',
                              onTap: () {
                                _restoreAllData(context);
                              },
                            ),
                            _buildDrawerDivider(context),
                          ],
                          _buildDrawerItem(
                            context,
                            icon: Icons.delete_outline_rounded,
                            title: 'Clear Cache & Reset',
                            onTap: () {
                              _resetCache(context, controller);
                            },
                          ),
                        ],
                      ),
                      const VGapMd(),
                      _buildDrawerSectionTitle(context, 'Support'),
                      _buildDrawerSectionCard(
                        context,
                        children: [
                          _buildDrawerItem(
                            context,
                            icon: Icons.info_outline_rounded,
                            title: 'About LOG',
                            onTap: () {
                              showAboutDialog(
                                context: context,
                                applicationName: 'LOG',
                                applicationVersion: '1.1.0',
                                applicationIcon: const Text('🚀', style: TextStyle(fontSize: 32)),
                                children: const [
                                  Text('A premium daily note and activity tracker for Android.'),
                                ],
                              );
                            },
                          ),
                          _buildDrawerDivider(context),
                          _buildDrawerItem(
                            context,
                            icon: Icons.star_outline_rounded,
                            title: 'Review LOG App',
                            onTap: () {
                              _showReviewSnackBar(context);
                            },
                          ),
                        ],
                      ),
                      const VGapLg(),
                    ],
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildGoogleBackupPrompt(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 16),
      child: GestureDetector(
        onTap: () {
          Navigator.pop(context);
          CloudBackupSheet.show(context);
        },
        child: Container(
          padding: const EdgeInsets.all(14),
          decoration: BoxDecoration(
            color: AppTheme.primaryColor.withValues(alpha: 0.1),
            borderRadius: BorderRadius.circular(16),
            border: Border.all(
              color: AppTheme.primaryColor.withValues(alpha: 0.25),
            ),
          ),
          child: Row(
            children: [
              Container(
                width: 38,
                height: 38,
                alignment: Alignment.center,
                decoration: BoxDecoration(
                  color: AppTheme.primaryColor.withValues(alpha: 0.15),
                  shape: BoxShape.circle,
                ),
                child: Icon(
                  Icons.cloud_upload_outlined,
                  size: 20,
                  color: AppTheme.primaryAccentColor(context),
                ),
              ),
              const HGapSm(),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      'Enable Backup',
                      style: AppTheme.bodyMedium.copyWith(
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                    const VGapXs(),
                    Text(
                      'Sign in with Google to keep your data safe.',
                      style: AppTheme.bodySmall.copyWith(
                        color: AppTheme.textSecondaryColor(context),
                        fontSize: 11,
                      ),
                    ),
                  ],
                ),
              ),
              Icon(
                Icons.chevron_right_rounded,
                color: AppTheme.textSecondaryColor(context),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildDrawerProfileCard(BuildContext context, SettingsController controller) {
    final auth = getIt.isRegistered<GoogleAuthService>() ? getIt<GoogleAuthService>() : null;
    final account = auth?.currentUser;
    final isLoggedIn = auth?.isSignedIn ?? false;
    final displayName = isLoggedIn && (account?.displayName?.trim().isNotEmpty ?? false)
        ? account!.displayName!
        : controller.userName;
    final displayEmail = isLoggedIn ? (account?.email ?? '') : '';
    return Container(
      margin: const EdgeInsets.symmetric(horizontal: 16),
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: AppTheme.surface(context).withValues(alpha: 0.35),
        borderRadius: BorderRadius.circular(16),
        border: Border.all(
          color: AppTheme.borderColor(context),
          width: 1,
        ),
      ),
      child: Row(
        children: [
          Container(
            width: 54,
            height: 54,
            padding: const EdgeInsets.all(2),
            decoration: BoxDecoration(
              gradient: AppTheme.primaryGradient,
              shape: BoxShape.circle,
            ),
            child: Container(
              decoration: BoxDecoration(
                color: AppTheme.background(context),
                shape: BoxShape.circle,
              ),
              alignment: Alignment.center,
              child: controller.userAvatar.isNotEmpty
                  ? Text(
                      controller.userAvatar,
                      style: const TextStyle(fontSize: 26),
                    )
                  : (isLoggedIn &&
                          account?.photoUrl != null &&
                          account!.photoUrl!.isNotEmpty
                      ? ClipOval(
                          child: Image.network(
                            account.photoUrl!,
                            width: 50,
                            height: 50,
                            fit: BoxFit.cover,
                            errorBuilder: (_, _, _) => Icon(
                              Icons.person_rounded,
                              size: 28,
                              color: AppTheme.textSecondaryColor(context),
                            ),
                          ),
                        )
                      : Icon(
                          Icons.person_rounded,
                          size: 28,
                          color: AppTheme.textSecondaryColor(context),
                        )),
            ),
          ),
          const HGapMd(),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  displayName,
                  style: AppTheme.bodyLarge.copyWith(
                    fontWeight: FontWeight.bold,
                  ),
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                ),
                if (displayEmail.isNotEmpty) ...[
                  const VGapXs(),
                  Text(
                    displayEmail,
                    style: AppTheme.bodySmall.copyWith(
                      color: AppTheme.textSecondaryColor(context),
                    ),
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                  ),
                ],
              ],
            ),
          ),
          IconButton(
            icon: const Icon(Icons.edit_outlined, size: 18),
            color: AppTheme.primaryAccentColor(context),
            onPressed: () => _showEditProfileSheet(context, controller),
          ),
        ],
      ),
    );
  }

  void _showEditProfileSheet(BuildContext context, SettingsController controller) {
    final auth = getIt.isRegistered<GoogleAuthService>() ? getIt<GoogleAuthService>() : null;
    final account = auth?.currentUser;
    final isLoggedIn = auth?.isSignedIn ?? false;
    final displayName = isLoggedIn && (account?.displayName?.trim().isNotEmpty ?? false)
        ? account!.displayName!
        : controller.userName;

    showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
      builder: (context) => EditProfileSheet(
        initialName: displayName,
        initialAvatar: controller.userAvatar,
        isLoggedIn: isLoggedIn,
        accountEmail: account?.email,
        accountPhotoUrl: account?.photoUrl,
        onSave: (name, avatar) {
          if (isLoggedIn) {
            controller.updateProfile(controller.userName, avatar);
          } else {
            controller.updateProfile(name, avatar);
          }
        },
        onLogin: () async {
          if (!getIt.isRegistered<GoogleAuthService>()) return;
          final account = await getIt<GoogleAuthService>().signIn();
          if (mounted) setState(() {});
          if (account != null && context.mounted) {
            ScaffoldMessenger.of(context).showSnackBar(
              const SnackBar(content: Text('Signed in successfully.')),
            );
          }
        },
      ),
    );
  }

  String _getThemeTypeName(AppThemeType type) {
    switch (type) {
      case AppThemeType.light:
        return 'Light';
      case AppThemeType.dark:
        return 'Classic Dark';
      case AppThemeType.system:
        return 'System';
    }
  }

  Future<void> _downloadAllData(BuildContext context) async {
    final rootNavigator = Navigator.of(context, rootNavigator: true);
    final messenger = ScaffoldMessenger.of(context);
    Navigator.pop(context); // Close drawer

    showDialog(
      context: context,
      barrierDismissible: false,
      useRootNavigator: true,
      builder: (_) => const Center(child: CircularProgressIndicator()),
    );

    try {
      final result = await DataExportService.exportAllData();
      if (rootNavigator.canPop()) {
        rootNavigator.pop(); // Close loader
      }
      if (!context.mounted) return;

      await showDialog<void>(
        context: context,
        builder: (dialogContext) => AlertDialog(
          backgroundColor: AppTheme.surface(dialogContext),
          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
          title: Text(
            'Export Complete',
            style: TextStyle(color: AppTheme.textPrimaryColor(dialogContext)),
          ),
          content: Text(
            'Exported ${result.totalRecords} records to:\n\n${result.filePath}',
            style: TextStyle(
              color: AppTheme.textSecondaryColor(dialogContext),
              fontSize: 13,
            ),
          ),
          actions: [
            TextButton(
              onPressed: () {
                Clipboard.setData(ClipboardData(text: result.filePath));
                Navigator.pop(dialogContext);
                messenger.showSnackBar(
                  const SnackBar(content: Text('File path copied to clipboard.')),
                );
              },
              child: const Text('Copy Path'),
            ),
            TextButton(
              onPressed: () => Navigator.pop(dialogContext),
              child: const Text('OK'),
            ),
          ],
        ),
      );
    } catch (e) {
      if (rootNavigator.canPop()) {
        rootNavigator.pop(); // Close loader
      }
      messenger.showSnackBar(
        SnackBar(
          content: Text('Failed to export data: $e'),
          backgroundColor: AppTheme.errorColor,
        ),
      );
    }
  }

  Future<void> _restoreAllData(BuildContext context) async {
    final messenger = ScaffoldMessenger.of(context);
    Navigator.pop(context);

    final confirmed = await showDialog<bool>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        backgroundColor: AppTheme.surface(dialogContext),
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
        title: Text(
          'Restore Backup?',
          style: TextStyle(color: AppTheme.textPrimaryColor(dialogContext)),
        ),
        content: Text(
          'This will replace all local activities, budgets, notes, water logs, and settings with the selected backup file.',
          style: TextStyle(color: AppTheme.textSecondaryColor(dialogContext)),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(dialogContext, false),
            child: const Text('Cancel'),
          ),
          TextButton(
            onPressed: () => Navigator.pop(dialogContext, true),
            child: const Text(
              'Restore',
              style: TextStyle(color: AppTheme.errorColor),
            ),
          ),
        ],
      ),
    );

    if (confirmed != true || !context.mounted) return;

    showDialog(
      context: context,
      barrierDismissible: false,
      useRootNavigator: true,
      builder: (_) => const Center(child: CircularProgressIndicator()),
    );

    final rootNavigator = Navigator.of(context, rootNavigator: true);
    try {
      final imported = await DataExportService.importFromFile();
      if (rootNavigator.canPop()) {
        rootNavigator.pop();
      }
      if (!imported) return;
      messenger.showSnackBar(
        const SnackBar(content: Text('Backup restored successfully.')),
      );
    } catch (e) {
      if (rootNavigator.canPop()) {
        rootNavigator.pop();
      }
      messenger.showSnackBar(
        SnackBar(
          content: Text('Failed to restore backup: $e'),
          backgroundColor: AppTheme.errorColor,
        ),
      );
    }
  }

  Future<void> _resetCache(BuildContext context, SettingsController controller) async {
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        backgroundColor: AppTheme.surface(context),
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
        title: Text(
          'Reset Profile Settings',
          style: TextStyle(
            color: AppTheme.textPrimaryColor(context),
            fontWeight: FontWeight.bold,
          ),
        ),
        content: Text(
          'Are you sure you want to reset your profile details and toggle settings? This won\'t delete your activities or logs.',
          style: TextStyle(
            color: AppTheme.textSecondaryColor(context),
          ),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context, false),
            child: Text(
              'Cancel',
              style: TextStyle(color: AppTheme.textSecondaryColor(context)),
            ),
          ),
          TextButton(
            onPressed: () => Navigator.pop(context, true),
            child: const Text('Reset', style: TextStyle(color: AppTheme.errorColor)),
          ),
        ],
      ),
    );

    if (confirmed == true) {
      await controller.resetCache();
      if (!context.mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Settings cache cleared successfully.')),
      );
    }
  }

  // ignore: unused_element
  void _showProUpgradeDialog(BuildContext context) {
    showDialog(
      context: context,
      builder: (context) => AlertDialog(
        backgroundColor: AppTheme.surface(context),
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
        title: Row(
          children: [
            const Icon(Icons.workspace_premium_rounded, color: Colors.amber, size: 28),
            const SizedBox(width: 8),
            Text(
              'LOG Pro Beta',
              style: TextStyle(
                color: AppTheme.textPrimaryColor(context),
                fontWeight: FontWeight.bold,
              ),
            ),
          ],
        ),
        content: Text(
          'LOG Pro will unlock features like custom color themes, biometric app locks, automated cloud backups, and export options.\n\nAll premium features will be unlocked for early beta testers in the next build! Thank you for testing LOG.',
          style: TextStyle(
            color: AppTheme.textSecondaryColor(context),
            fontSize: 13,
            height: 1.4,
          ),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context),
            child: Text(
              'Got It',
              style: TextStyle(
                color: AppTheme.primaryAccentColor(context),
                fontWeight: FontWeight.bold,
              ),
            ),
          ),
        ],
      ),
    );
  }

  void _showReviewSnackBar(BuildContext context) {
    ScaffoldMessenger.of(context).clearSnackBars();
    ScaffoldMessenger.of(context).showSnackBar(
      const SnackBar(
        content: Text('Thank you for testing LOG! Custom review link coming soon.'),
        backgroundColor: AppTheme.successColor,
      ),
    );
  }

  Widget _buildDrawerSectionTitle(BuildContext context, String title) {
    return Padding(
      padding: const EdgeInsets.only(left: 4, bottom: 6, top: 12),
      child: Text(
        title.toUpperCase(),
        style: TextStyle(
          color: AppTheme.textSecondaryColor(context).withValues(alpha: 0.8),
          fontSize: 11,
          fontWeight: FontWeight.bold,
          letterSpacing: 1.0,
        ),
      ),
    );
  }

  Widget _buildDrawerSectionCard(BuildContext context, {required List<Widget> children}) {
    return Container(
      width: double.infinity,
      decoration: BoxDecoration(
        color: AppTheme.surface(context).withValues(alpha: 0.35),
        borderRadius: BorderRadius.circular(16),
        border: Border.all(
          color: AppTheme.borderColor(context),
          width: 1,
        ),
      ),
      child: Column(
        children: children,
      ),
    );
  }

  Widget _buildDrawerItem(
    BuildContext context, {
    required IconData icon,
    required String title,
    String? trailingText,
    bool isSoon = false,
    required VoidCallback onTap,
  }) {
    return InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(16),
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
        child: Row(
          children: [
            Icon(
              icon,
              color: AppTheme.textSecondaryColor(context).withValues(alpha: 0.9),
              size: 20,
            ),
            const HGapMd(),
            Expanded(
              child: Text(
                title,
                style: AppTheme.bodyMedium.copyWith(
                  fontWeight: FontWeight.bold,
                  color: AppTheme.textPrimaryColor(context),
                  fontSize: 13,
                ),
              ),
            ),
            if (trailingText != null) ...[
              Text(
                trailingText,
                style: AppTheme.bodySmall.copyWith(
                  color: AppTheme.textSecondaryColor(context).withValues(alpha: 0.7),
                  fontSize: 12,
                ),
              ),
              const HGapSm(),
            ],
            if (isSoon) ...[
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
                decoration: BoxDecoration(
                  color: AppTheme.primaryColor.withValues(alpha: 0.15),
                  borderRadius: BorderRadius.circular(6),
                  border: Border.all(
                    color: AppTheme.primaryColor.withValues(alpha: 0.25),
                    width: 1,
                  ),
                ),
                child: Text(
                  'Soon',
                  style: TextStyle(
                    color: AppTheme.primaryLight,
                    fontSize: 8,
                    fontWeight: FontWeight.w600,
                    letterSpacing: 0.5,
                  ),
                ),
              ),
              const HGapSm(),
            ],
            Icon(
              Icons.arrow_forward_ios_rounded,
              color: AppTheme.textSecondaryColor(context).withValues(alpha: 0.6),
              size: 11,
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildDrawerDivider(BuildContext context) {
    return Divider(height: 1, color: AppTheme.borderColor(context));
  }
}

class _NavItem {
  final IconData icon;
  final IconData activeIcon;
  final String label;

  const _NavItem({
    required this.icon,
    required this.activeIcon,
    required this.label,
  });
}
