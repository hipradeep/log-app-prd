import 'package:flutter/material.dart';

import '../theme/app_theme.dart';

Future<bool> showConfirmDeleteDialog(
  BuildContext context, {
  required String title,
  required String message,
}) async {
  final result = await showDialog<bool>(
    context: context,
    builder: (context) => AlertDialog(
      backgroundColor: AppTheme.surface(context),
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(AppTheme.defaultBorderRadius),
      ),
      title: Text(
        title,
        style: AppTheme.headingSmall.copyWith(
          color: AppTheme.textPrimaryColor(context),
        ),
      ),
      content: Text(
        message,
        style: AppTheme.bodyMedium.copyWith(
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
          child: const Text(
            'Delete',
            style: TextStyle(color: AppTheme.errorColor, fontWeight: FontWeight.w600),
          ),
        ),
      ],
    ),
  );
  return result ?? false;
}
