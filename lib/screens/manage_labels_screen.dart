import 'package:flutter/material.dart';
import '../services/cache_service.dart';
import '../theme/app_theme.dart';
import '../widgets/app_action_buttons.dart';
import '../widgets/app_spacers.dart';
import '../widgets/emoji_picker.dart';
import '../widgets/full_screen_page.dart';

class HourLogLabelConfig {
  final String label;
  final String iconName;
  final int colorValue;
  final int count;

  const HourLogLabelConfig({
    required this.label,
    required this.iconName,
    required this.colorValue,
    this.count = 0,
  });

  Map<String, dynamic> toMap() => {
        'label': label,
        'icon': iconName,
        'color': colorValue,
        if (count > 0) 'count': count,
      };

  factory HourLogLabelConfig.fromMap(Map<String, dynamic> map) {
    return HourLogLabelConfig(
      label: map['label']?.toString() ?? '',
      iconName: map['icon']?.toString() ?? 'label_outline_rounded',
      colorValue: (map['color'] as num?)?.toInt() ?? 0xFF6366F1,
      count: (map['count'] as num?)?.toInt() ?? 0,
    );
  }

  static const List<HourLogLabelConfig> defaults = [
    HourLogLabelConfig(
      label: 'Travel',
      iconName: 'directions_car_outlined',
      colorValue: 0xFF6366F1,
    ),
    HourLogLabelConfig(
      label: 'Chores',
      iconName: 'cleaning_services_outlined',
      colorValue: 0xFF14B8A6,
    ),
    HourLogLabelConfig(
      label: 'Break',
      iconName: 'coffee_outlined',
      colorValue: 0xFFF59E0B,
    ),
    HourLogLabelConfig(
      label: 'Errands',
      iconName: 'shopping_bag_rounded',
      colorValue: 0xFFA855F7,
    ),
    HourLogLabelConfig(
      label: 'Call',
      iconName: 'call_outlined',
      colorValue: 0xFFEC4899,
    ),
    HourLogLabelConfig(
      label: 'Walking',
      iconName: 'directions_walk_rounded',
      colorValue: 0xFF10B981,
    ),
    HourLogLabelConfig(
      label: 'Friends',
      iconName: 'groups_outlined',
      colorValue: 0xFF3B82F6,
    ),
    HourLogLabelConfig(
      label: 'Family',
      iconName: 'family_restroom_rounded',
      colorValue: 0xFFEF4444,
    ),
  ];

