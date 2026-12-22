import 'package:flutter/material.dart';
import 'package:permission_handler/permission_handler.dart';
import '../services/cache_service.dart';
import '../theme/app_theme.dart';
import '../widgets/app_spacers.dart';
import '../widgets/full_screen_page.dart';
import 'main_navigation_screen.dart';
import 'permission_screen.dart';

class WelcomeScreen extends StatefulWidget {
  const WelcomeScreen({super.key});

  @override
  State<WelcomeScreen> createState() => _WelcomeScreenState();
}

class _WelcomeScreenState extends State<WelcomeScreen> {
  static const int _pageCount = 3;

  final PageController _pageController = PageController();
  bool _isStarting = false;
  int _currentPage = 0;

  @override
  void dispose() {
    _pageController.dispose();
    super.dispose();
  }

  Future<void> _getStarted() async {
    if (_isStarting) return;
    setState(() => _isStarting = true);

    await CacheService().saveHasSeenWelcome(true);
    final isNotificationGranted = await Permission.notification.isGranted;

    if (!mounted) return;
    Navigator.pushReplacement(
      context,
      MaterialPageRoute(
        builder: (_) => isNotificationGranted
            ? const MainNavigationScreen()
            : const PermissionScreen(),
      ),
    );
  }

  void _next() {
    if (_currentPage == _pageCount - 1) {
      _getStarted();
      return;
    }
    _pageController.nextPage(
      duration: const Duration(milliseconds: 280),
      curve: Curves.easeOutCubic,
    );
  }

  void _back() {
    if (_currentPage == 0) return;
    _pageController.previousPage(
      duration: const Duration(milliseconds: 280),
      curve: Curves.easeOutCubic,
    );
  }

  @override
  Widget build(BuildContext context) {
    final isLastPage = _currentPage == _pageCount - 1;

    return FullScreenPage(
      showScaffold: true,
      isScrollable: false,
      padding: const EdgeInsets.fromLTRB(24, 8, 24, 20),
      children: [
        Expanded(
          child: PageView.builder(
            controller: _pageController,
            itemCount: _pageCount,
            onPageChanged: (index) => setState(() => _currentPage = index),
            itemBuilder: (context, index) => _buildPage(context, index),
          ),
        ),
        Row(
          mainAxisAlignment: MainAxisAlignment.center,
          children: List.generate(_pageCount, (index) {
            final isActive = index == _currentPage;
            return AnimatedContainer(
              duration: const Duration(milliseconds: 180),
              margin: const EdgeInsets.symmetric(horizontal: 3),
              width: isActive ? 20 : 6,
              height: 6,
              decoration: BoxDecoration(
                color: isActive
                    ? AppTheme.primaryColor
                    : AppTheme.borderColor(context),
                borderRadius: BorderRadius.circular(3),
              ),
            );
          }),
        ),
        const VGapLg(),
        Column(
          children: [
            if (_isStarting)
              const SizedBox(
                width: 48,
                height: 48,
                child: Center(
                  child: SizedBox(
                    width: 20,
                    height: 20,
                    child: CircularProgressIndicator(
                      strokeWidth: 2.2,
                      color: Colors.white,
                    ),
                  ),
                ),
              )
            else
              IconButton.filled(
                onPressed: _next,
                tooltip: isLastPage ? 'Get Started' : 'Next',
                style: IconButton.styleFrom(
                  backgroundColor: AppTheme.primaryColor,
                  foregroundColor: Colors.white,
                  minimumSize: const Size(48, 48),
                ),
                icon: const Icon(Icons.chevron_right_rounded, size: 26),
              ),
            const VGapXs(),
            Row(
              children: [
                TextButton(
                  onPressed: _isStarting
                      ? null
                      : (_currentPage == 0 ? _getStarted : _back),
                  child: Text(_currentPage == 0 ? 'Skip' : '< Back'),
                ),
                const Spacer(),
                Text(
                  '${_currentPage + 1} of $_pageCount',
                  style: AppTheme.bodySmall.copyWith(
                    color: AppTheme.textSecondaryColor(context).withValues(alpha: 0.7),
                    fontSize: 11,
                  ),
                ),
              ],
            ),
          ],
        ),
      ],
    );
  }

