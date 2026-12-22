import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:log/core/core_ui.dart';

import '../controllers/udhar_controller.dart';
import '../models/contact.dart';
import '../models/udhar_entry.dart';
import '../utils/format_utils.dart';
import '../widgets/add_udhar_entry_sheet.dart';
import '../widgets/confirm_delete_dialog.dart';
import '../widgets/contact_avatar.dart';
import '../widgets/settle_udhar_sheet.dart';
import 'add_contact_screen.dart';

class ContactDetailScreen extends StatefulWidget {
  final String contactId;

  const ContactDetailScreen({super.key, required this.contactId});

  static Future<void> navigate(
    BuildContext context, {
    required String contactId,
  }) {
    return Navigator.of(context).push<void>(
      MaterialPageRoute(
        builder: (_) => ContactDetailScreen(contactId: contactId),
      ),
    );
  }

  @override
  State<ContactDetailScreen> createState() => _ContactDetailScreenState();
}

class _ContactDetailScreenState extends State<ContactDetailScreen> {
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

  Future<void> _copySummary(Contact contact, List<UdharEntry> entries) async {
    final net = _controller.netForContact(contact.id);
    final summary = StringBuffer()
      ..writeln('Udar — ${contact.name}')
      ..writeln(
        net > 0.01
            ? 'You are owed ${AppFormat.currency(net)}'
            : net < -0.01
                ? 'You owe ${AppFormat.currency(net.abs())}'
                : 'All settled',
      );

    if (entries.isNotEmpty) {
      summary.writeln();
      for (final entry in entries) {
        final direction = entry.isGiven ? 'Gave' : 'Took';
        final status = entry.outstanding > 0
            ? '${AppFormat.currency(entry.outstanding)} pending'
            : 'Settled';
        summary.writeln(
          '${AppFormat.mediumDate(entry.createdAt)} · $direction '
          '${AppFormat.currency(entry.amount)} · $status',
        );
      }
    }

    try {
      await Clipboard.setData(ClipboardData(text: summary.toString().trim()));
      if (!mounted) return;
      AppToast.show(context: context, message: 'Summary copied');
    } catch (error) {
      if (!mounted) return;
      AppToast.show(
        context: context,
        message: 'Could not copy summary: $error',
        backgroundColor: AppTheme.errorColor,
      );
    }
  }

  Future<void> _deleteEntry(UdharEntry entry) async {
    final confirmed = await showConfirmDeleteDialog(
      context,
      title: 'Delete entry?',
      message: 'This ledger entry will be removed permanently.',
    );
    if (!confirmed || !mounted) return;
    try {
      await _controller.deleteEntry(entry.id);
      if (!mounted) return;
      AppToast.show(
        context: context,
        message: 'Ledger entry deleted',
        backgroundColor: AppTheme.errorColor,
      );
    } catch (error) {
      if (!mounted) return;
      AppToast.show(
        context: context,
        message: 'Could not delete entry: $error',
        backgroundColor: AppTheme.errorColor,
      );
    }
  }

  Future<void> _settle(Contact contact, UdharEntry entry) async {
    if (entry.outstanding <= 0) return;
    await SettleUdharSheet.show(
      context,
      controller: _controller,
      contact: contact,
      entry: entry,
    );
  }

  @override
  Widget build(BuildContext context) {
    return ListenableBuilder(
      listenable: _controller,
      builder: (context, _) {
        final contact = _controller.contactById(widget.contactId);
        if (contact == null) {
          return FullScreenPage(
            title: 'Contact',
            showBackButton: true,
            children: [
              AppEmptyState(
                icon: Icons.person_off_outlined,
                title: 'Contact not found',
                description: 'This contact may have been deleted.',
                actionLabel: 'Go back',
                onActionPressed: () => Navigator.of(context).pop(),
              ),
            ],
          );
        }

        final entries = _controller.entriesForContact(contact.id);
        final pending = entries.where((item) => item.outstanding > 0).toList();

        return FullScreenPage(
          title: contact.name,
          showBackButton: true,
          padding: const EdgeInsets.symmetric(horizontal: 20),
          actions: [
            IconButton(
              onPressed: () => _copySummary(contact, entries),
              icon: const Icon(Icons.copy_rounded),
              tooltip: 'Copy summary',
            ),
            IconButton(
              onPressed: () => AddContactScreen.navigate(
                context,
                existingContact: contact,
              ),
              icon: const Icon(Icons.edit_outlined),
              tooltip: 'Edit contact',
            ),
          ],
          children: [
            const VGapMd(),
            _PersonSummaryCard(
              contact: contact,
              net: _controller.netForContact(contact.id),
              given: _controller.givenForContact(contact.id),
              taken: _controller.takenForContact(contact.id),
              entryCount: entries.length,
            ),
            const VGapLg(),
            AppActionButtons(
              primaryLabel: 'Add entry',
              onPrimaryPressed: () => AddUdharEntrySheet.show(
                context,
                controller: _controller,
                contact: contact,
              ),
              secondaryLabel: 'Settle',
              onSecondaryPressed: () {
                if (pending.isEmpty) {
                  AppToast.show(
                    context: context,
                    message: 'Nothing pending to settle',
                  );
                  return;
                }
                _settle(contact, pending.first);
              },
              secondaryColor: AppTheme.successColor,
              height: 48,
            ),
            const VGapLg(),
            _sectionTitle(context, 'Ledger'),
            if (entries.isEmpty)
              _EmptyLedger(
                onAdd: () => AddUdharEntrySheet.show(
                  context,
                  controller: _controller,
                  contact: contact,
                ),
              )
            else
              ...entries.map(
                (entry) => _UdharRow(
                  entry: entry,
                  onSettle: () => _settle(contact, entry),
                  onDelete: () => _deleteEntry(entry),
                ),
              ),
            const VGapXxl(),
          ],
        );
      },
    );
  }
}