  static const Map<String, Map<String, IconData>> iconCategories = {
    'Study & Work': {
      'menu_book_rounded': Icons.menu_book_rounded,
      'work_outline_rounded': Icons.work_outline_rounded,
      'school_rounded': Icons.school_rounded,
      'laptop_mac_rounded': Icons.laptop_mac_rounded,
      'code_rounded': Icons.code_rounded,
      'edit_note_rounded': Icons.edit_note_rounded,
      'science_rounded': Icons.science_rounded,
      'calculate_rounded': Icons.calculate_rounded,
      'library_books_rounded': Icons.library_books_rounded,
      'lightbulb_outline_rounded': Icons.lightbulb_outline_rounded,
      'timer_outlined': Icons.timer_outlined,
      'schedule_rounded': Icons.schedule_rounded,
      'event_note_rounded': Icons.event_note_rounded,
      'assignment_outlined': Icons.assignment_outlined,
    },
    'Fitness & Health': {
      'fitness_center_rounded': Icons.fitness_center_rounded,
      'directions_run_rounded': Icons.directions_run_rounded,
      'directions_walk_rounded': Icons.directions_walk_rounded,
      'directions_bike_rounded': Icons.directions_bike_rounded,
      'pool_rounded': Icons.pool_rounded,
      'self_improvement_rounded': Icons.self_improvement_rounded,
      'spa_outlined': Icons.spa_outlined,
      'water_drop_outlined': Icons.water_drop_outlined,
      'favorite_border_rounded': Icons.favorite_border_rounded,
      'healing_rounded': Icons.healing_rounded,
      'medical_services_rounded': Icons.medical_services_rounded,
      'bedtime_outlined': Icons.bedtime_outlined,
    },
    'Food & Drink': {
      'restaurant_outlined': Icons.restaurant_outlined,
      'restaurant_rounded': Icons.restaurant_rounded,
      'fastfood_rounded': Icons.fastfood_rounded,
      'coffee_outlined': Icons.coffee_outlined,
      'local_cafe_rounded': Icons.local_cafe_rounded,
      'bakery_dining_rounded': Icons.bakery_dining_rounded,
      'local_pizza_rounded': Icons.local_pizza_rounded,
      'icecream_rounded': Icons.icecream_rounded,
      'local_bar_rounded': Icons.local_bar_rounded,
      'kitchen_rounded': Icons.kitchen_rounded,
    },
    'Money & Shopping': {
      'account_balance_rounded': Icons.account_balance_rounded,
      'account_balance_wallet_rounded': Icons.account_balance_wallet_rounded,
      'credit_card_rounded': Icons.credit_card_rounded,
      'payments_rounded': Icons.payments_rounded,
      'qr_code_rounded': Icons.qr_code_rounded,
      'receipt_long_rounded': Icons.receipt_long_rounded,
      'savings_rounded': Icons.savings_rounded,
      'attach_money_rounded': Icons.attach_money_rounded,
      'currency_rupee_rounded': Icons.currency_rupee_rounded,
      'shopping_bag_rounded': Icons.shopping_bag_rounded,
      'shopping_cart_outlined': Icons.shopping_cart_outlined,
      'local_grocery_store_rounded': Icons.local_grocery_store_rounded,
      'storefront_rounded': Icons.storefront_rounded,
      'local_offer_outlined': Icons.local_offer_outlined,
      'card_giftcard_rounded': Icons.card_giftcard_rounded,
      'trending_up_rounded': Icons.trending_up_rounded,
    },
    'Transport & Travel': {
      'directions_car_outlined': Icons.directions_car_outlined,
      'directions_car_rounded': Icons.directions_car_rounded,
      'two_wheeler_rounded': Icons.two_wheeler_rounded,
      'directions_bus_rounded': Icons.directions_bus_rounded,
      'train_rounded': Icons.train_rounded,
      'flight_rounded': Icons.flight_rounded,
      'local_gas_station_rounded': Icons.local_gas_station_rounded,
      'map_outlined': Icons.map_outlined,
      'luggage_rounded': Icons.luggage_rounded,
      'hotel_rounded': Icons.hotel_rounded,
    },
    'Tech & Media': {
      'smartphone_rounded': Icons.smartphone_rounded,
      'call_outlined': Icons.call_outlined,
      'headphones_rounded': Icons.headphones_rounded,
      'music_note_rounded': Icons.music_note_rounded,
      'movie_outlined': Icons.movie_outlined,
      'videocam_outlined': Icons.videocam_outlined,
      'camera_alt_outlined': Icons.camera_alt_outlined,
      'tv_rounded': Icons.tv_rounded,
      'sports_esports_outlined': Icons.sports_esports_outlined,
      'palette_outlined': Icons.palette_outlined,
      'brush_rounded': Icons.brush_rounded,
      'wifi_rounded': Icons.wifi_rounded,
      'subscriptions_rounded': Icons.subscriptions_rounded,
    },
    'Home & Lifestyle': {
      'home_rounded': Icons.home_rounded,
      'cleaning_services_outlined': Icons.cleaning_services_outlined,
      'local_laundry_service_outlined': Icons.local_laundry_service_outlined,
      'pets_rounded': Icons.pets_rounded,
      'groups_outlined': Icons.groups_outlined,
      'family_restroom_rounded': Icons.family_restroom_rounded,
      'park_rounded': Icons.park_rounded,
      'wb_sunny_outlined': Icons.wb_sunny_outlined,
      'bolt_rounded': Icons.bolt_rounded,
      'build_rounded': Icons.build_rounded,
      'star_outline_rounded': Icons.star_outline_rounded,
      'check_circle_outline_rounded': Icons.check_circle_outline_rounded,
      'flag_outlined': Icons.flag_outlined,
      'bookmark_border_rounded': Icons.bookmark_border_rounded,
      'label_outline_rounded': Icons.label_outline_rounded,
    },
  };

  static final Map<String, IconData> iconMap = {
    for (final category in iconCategories.values) ...category,
  };

  static const List<int> colorPalette = [
    0xFF6366F1,
    0xFF14B8A6,
    0xFFF59E0B,
    0xFFA855F7,
    0xFFEC4899,
    0xFFEF4444,
    0xFF3B82F6,
    0xFF10B981,
  ];

  static bool isEmoji(String name) =>
      name.isNotEmpty && !iconMap.containsKey(name) && !name.contains('_');