  Widget _buildPage(BuildContext context, int index) {
    final title = switch (index) {
      1 => 'Everything in one place',
      2 => 'Stay focused',
      _ => 'Welcome to LOG',
    };
    final description = switch (index) {
      1 => 'Activities, budgets, and notes stay organized together.',
      2 => 'Build momentum with focus sessions and quick captures.',
      _ => 'Your all-in-one space to plan, track, and remember.',
    };

    return Center(
      child: SingleChildScrollView(
        padding: const EdgeInsets.symmetric(vertical: 12),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            _WelcomeHero(index: index),
            const VGapXl(),
            Text(
              title,
              textAlign: TextAlign.center,
              style: AppTheme.headingLarge.copyWith(
                fontWeight: FontWeight.bold,
                fontSize: 28,
              ),
            ),
            const VGapSm(),
            Text(
              description,
              textAlign: TextAlign.center,
              style: AppTheme.bodyMedium.copyWith(
                color: AppTheme.textSecondaryColor(context),
                height: 1.45,
              ),
            ),
            if (index == 1) ...[
              const VGapLg(),
              _WelcomeFeature(
                icon: Icons.check_circle_outline_rounded,
                title: 'Activities & habits',
                description: 'Check in daily, follow streaks, and stay consistent.',
              ),
              const VGapMd(),
              _WelcomeFeature(
                icon: Icons.account_balance_wallet_outlined,
                title: 'Budgets & expenses',
                description: 'Track spending, categories, and your monthly limits.',
              ),
            ],
            if (index == 2) ...[
              const VGapLg(),
              _WelcomeFeature(
                icon: Icons.timer_outlined,
                title: 'Focus & notes',
                description: 'Run Pomodoro sessions and capture quick thoughts.',
              ),
              const VGapLg(),
              Text(
                'Your data stays on your device.',
                textAlign: TextAlign.center,
                style: AppTheme.bodySmall.copyWith(
                  color: AppTheme.textSecondaryColor(context).withValues(alpha: 0.7),
                  fontSize: 11,
                ),
              ),
            ],
          ],
        ),
      ),
    );
  }
}

class _WelcomeHero extends StatelessWidget {
  final int index;

  const _WelcomeHero({required this.index});

  @override
  Widget build(BuildContext context) {
    final icon = switch (index) {
      1 => Icons.dashboard_customize_rounded,
      2 => Icons.timer_rounded,
      _ => Icons.auto_awesome_rounded,
    };

    return Container(
      width: 168,
      height: 168,
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(52),
        gradient: LinearGradient(
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
          colors: [
            AppTheme.primaryColor.withValues(alpha: 0.22),
            AppTheme.primaryColor.withValues(alpha: 0.04),
          ],
        ),
        border: Border.all(
          color: AppTheme.primaryColor.withValues(alpha: 0.22),
        ),
        boxShadow: [
          BoxShadow(
            color: AppTheme.primaryColor.withValues(alpha: 0.12),
            blurRadius: 32,
            spreadRadius: 2,
          ),
        ],
      ),
      child: Center(
        child: index == 0
            ? Image.asset(
                'assets/images/splash_logo.png',
                width: 100,
                height: 100,
                fit: BoxFit.contain,
              )
            : Icon(
                icon,
                size: 72,
                color: AppTheme.primaryAccentColor(context),
              ),
      ),
    );
  }
}

class _WelcomeFeature extends StatelessWidget {
  final IconData icon;
  final String title;
  final String description;

  const _WelcomeFeature({
    required this.icon,
    required this.title,
    required this.description,
  });

  @override
  Widget build(BuildContext context) {
    return Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Container(
          width: 38,
          height: 38,
          alignment: Alignment.center,
          decoration: BoxDecoration(
            color: AppTheme.primaryColor.withValues(alpha: 0.12),
            borderRadius: BorderRadius.circular(12),
          ),
          child: Icon(
            icon,
            color: AppTheme.primaryAccentColor(context),
            size: 20,
          ),
        ),
        const HGapMd(),
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                title,
                style: AppTheme.bodyMedium.copyWith(fontWeight: FontWeight.w600),
              ),
              const VGapXs(),
              Text(
                description,
                style: AppTheme.bodySmall.copyWith(
                  color: AppTheme.textSecondaryColor(context),
                  height: 1.35,
                ),
              ),
            ],
          ),
        ),
      ],
    );
  }
}