Widget _sectionTitle(BuildContext context, String title) {
  return Padding(
    padding: const EdgeInsets.only(bottom: 8),
    child: Text(
      title.toUpperCase(),
      style: AppTheme.bodySmall.copyWith(
        fontWeight: FontWeight.bold,
        letterSpacing: 1.0,
        color: AppTheme.textSecondaryColor(context).withValues(alpha: 0.8),
      ),
    ),
  );
}

class _PersonSummaryCard extends StatelessWidget {
  final Contact contact;
  final double net;
  final double given;
  final double taken;
  final int entryCount;

  const _PersonSummaryCard({
    required this.contact,
    required this.net,
    required this.given,
    required this.taken,
    required this.entryCount,
  });

  @override
  Widget build(BuildContext context) {
    final accent = net > 0.01
        ? AppTheme.successColor
        : net < -0.01
            ? AppTheme.errorColor
            : AppTheme.textSecondaryColor(context);
    final label = net > 0.01
        ? 'you are owed'
        : net < -0.01
            ? 'you owe'
            : 'all settled';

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
                Icons.handshake_outlined,
                size: 16,
                color: AppTheme.primaryAccentColor(context),
              ),
              const HGapSm(),
              Text(
                'UDHAR',
                style: AppTheme.bodySmall.copyWith(
                  color: AppTheme.primaryAccentColor(context),
                  fontWeight: FontWeight.bold,
                  letterSpacing: 1.0,
                ),
              ),
              const Spacer(),
              Text(
                '$entryCount ${entryCount == 1 ? 'entry' : 'entries'}',
                style: AppTheme.bodySmall.copyWith(
                  color: AppTheme.textSecondaryColor(context),
                ),
              ),
            ],
          ),
          const VGapMd(),
          Row(
            children: [
              ContactAvatar(contact: contact, size: 44),
              const HGapMd(),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      contact.name,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: AppTheme.bodyMedium.copyWith(
                        color: AppTheme.textPrimaryColor(context),
                        fontWeight: FontWeight.w700,
                        fontSize: 15,
                      ),
                    ),
                    if (contact.phone != null || contact.upiId != null) ...[
                      const VGapXs(),
                      Text(
                        [
                          if (contact.phone != null) contact.phone!,
                          if (contact.upiId != null) contact.upiId!,
                        ].join(' · '),
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: AppTheme.bodySmall.copyWith(
                          color: AppTheme.textSecondaryColor(context),
                          fontSize: 11,
                        ),
                      ),
                    ],
                  ],
                ),
              ),
            ],
          ),
          const VGapMd(),
          Row(
            crossAxisAlignment: CrossAxisAlignment.end,
            children: [
              Flexible(
                child: Text(
                  AppFormat.currency(net.abs()),
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: AppTheme.headingMedium.copyWith(
                    fontSize: 32,
                    fontWeight: FontWeight.w800,
                    letterSpacing: -0.5,
                    color: accent,
                  ),
                ),
              ),
              const HGapSm(),
              Padding(
                padding: const EdgeInsets.only(bottom: 6),
                child: Text(
                  label,
                  style: AppTheme.bodySmall.copyWith(
                    color: AppTheme.textSecondaryColor(context),
                  ),
                ),
              ),
            ],
          ),
          const VGapMd(),
          Wrap(
            spacing: 8,
            runSpacing: 8,
            children: [
              _BalancePill(
                label: 'Gave',
                amount: given,
                color: AppTheme.successColor,
              ),
              _BalancePill(
                label: 'Took',
                amount: taken,
                color: AppTheme.errorColor,
              ),
            ],
          ),
        ],
      ),
    );
  }
}

class _BalancePill extends StatelessWidget {
  final String label;
  final double amount;
  final Color color;