  static IconData iconForName(String name) =>
      iconMap[name] ?? Icons.label_outline_rounded;

  static Widget buildSymbol(
    String name, {
    double size = 18,
    Color? color,
  }) {
    if (isEmoji(name)) {
      return Text(
        name,
        style: TextStyle(fontSize: size, height: 1.1),
      );
    }
    return Icon(iconForName(name), size: size, color: color);
  }
}

class ManageLabelsScreen extends StatefulWidget {
  final int initialTab;

  const ManageLabelsScreen({
    super.key,
    this.initialTab = 0,
  });

  @override
  State<ManageLabelsScreen> createState() => _ManageLabelsScreenState();
}

class _ManageLabelsScreenState extends State<ManageLabelsScreen> {
  final CacheService _cacheService = CacheService();

  late int _selectedTab;
  late final PageController _pageController;
  bool _isLoading = true;

  List<HourLogLabelConfig> _hourLabels = [];
  List<HourLogLabelConfig> _categories = [];
  List<HourLogLabelConfig> _paymentModes = [];
  Map<String, int> _hourCounts = const {};

  static const List<({String title, IconData icon, Color color})> _tabs = [
    (title: 'Log Labels', icon: Icons.schedule_rounded, color: Color(0xFF6366F1)),
    (title: 'Categories', icon: Icons.category_outlined, color: Color(0xFF10B981)),
    (title: 'Modes', icon: Icons.credit_card_rounded, color: Color(0xFFF59E0B)),
  ];

  @override
  void initState() {
    super.initState();
    _selectedTab = widget.initialTab.clamp(0, 2);
    _pageController = PageController(initialPage: _selectedTab);
    _loadAll();
  }

  @override
  void dispose() {
    _pageController.dispose();
    super.dispose();
  }

  void _selectTab(int index) {
    setState(() => _selectedTab = index);
    _pageController.animateToPage(
      index,
      duration: const Duration(milliseconds: 220),
      curve: Curves.easeOutCubic,
    );
  }

  Future<void> _loadAll() async {
    final rawHours = await _cacheService.getHourLogLabels();
    final hourCounts = await _cacheService.getHourLabelCounts();
    final rawCats = await _cacheService.getExpenseCategories();
    final rawModes = await _cacheService.getPaymentModes();

    final hourList = rawHours.isEmpty
        ? List<HourLogLabelConfig>.from(HourLogLabelConfig.defaults)
        : rawHours
            .map(HourLogLabelConfig.fromMap)
            .where((l) => l.label.isNotEmpty)
            .toList();
    if (rawHours.isEmpty) {
      await _cacheService
          .saveHourLogLabels(hourList.map((e) => e.toMap()).toList());
    }

    if (!mounted) return;
    setState(() {
      _hourLabels = hourList;
      _hourCounts = hourCounts;
      _categories = rawCats
          .map(HourLogLabelConfig.fromMap)
          .where((l) => l.label.isNotEmpty)
          .toList();
      _paymentModes = rawModes
          .map(HourLogLabelConfig.fromMap)
          .where((l) => l.label.isNotEmpty)
          .toList();
      _isLoading = false;
    });
  }

  List<HourLogLabelConfig> _listForTab(int tabIndex) {
    switch (tabIndex) {
      case 1:
        return _categories;
      case 2:
        return _paymentModes;
      default:
        return _hourLabels;
    }
  }

  List<HourLogLabelConfig> get _activeList => _listForTab(_selectedTab);

  Future<void> _persistActiveList() async {
    final serialized = _activeList.map((e) => e.toMap()).toList();
    switch (_selectedTab) {
      case 1:
        await _cacheService.saveExpenseCategories(serialized);
      case 2:
        await _cacheService.savePaymentModes(serialized);
      default:
        await _cacheService.saveHourLogLabels(serialized);
    }
  }

  String get _singularName {
    switch (_selectedTab) {
      case 1:
        return 'Category';
      case 2:
        return 'Payment Mode';
      default:
        return 'Hour Label';
    }
  }

  Future<void> _showLabelDialog([HourLogLabelConfig? existing, int? index]) async {
    final saved = await showModalBottomSheet<HourLogLabelConfig>(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
      builder: (_) => _LabelEditorSheet(
        title: existing == null ? 'Add $_singularName' : 'Edit $_singularName',
        existing: existing,
        onDelete: index != null ? () => _deleteItem(index) : null,
      ),
    );

    if (saved == null) return;
    setState(() {
      if (index != null) {
        _activeList[index] = saved;
      } else {
        _activeList.add(saved);
      }
    });
    await _persistActiveList();
  }

