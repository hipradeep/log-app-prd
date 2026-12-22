import 'package:flutter/material.dart';
import 'package:log/core/core_ui.dart';

import '../controllers/udhar_controller.dart';
import '../models/contact.dart';
import '../utils/format_utils.dart';
import '../widgets/app_bar_icon_button.dart';
import '../widgets/contact_avatar.dart';
import 'add_contact_screen.dart';
import 'contact_detail_screen.dart';

class UdharScreen extends StatefulWidget {
  const UdharScreen({super.key});

  @override
  State<UdharScreen> createState() => _UdharScreenState();
}

class _UdharScreenState extends State<UdharScreen> {
  late final UdharController _controller;

  @override
  void initState() {
    super.initState();
    _controller = UdharController();
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return FullScreenPage(
      title: 'Udhar',
      showBackButton: true,
      isScrollable: false,
      padding: EdgeInsets.zero,
      actions: [
        AppBarIconButton(
          icon: Icons.person_add_alt_1_outlined,
          tooltip: 'Add contact',
          onTap: () => AddContactScreen.navigate(context),
        ),
      ],
      children: [
        Expanded(
          child: ListenableBuilder(
            listenable: _controller,
            builder: (context, _) => _buildBody(context),
          ),
        ),
      ],
    );
  }

  Widget _buildBody(BuildContext context) {
    if (_controller.isLoading && _controller.contacts.isEmpty) {
      return Center(
        child: CircularProgressIndicator(color: AppTheme.primaryColor),
      );
    }

    if (_controller.hasError && _controller.contacts.isEmpty) {
      return Center(
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 32),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Text(
                'Failed to load udhar:\n${_controller.errorMessage}',
                textAlign: TextAlign.center,
                style: TextStyle(color: AppTheme.errorColor),
              ),
              const VGapSm(),
              TextButton(
                onPressed: _controller.refresh,
                child: const Text('Retry'),
              ),
            ],
          ),
        ),
      );
    }

    if (_controller.contacts.isEmpty) {
      return ListView(
        physics: const AlwaysScrollableScrollPhysics(),
        children: [
          AppEmptyState(
            icon: Icons.people_alt_outlined,
            title: 'No contacts yet',
            description:
                'Add friends and family to split expenses or track money '
                'you lend and borrow.',
            actionLabel: 'Add contact',
            onActionPressed: () => AddContactScreen.navigate(context),
          ),
        ],
      );
    }

    final contacts = _controller.contacts;

    return ListView(
      physics: const AlwaysScrollableScrollPhysics(),
      padding: const EdgeInsets.fromLTRB(20, 8, 20, 40),
      children: [
        _BalanceHeader(
          given: _controller.totalGiven,
          taken: _controller.totalTaken,
        ),
        const VGapLg(),
        Row(
          children: [
            Text(
              'People',
              style: AppTheme.bodyLarge.copyWith(
                fontWeight: FontWeight.w600,
                color: AppTheme.textPrimaryColor(context),
              ),
            ),
            const Spacer(),
            Text(
              '${contacts.length} contact${contacts.length == 1 ? '' : 's'}',
              style: AppTheme.bodySmall.copyWith(
                color: AppTheme.textSecondaryColor(context),
              ),
            ),
          ],
        ),
        const VGapSm(),
        Container(
          decoration: BoxDecoration(
            color: AppTheme.surface(context).withValues(alpha: 0.5),
            borderRadius: BorderRadius.circular(AppTheme.defaultBorderRadius),
            border: Border.all(color: AppTheme.borderColor(context)),
          ),
          child: Column(
            children: [
              for (var index = 0; index < contacts.length; index++) ...[
                _ContactRow(
                  contact: contacts[index],
                  net: _controller.netForContact(contacts[index].id),
                  entryCount:
                      _controller.entriesForContact(contacts[index].id).length,
                  onTap: () => ContactDetailScreen.navigate(
                    context,
                    contactId: contacts[index].id,
                  ),
                ),
                if (index < contacts.length - 1)
                  Divider(
                    height: 1,
                    indent: 64,
                    color: AppTheme.borderColor(context),
                  ),
              ],
            ],
          ),
        ),
      ],
    );
  }
}

