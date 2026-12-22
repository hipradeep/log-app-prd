import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:log/core/core_ui.dart';

import '../controllers/udhar_controller.dart';
import '../models/contact.dart';
import '../widgets/confirm_delete_dialog.dart';
import '../widgets/contact_avatar.dart';

class AddContactScreen extends StatefulWidget {
  final Contact? existingContact;

  const AddContactScreen({super.key, this.existingContact});

  static Future<void> navigate(
    BuildContext context, {
    Contact? existingContact,
  }) {
    return Navigator.of(context).push<void>(
      MaterialPageRoute(
        builder: (_) => AddContactScreen(existingContact: existingContact),
      ),
    );
  }

  @override
  State<AddContactScreen> createState() => _AddContactScreenState();
}

class _AddContactScreenState extends State<AddContactScreen> {
  final _formKey = GlobalKey<FormState>();
  final _nameController = TextEditingController();
  final _phoneController = TextEditingController();
  final _upiController = TextEditingController();

  late final UdharController _controller;
  late int _avatarColorIndex;
  bool _isSaving = false;
  bool _isDeleting = false;

  bool get _isEditing => widget.existingContact != null;

  @override
  void initState() {
    super.initState();
    _controller = UdharController();
    final existing = widget.existingContact;
    _nameController.text = existing?.name ?? '';
    _phoneController.text = existing?.phone ?? '';
    _upiController.text = existing?.upiId ?? '';
    _avatarColorIndex = existing?.avatarColorIndex ?? 0;
  }

  @override
  void dispose() {
    _nameController.dispose();
    _phoneController.dispose();
    _upiController.dispose();
    _controller.dispose();
    super.dispose();
  }

  Future<void> _save() async {
    if (!_formKey.currentState!.validate()) return;
    setState(() => _isSaving = true);
    try {
      final existing = widget.existingContact;
      if (existing == null) {
        await _controller.createContact(
          name: _nameController.text,
          phone: _phoneController.text,
          upiId: _upiController.text,
          avatarColorIndex: _avatarColorIndex,
        );
      } else {
        await _controller.updateContact(
          Contact(
            id: existing.id,
            name: _nameController.text,
            phone: _phoneController.text,
            upiId: _upiController.text,
            avatarColorIndex: _avatarColorIndex,
            createdAt: existing.createdAt,
          ),
        );
      }
      if (!mounted) return;
      AppToast.show(
        context: context,
        message: _isEditing ? 'Contact updated' : 'Contact added',
      );
      Navigator.of(context).pop();
    } catch (error) {
      if (!mounted) return;
      setState(() => _isSaving = false);
      AppToast.show(
        context: context,
        message: 'Could not save contact: $error',
        backgroundColor: AppTheme.errorColor,
      );
    }
  }