  Future<void> _deleteItem(int index) async {
    if (index < 0 || index >= _activeList.length) return;
    final labelName = _activeList[index].label;
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        backgroundColor: AppTheme.surface(dialogContext),
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(20)),
        title: Text(
          'Delete $_singularName?',
          style: AppTheme.headingSmall.copyWith(fontWeight: FontWeight.bold),
        ),
        content: Text(
          'Are you sure you want to delete "$labelName"?',
          style: AppTheme.bodyMedium.copyWith(
            color: AppTheme.textSecondaryColor(dialogContext),
          ),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(dialogContext, false),
            child: Text(
              'Cancel',
              style: TextStyle(
                color: AppTheme.textSecondaryColor(dialogContext),
              ),
            ),
          ),
          TextButton(
            onPressed: () => Navigator.pop(dialogContext, true),
            child: const Text(
              'Delete',
              style: TextStyle(
                color: AppTheme.errorColor,
                fontWeight: FontWeight.w700,
              ),
            ),
          ),
        ],
      ),
    );
    if (confirmed != true || !mounted) return;
    setState(() => _activeList.removeAt(index));
    await _persistActiveList();
  }

  Widget _buildTabContent(int tabIndex) {
    final items = _listForTab(tabIndex);
    if (_isLoading) {
      return const Padding(
        padding: EdgeInsets.all(32),
        child: Center(child: CircularProgressIndicator()),
      );
    }
    if (items.isEmpty) {
      return Padding(
        padding: const EdgeInsets.symmetric(vertical: 36),
        child: Center(
          child: Text(
            'No ${_tabs[tabIndex].title.toLowerCase()} yet. Tap + to add one.',
            style: AppTheme.bodySmall.copyWith(
              color: AppTheme.textSecondaryColor(context),
            ),
          ),
        ),
      );
    }
    return SizedBox.expand(
      child: SingleChildScrollView(
        physics: const BouncingScrollPhysics(
          parent: AlwaysScrollableScrollPhysics(),
        ),
        padding: EdgeInsets.only(bottom: 80 + MediaQuery.paddingOf(context).bottom),
        child: SizedBox(
          width: double.infinity,
          child: Wrap(
            spacing: 10,
            runSpacing: 10,
            children: List.generate(items.length, (index) {
              final item = items[index];
              final color = Color(item.colorValue);
              final count = tabIndex == 0
                  ? (_hourCounts.entries
                          .where(
                              (e) => e.key.toLowerCase() == item.label.toLowerCase())
                          .firstOrNull
                          ?.value ??
                      0)
                  : item.count;

              return _PastelBadgeItem(
                label: item.label,
                iconName: item.iconName,
                color: color,
                count: count,
                onTap: () => _showLabelDialog(item, index),
                onDelete: () => _deleteItem(index),
              );
            }),
          ),
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return FullScreenPage(
      title: 'Manage Labels',
      showBackButton: true,
      isScrollable: false,
      padding: const EdgeInsets.symmetric(horizontal: 20),
      floatingActionButton: FloatingActionButton.extended(
        onPressed: () => _showLabelDialog(),
        backgroundColor: AppTheme.primaryColor,
        foregroundColor: Colors.white,
        icon: const Icon(Icons.add_rounded),
        label: Text(
          'Add $_singularName',
          style: const TextStyle(fontWeight: FontWeight.w700),
        ),
      ),
      children: [
        const VGapSm(),
        // 3 Pastel Pill Tabs
        Row(
          children: [
            for (int i = 0; i < _tabs.length; i++) ...[
              if (i > 0) const HGapSm(),
              Expanded(
                child: _PastelTabPill(
                  label: _tabs[i].title,
                  icon: _tabs[i].icon,
                  color: _tabs[i].color,
                  isSelected: _selectedTab == i,
                  onTap: () => _selectTab(i),
                ),
              ),
            ],
          ],
        ),
        const VGapLg(),
        Expanded(
          child: PageView.builder(
            controller: _pageController,
            physics: const BouncingScrollPhysics(),
            itemCount: _tabs.length,
            onPageChanged: (index) => setState(() => _selectedTab = index),
            itemBuilder: (_, index) => _buildTabContent(index),
          ),
        ),
      ],
    );
  }
}

class _PastelTabPill extends StatelessWidget {
  final String label;
  final IconData icon;
  final Color color;
  final bool isSelected;
  final VoidCallback onTap;

  const _PastelTabPill({
    required this.label,
    required this.icon,
    required this.color,
    required this.isSelected,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    return InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(12),
      child: AnimatedContainer(
        duration: const Duration(milliseconds: 180),
        height: 36,
        padding: const EdgeInsets.symmetric(horizontal: 8),
        decoration: BoxDecoration(
          color: isSelected
              ? color.withValues(alpha: 0.16)
              : AppTheme.subtleFillColor(context),
          borderRadius: BorderRadius.circular(12),
          border: Border.all(
            color: isSelected ? color.withValues(alpha: 0.5) : Colors.transparent,
            width: 1.2,
          ),
        ),
        child: Row(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Icon(
              icon,
              size: 14,
              color: isSelected ? color : AppTheme.textSecondaryColor(context),
            ),
            const HGapXs(),
            Flexible(
              child: Text(
                label,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: TextStyle(
                  fontSize: 11.5,
                  fontWeight: isSelected ? FontWeight.w700 : FontWeight.w500,
                  color: isSelected ? color : AppTheme.textSecondaryColor(context),
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _PastelBadgeItem extends StatelessWidget {
  final String label;
  final String iconName;
  final Color color;
  final int count;
  final VoidCallback onTap;
  final VoidCallback onDelete;

  const _PastelBadgeItem({
    required this.label,
    required this.iconName,
    required this.color,
    required this.count,
    required this.onTap,
    required this.onDelete,
  });

  @override
  Widget build(BuildContext context) {
    return InkWell(
      onTap: onTap,
      onLongPress: onDelete,
      borderRadius: BorderRadius.circular(12),
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
        decoration: BoxDecoration(
          color: color.withValues(alpha: 0.14),
          borderRadius: BorderRadius.circular(12),
        ),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            HourLogLabelConfig.buildSymbol(iconName, size: 15, color: color),
            const HGapXs(),
            Text(
              label,
              style: TextStyle(
                color: color,
                fontSize: 13,
                fontWeight: FontWeight.w600,
              ),
            ),
            if (count > 0) ...[
              const HGapXs(),
              Text(
                '($count)',
                style: TextStyle(
                  color: color.withValues(alpha: 0.75),
                  fontSize: 11,
                  fontWeight: FontWeight.w600,
                ),
              ),
            ],
          ],
        ),
      ),
    );
  }
}

class _LabelEditorSheet extends StatefulWidget {
  final String title;
  final HourLogLabelConfig? existing;
  final VoidCallback? onDelete;

  const _LabelEditorSheet({
    required this.title,
    this.existing,
    this.onDelete,
  });

  @override
  State<_LabelEditorSheet> createState() => _LabelEditorSheetState();
}

class _LabelEditorSheetState extends State<_LabelEditorSheet> {
  late final TextEditingController _textController;
  late String _selectedIcon;
  late int _selectedColor;

  @override
  void initState() {
    super.initState();
    _textController = TextEditingController(text: widget.existing?.label ?? '');
    _selectedIcon = widget.existing?.iconName ?? 'label_outline_rounded';
    _selectedColor =
        widget.existing?.colorValue ?? HourLogLabelConfig.colorPalette.first;
  }

  @override
  void dispose() {
    _textController.dispose();
    super.dispose();
  }

  Future<void> _pickIcon() async {
    final picked = await EmojiPicker.showSymbolPicker(
      context,
      currentValue: _selectedIcon,
      iconCategories: HourLogLabelConfig.iconCategories,
      accentColor: Color(_selectedColor),
    );
    if (picked != null && mounted) {
      setState(() => _selectedIcon = picked);
    }
  }

  void _save() {
    final text = _textController.text.trim();
    if (text.isEmpty) return;
    Navigator.pop(
      context,
      HourLogLabelConfig(
        label: text,
        iconName: _selectedIcon,
        colorValue: _selectedColor,
        count: widget.existing?.count ?? 0,
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final safeBottom = MediaQuery.paddingOf(context).bottom;
    final viewInsetsBottom = MediaQuery.viewInsetsOf(context).bottom;

    return Padding(
      padding: EdgeInsets.only(bottom: viewInsetsBottom),
      child: Container(
        padding: EdgeInsets.fromLTRB(20, 12, 20, safeBottom + 20),
        decoration: BoxDecoration(
          color: AppTheme.background(context).withValues(alpha: 0.96),
          borderRadius: const BorderRadius.vertical(top: Radius.circular(32)),
          border: Border.all(color: AppTheme.borderColor(context)),
          boxShadow: [
            BoxShadow(
              color: AppTheme.shadowColor(context),
              blurRadius: 16,
              offset: const Offset(0, -4),
            ),
          ],
        ),
        child: SingleChildScrollView(
          physics: const BouncingScrollPhysics(),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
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
              Row(
                children: [
                  Expanded(
                    child: Text(
                      widget.title,
                      style: AppTheme.headingMedium.copyWith(fontSize: 20),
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
              ),
              const VGapLg(),
              Text(
                'LABEL NAME',
                style: AppTheme.bodySmall.copyWith(
                  color: AppTheme.textSecondaryColor(context),
                  fontWeight: FontWeight.bold,
                  letterSpacing: 1.0,
                ),
              ),
              const VGapSm(),
              Row(
                crossAxisAlignment: CrossAxisAlignment.center,
                children: [
                  GestureDetector(
                    onTap: _pickIcon,
                    child: AnimatedContainer(
                      duration: const Duration(milliseconds: 160),
                      width: 46,
                      height: 46,
                      decoration: BoxDecoration(
                        shape: BoxShape.circle,
                        color: Color(_selectedColor).withValues(alpha: 0.14),
                        border: Border.all(
                          color: Color(_selectedColor).withValues(alpha: 0.4),
                          width: 1.2,
                        ),
                      ),
                      child: Center(
                        child: HourLogLabelConfig.buildSymbol(
                          _selectedIcon,
                          size: 22,
                          color: Color(_selectedColor),
                        ),
                      ),
                    ),
                  ),
                  const HGapMd(),
                  Expanded(
                    child: TextField(
                      controller: _textController,
                      textCapitalization: TextCapitalization.words,
                      style: AppTheme.headingMedium.copyWith(
                        fontSize: 20,
                        fontWeight: FontWeight.w600,
                      ),
                      decoration: InputDecoration(
                        hintText: 'e.g. Travel, Food, UPI',
                        hintStyle: AppTheme.headingMedium.copyWith(
                          color: AppTheme.hintColor(context),
                          fontSize: 20,
                          fontWeight: FontWeight.w500,
                        ),
                        contentPadding:
                            const EdgeInsets.symmetric(vertical: 12),
                        filled: false,
                        fillColor: Colors.transparent,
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
                          borderSide: BorderSide(
                              color: AppTheme.primaryColor, width: 2),
                        ),
                      ),
                    ),
                  ),
                ],
              ),
              const VGapLg(),
              Text(
                'Color',
                style: AppTheme.headingSmall.copyWith(
                  color: AppTheme.textSecondaryColor(context),
                  fontSize: 14,
                ),
              ),
              const VGapSm(),
              SingleChildScrollView(
                scrollDirection: Axis.horizontal,
                physics: const BouncingScrollPhysics(),
                child: Row(
                  children: HourLogLabelConfig.colorPalette.map((colorVal) {
                    final isSel = _selectedColor == colorVal;
                    return Padding(
                      padding: const EdgeInsets.only(right: 10),
                      child: GestureDetector(
                        onTap: () => setState(() => _selectedColor = colorVal),
                        child: AnimatedContainer(
                          duration: const Duration(milliseconds: 160),
                          width: 34,
                          height: 34,
                          decoration: BoxDecoration(
                            color: Color(colorVal),
                            shape: BoxShape.circle,
                            border: isSel
                                ? Border.all(color: Colors.white, width: 2.5)
                                : null,
                          ),
                          child: isSel
                              ? const Icon(Icons.check_rounded,
                                  size: 16, color: Colors.white)
                              : null,
                        ),
                      ),
                    );
                  }).toList(),
                ),
              ),
              const VGapLg(),
              AppActionButtons(
                primaryLabel: widget.existing == null ? 'Add' : 'Save Changes',
                onPrimaryPressed: _save,
                primaryColor: AppTheme.primaryColor,
                secondaryLabel: widget.onDelete != null ? 'Delete' : null,
                onSecondaryPressed: widget.onDelete == null
                    ? null
                    : () {
                        Navigator.pop(context);
                        widget.onDelete!();
                      },
                height: 50,
              ),
            ],
          ),
        ),
      ),
    );
  }
}