  const _BalancePill({
    required this.label,
    required this.amount,
    required this.color,
  });

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
      decoration: BoxDecoration(
        color: color.withValues(alpha: 0.12),
        borderRadius: BorderRadius.circular(20),
        border: Border.all(color: color.withValues(alpha: 0.28)),
      ),
      child: Text(
        '$label · ${AppFormat.currency(amount)}',
        style: TextStyle(
          color: color,
          fontSize: 11.5,
          fontWeight: FontWeight.w600,
        ),
      ),
    );
  }
}

class _EmptyLedger extends StatelessWidget {
  final VoidCallback onAdd;

  const _EmptyLedger({required this.onAdd});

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
            Icons.receipt_long_rounded,
            size: 40,
            color: AppTheme.textSecondaryColor(context).withValues(alpha: 0.4),
          ),
          const VGapSm(),
          Text(
            'No ledger entries yet.',
            style: AppTheme.bodyMedium.copyWith(
              color: AppTheme.textSecondaryColor(context).withValues(alpha: 0.8),
            ),
          ),
          const VGapXs(),
          Text(
            'Add money you gave or took to start tracking.',
            textAlign: TextAlign.center,
            style: AppTheme.bodySmall.copyWith(
              color: AppTheme.textSecondaryColor(context).withValues(alpha: 0.6),
            ),
          ),
          const VGapSm(),
          TextButton.icon(
            onPressed: onAdd,
            icon: const Icon(Icons.add_rounded, size: 16),
            label: const Text('Add entry'),
          ),
        ],
      ),
    );
  }
}

class _UdharRow extends StatelessWidget {
  final UdharEntry entry;
  final VoidCallback onSettle;
  final VoidCallback onDelete;

  const _UdharRow({
    required this.entry,
    required this.onSettle,
    required this.onDelete,
  });

  @override
  Widget build(BuildContext context) {
    final given = entry.isGiven;
    final accent = given ? AppTheme.successColor : AppTheme.errorColor;
    final settled = entry.outstanding <= 0;
    final overdue = !settled &&
        entry.dueDate != null &&
        entry.dueDate!.isBefore(
          DateTime.now().subtract(const Duration(days: 1)),
        );
    final statusLabel = settled
        ? 'SETTLED'
        : entry.status == 'partially_settled'
            ? 'PARTIAL'
            : 'PENDING';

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
          onTap: settled ? null : onSettle,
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
                    given
                        ? Icons.call_made_rounded
                        : Icons.call_received_rounded,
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
                              given ? 'You gave' : 'You took',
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
                            statusLabel,
                            style: TextStyle(
                              color: (settled
                                      ? AppTheme.successColor
                                      : accent)
                                  .withValues(alpha: 0.9),
                              fontSize: 9.5,
                              fontWeight: FontWeight.w700,
                              letterSpacing: 0.4,
                            ),
                          ),
                        ],
                      ),
                      const VGapXs(),
                      Text(
                        [
                          AppFormat.mediumDate(entry.createdAt),
                          if (entry.notes != null) entry.notes!,
                        ].join(' · '),
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: AppTheme.bodySmall.copyWith(
                          color: AppTheme.textSecondaryColor(context),
                          fontSize: 11,
                        ),
                      ),
                      if (entry.dueDate != null) ...[
                        const VGapXs(),
                        Text(
                          overdue
                              ? 'Overdue · ${AppFormat.mediumDate(entry.dueDate!)}'
                              : 'Due ${AppFormat.mediumDate(entry.dueDate!)}',
                          style: AppTheme.bodySmall.copyWith(
                            fontSize: 11,
                            color: overdue
                                ? AppTheme.errorColor
                                : AppTheme.textMutedColor(context),
                          ),
                        ),
                      ],
                    ],
                  ),
                ),
                const HGapSm(),
                Container(
                  padding:
                      const EdgeInsets.symmetric(horizontal: 8, vertical: 5),
                  decoration: BoxDecoration(
                    color: (settled ? AppTheme.successColor : accent)
                        .withValues(alpha: 0.12),
                    borderRadius: BorderRadius.circular(8),
                    border: Border.all(
                      color: (settled ? AppTheme.successColor : accent)
                          .withValues(alpha: 0.25),
                    ),
                  ),
                  child: Text(
                    settled
                        ? 'Settled'
                        : AppFormat.currency(entry.outstanding),
                    style: TextStyle(
                      color: settled ? AppTheme.successColor : accent,
                      fontSize: 11,
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                ),
                PopupMenuButton<String>(
                  tooltip: 'Entry actions',
                  icon: Icon(
                    Icons.more_vert_rounded,
                    size: 18,
                    color: AppTheme.textMutedColor(context),
                  ),
                  onSelected: (value) {
                    if (value == 'settle') onSettle();
                    if (value == 'delete') onDelete();
                  },
                  itemBuilder: (_) => [
                    if (!settled)
                      const PopupMenuItem(
                        value: 'settle',
                        child: Text('Settle up'),
                      ),
                    const PopupMenuItem(
                      value: 'delete',
                      child: Text('Delete entry'),
                    ),
                  ],
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