  Future<void> _delete() async {
    final existing = widget.existingContact;
    if (existing == null) return;
    final confirmed = await showConfirmDeleteDialog(
      context,
      title: 'Delete contact?',
      message: 'All ledger entries for ${existing.name} will also be removed.',
    );
    if (!confirmed || !mounted) return;

    setState(() => _isDeleting = true);
    try {
      await _controller.deleteContact(existing.id);
      if (!mounted) return;
      AppToast.show(
        context: context,
        message: 'Contact deleted',
        backgroundColor: AppTheme.errorColor,
      );
      Navigator.of(context).pop();
    } catch (error) {
      if (!mounted) return;
      setState(() => _isDeleting = false);
      AppToast.show(
        context: context,
        message: 'Could not delete contact: $error',
        backgroundColor: AppTheme.errorColor,
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    return FullScreenPage(
      title: _isEditing ? 'Edit contact' : 'New contact',
      showBackButton: true,
      isScrollable: true,
      actions: [
        if (_isEditing)
          IconButton(
            onPressed: _isDeleting ? null : _delete,
            icon: const Icon(Icons.delete_outline_rounded),
            color: AppTheme.errorColor,
            tooltip: 'Delete contact',
          ),
      ],
      children: [
        Form(
          key: _formKey,
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Center(
                child: ContactAvatar(
                  contact: Contact(
                    id: '',
                    name: _nameController.text,
                    avatarColorIndex: _avatarColorIndex,
                    createdAt: DateTime.now(),
                  ),
                  size: 64,
                ),
              ),
              const VGapLg(),
              TextFormField(
                controller: _nameController,
                textInputAction: TextInputAction.next,
                textCapitalization: TextCapitalization.words,
                autofillHints: const [AutofillHints.name],
                inputFormatters: [LengthLimitingTextInputFormatter(40)],
                autofocus: !_isEditing,
                decoration: const InputDecoration(
                  labelText: 'Name',
                  hintText: 'Friend, family, colleague...',
                ),
                onChanged: (_) => setState(() {}),
                validator: (value) {
                  if ((value ?? '').trim().isEmpty) return 'Enter a name';
                  return null;
                },
              ),
              const VGapMd(),
              TextFormField(
                controller: _phoneController,
                keyboardType: TextInputType.phone,
                textInputAction: TextInputAction.next,
                autofillHints: const [AutofillHints.telephoneNumber],
                inputFormatters: [
                  FilteringTextInputFormatter.allow(RegExp(r'[0-9+\-() ]')),
                  LengthLimitingTextInputFormatter(16),
                ],
                decoration: const InputDecoration(
                  labelText: 'Phone',
                  hintText: 'Optional',
                ),
                validator: (value) {
                  final text = (value ?? '').trim();
                  if (text.isEmpty) return null;
                  final digits = text.replaceAll(RegExp(r'[^0-9]'), '');
                  if (digits.length < 7 || digits.length > 15) {
                    return 'Enter a valid phone number';
                  }
                  return null;
                },
              ),
              const VGapMd(),
              TextFormField(
                controller: _upiController,
                keyboardType: TextInputType.emailAddress,
                textInputAction: TextInputAction.done,
                autocorrect: false,
                enableSuggestions: false,
                textCapitalization: TextCapitalization.none,
                autofillHints: const [AutofillHints.email],
                inputFormatters: [
                  FilteringTextInputFormatter.deny(RegExp(r'\s')),
                  LengthLimitingTextInputFormatter(60),
                ],
                decoration: const InputDecoration(
                  labelText: 'UPI ID',
                  hintText: 'name@bank',
                ),
                validator: (value) {
                  final text = (value ?? '').trim();
                  if (text.isEmpty) return null;
                  final isValid = RegExp(
                    r'^[a-zA-Z0-9._\-]{2,}@[a-zA-Z]{2,}$',
                  ).hasMatch(text);
                  if (!isValid) return 'Enter a valid UPI ID (name@bank)';
                  return null;
                },
              ),
              const VGapLg(),
              Text(
                'Avatar tint',
                style: AppTheme.bodyMedium.copyWith(
                  color: AppTheme.textSecondaryColor(context),
                ),
              ),
              const VGapSm(),
              Wrap(
                spacing: AppTheme.spacingSm,
                runSpacing: AppTheme.spacingSm,
                children: List.generate(contactTintCount, (index) {
                  final selected = index == _avatarColorIndex;
                  final tint = contactTint(index);
                  return InkWell(
                    onTap: () => setState(() => _avatarColorIndex = index),
                    borderRadius: BorderRadius.circular(20),
                    child: Container(
                      width: 34,
                      height: 34,
                      decoration: BoxDecoration(
                        color: tint.withValues(alpha: 0.18),
                        shape: BoxShape.circle,
                        border: Border.all(
                          color: selected ? tint : tint.withValues(alpha: 0.35),
                          width: selected ? 2 : 1,
                        ),
                      ),
                      child: selected
                          ? Icon(Icons.check_rounded, size: 16, color: tint)
                          : null,
                    ),
                  );
                }),
              ),
              const VGapLg(),
              SizedBox(
                height: 48,
                width: double.infinity,
                child: FilledButton.icon(
                  onPressed: _isSaving ? null : _save,
                  icon: _isSaving
                      ? const SizedBox(
                          width: 16,
                          height: 16,
                          child: CircularProgressIndicator(strokeWidth: 2),
                        )
                      : const Icon(Icons.check_rounded, size: 18),
                  label: Text(_isEditing ? 'Save changes' : 'Add contact'),
                ),
              ),
            ],
          ),
        ),
      ],
    );
  }
}