class _BalanceHeader extends StatelessWidget {
  final double given;
  final double taken;

  const _BalanceHeader({required this.given, required this.taken});

  @override
  Widget build(BuildContext context) {
    final net = given - taken;
    final isSettled = given < 0.01 && taken < 0.01;
    final accent = net > 0.01
        ? AppTheme.successColor
        : net < -0.01
            ? AppTheme.errorColor
            : AppTheme.textSecondaryColor(context);
    final label = isSettled
        ? 'All settled'
        : net > 0.01
            ? 'You are owed'
            : 'You owe';

    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: AppTheme.surface(context).withValues(alpha: 0.5),
        borderRadius: BorderRadius.circular(AppTheme.defaultBorderRadius),
        border: Border.all(color: AppTheme.borderColor(context)),
      ),
      child: Row(
        children: [
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  label,
                  style: AppTheme.bodySmall.copyWith(color: accent),
                ),
                const VGapXs(),
                Text(
                  AppFormat.currency(net.abs()),
                  style: AppTheme.headingMedium.copyWith(
                    fontSize: 24,
                    color: accent,
                  ),
                ),
              ],
            ),
          ),
          Container(
            width: 1,
            height: 34,
            color: AppTheme.borderColor(context),
          ),
          const HGapMd(),
          _MiniMetric(
            label: 'Gave',
            value: given,
            color: AppTheme.successColor,
          ),
          const HGapMd(),
          _MiniMetric(
            label: 'Took',
            value: taken,
            color: AppTheme.errorColor,
          ),
        ],
      ),
    );
  }
}

class _MiniMetric extends StatelessWidget {
  final String label;
  final double value;
  final Color color;

  const _MiniMetric({
    required this.label,
    required this.value,
    required this.color,
  });

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          label,
          style: AppTheme.bodySmall.copyWith(
            color: AppTheme.textMutedColor(context),
            fontSize: 10.5,
          ),
        ),
        const VGapXs(),
        Text(
          AppFormat.currency(value),
          style: AppTheme.bodySmall.copyWith(
            color: color,
            fontWeight: FontWeight.w600,
          ),
        ),
      ],
    );
  }
}

class _ContactRow extends StatelessWidget {
  final Contact contact;
  final double net;
  final int entryCount;
  final VoidCallback onTap;

  const _ContactRow({
    required this.contact,
    required this.net,
    required this.entryCount,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    final owesYou = net > 0.01;
    final youOwe = net < -0.01;
    final accent = owesYou
        ? AppTheme.successColor
        : youOwe
            ? AppTheme.errorColor
            : AppTheme.textMutedColor(context);
    final label = owesYou
        ? 'Owes you'
        : youOwe
            ? 'You owe'
            : entryCount == 0
                ? 'No entries yet'
                : 'Settled up';

    return InkWell(
      onTap: onTap,
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 9),
        child: Row(
          children: [
            ContactAvatar(contact: contact, size: 38),
            const HGapSm(),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    contact.name,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: AppTheme.bodyMedium.copyWith(
                      fontWeight: FontWeight.w600,
                      color: AppTheme.textPrimaryColor(context),
                    ),
                  ),
                  const VGapXs(),
                  Row(
                    children: [
                      Container(
                        width: 6,
                        height: 6,
                        decoration: BoxDecoration(
                          color: accent,
                          shape: BoxShape.circle,
                        ),
                      ),
                      const HGapXs(),
                      Text(
                        label,
                        style: AppTheme.bodySmall.copyWith(
                          color: accent,
                          fontSize: 11,
                        ),
                      ),
                    ],
                  ),
                ],
              ),
            ),
            const HGapSm(),
            Text(
              net.abs() < 0.01 ? '—' : AppFormat.currency(net.abs()),
              style: AppTheme.bodyMedium.copyWith(
                fontWeight: FontWeight.w600,
                color: net.abs() < 0.01
                    ? AppTheme.textMutedColor(context)
                    : AppTheme.textPrimaryColor(context),
              ),
            ),
            const HGapXs(),
            Icon(
              Icons.chevron_right_rounded,
              size: 18,
              color: AppTheme.textMutedColor(context),
            ),
          ],
        ),
      ),
    );
  }
}
