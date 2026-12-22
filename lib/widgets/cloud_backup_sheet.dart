import 'package:flutter/material.dart';
import 'package:intl/intl.dart';
import '../controllers/cloud_backup_controller.dart';
import '../services/service_locator.dart';
import '../theme/app_theme.dart';
import 'app_spacers.dart';
import 'google_sync_progress_dialog.dart';

class CloudBackupSheet extends StatefulWidget {
  const CloudBackupSheet({super.key});

  static Future<void> show(BuildContext context) {
    return showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
      builder: (_) => const CloudBackupSheet(),
    );
  }

  @override
  State<CloudBackupSheet> createState() => _CloudBackupSheetState();
}

class _CloudBackupSheetState extends State<CloudBackupSheet> {
  late final CloudBackupController _controller;
  static final DateFormat _dateFormat = DateFormat('d MMM yyyy, h:mm a');

  @override
  void initState() {
    super.initState();
    _controller = getIt<CloudBackupController>();
  }

  Future<void> _run(
    Future<bool> Function() action, {
    required String successMessage,
    String? progressMessage,
  }) async {
    if (progressMessage != null) {
      GoogleSyncProgressDialog.show(context, message: progressMessage);
    }
    try {
      final success = await action();
      if (!mounted) return;
      if (progressMessage != null) {
        GoogleSyncProgressDialog.dismiss(context);
      }
      if (success) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text(successMessage)),
        );
      }
    } catch (_) {
      if (mounted && progressMessage != null) {
        GoogleSyncProgressDialog.dismiss(context);
      }
      rethrow;
    }
  }

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: EdgeInsets.fromLTRB(
        24,
        12,
        24,
        MediaQuery.paddingOf(context).bottom + 24,
      ),
      decoration: BoxDecoration(
        color: AppTheme.surface(context),
        borderRadius: const BorderRadius.vertical(top: Radius.circular(24)),
        border: Border(
          top: BorderSide(color: AppTheme.borderColor(context)),
        ),
      ),
      child: ListenableBuilder(
        listenable: _controller,
        builder: (context, _) {
          return Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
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
                  Icon(
                    Icons.cloud_sync_outlined,
                    color: AppTheme.primaryAccentColor(context),
                    size: 22,
                  ),
                  const HGapSm(),
                  Text(
                    'Cloud Backup',
                    style: AppTheme.headingSmall.copyWith(
                      fontWeight: FontWeight.bold,
                    ),
                  ),
                ],
              ),
              const VGapSm(),
              Text(
                'Back up your local data to Google Drive and restore it on any device.',
                style: AppTheme.bodyMedium.copyWith(
                  color: AppTheme.textSecondaryColor(context),
                  fontSize: 12.5,
                ),
              ),
              const VGapLg(),
              if (_controller.isCheckingAuth)
                Center(
                  child: CircularProgressIndicator(
                    color: AppTheme.primaryColor,
                  ),
                )
              else if (!_controller.isSignedIn)
                _buildSignIn(context)
              else
                _buildSignedIn(context),
              if (_controller.errorMessage != null) ...[
                const VGapMd(),
                Text(
                  _controller.errorMessage!,
                  style: TextStyle(color: AppTheme.errorColor, fontSize: 12),
                ),
              ],
            ],
          );
        },
      ),
    );
  }

  Widget _buildSignIn(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Text(
          'Sign in with Google to enable Drive backup.',
          style: AppTheme.bodySmall.copyWith(
            color: AppTheme.textSecondaryColor(context),
          ),
        ),
        const VGapMd(),
        SizedBox(
          height: AppTheme.buttonHeight,
          child: ElevatedButton.icon(
            onPressed: _controller.isSigningIn
                ? null
                : () => _run(
                      _controller.signIn,
                      successMessage: 'Signed in with Google.',
                      progressMessage: 'Connecting to Google...',
                    ),
            icon: const Icon(Icons.login_rounded, size: 18),
            label: Text(
              _controller.isSigningIn ? 'Signing in...' : 'Sign in with Google',
            ),
          ),
        ),
      ],
    );
  }

  Widget _buildSignedIn(BuildContext context) {
    final lastBackup = _controller.lastBackupDate;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Row(
          children: [
            Icon(
              Icons.account_circle_rounded,
              color: AppTheme.primaryAccentColor(context),
              size: 34,
            ),
            const HGapSm(),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    _controller.displayName?.isNotEmpty == true
                        ? _controller.displayName!
                        : 'Google Account',
                    style: AppTheme.bodyMedium.copyWith(
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                  Text(
                    _controller.userEmail ?? '',
                    style: AppTheme.bodySmall.copyWith(
                      color: AppTheme.textSecondaryColor(context),
                      fontSize: 11,
                    ),
                  ),
                ],
              ),
            ),
          ],
        ),
        const VGapMd(),
        Text(
          lastBackup != null
              ? 'Last backup: ${_dateFormat.format(lastBackup)}'
              : 'No backup uploaded yet.',
          style: AppTheme.bodySmall.copyWith(
            color: AppTheme.textSecondaryColor(context),
            fontSize: 11.5,
          ),
        ),
        const VGapMd(),
        SizedBox(
          width: double.infinity,
          child: ElevatedButton.icon(
            style: ElevatedButton.styleFrom(
              minimumSize: const Size.fromHeight(48),
            ),
            onPressed: _controller.isBusy
                ? null
                : () => _run(
                      () => _controller.backupToDrive(),
                      successMessage: 'Backup uploaded to Google Drive.',
                      progressMessage: 'Backing up to Drive...',
                    ),
            icon: const Icon(Icons.cloud_upload_outlined, size: 18),
            label: Text(_controller.isSyncing ? 'Backing up...' : 'Back Up Now'),
          ),
        ),
        const VGapSm(),
        SizedBox(
          width: double.infinity,
          child: OutlinedButton.icon(
            style: OutlinedButton.styleFrom(
              minimumSize: const Size.fromHeight(48),
            ),
            onPressed: _controller.isBusy
                ? null
                : () => _run(
                      _controller.restoreFromDrive,
                      successMessage: 'Backup restored from Google Drive.',
                      progressMessage: 'Restoring from Drive...',
                    ),
            icon: const Icon(Icons.cloud_download_outlined, size: 18),
            label: Text(_controller.isRestoring ? 'Restoring...' : 'Restore from Drive'),
          ),
        ),
        const VGapSm(),
        Row(
          children: [
            Expanded(
              child: TextButton.icon(
                onPressed: _controller.isBusy
                    ? null
                    : () async {
                        await _controller.signOut();
                      },
                icon: const Icon(Icons.logout_rounded, size: 17),
                label: const Text('Sign Out'),
              ),
            ),
            Expanded(
              child: TextButton.icon(
                onPressed: _controller.isBusy
                    ? null
                    : () async {
                        final confirmed = await showDialog<bool>(
                          context: context,
                          builder: (dialogContext) => AlertDialog(
                            backgroundColor: AppTheme.surface(dialogContext),
                            title: const Text('Delete Drive Backup?'),
                            content: const Text(
                              'This removes the cloud backup for this account. Local data is not affected.',
                            ),
                            actions: [
                              TextButton(
                                onPressed: () => Navigator.pop(dialogContext, false),
                                child: const Text('Cancel'),
                              ),
                              TextButton(
                                onPressed: () => Navigator.pop(dialogContext, true),
                                child: Text(
                                  'Delete',
                                  style: TextStyle(color: AppTheme.errorColor),
                                ),
                              ),
                            ],
                          ),
                        );
                        if (confirmed == true) {
                          await _run(
                            _controller.deleteBackup,
                            successMessage: 'Drive backup deleted.',
                          );
                        }
                      },
                icon: Icon(
                  Icons.delete_outline_rounded,
                  size: 17,
                  color: AppTheme.errorColor,
                ),
                label: Text(
                  'Delete Backup',
                  style: TextStyle(color: AppTheme.errorColor),
                ),
              ),
            ),
          ],
        ),
      ],
    );
  }
}
