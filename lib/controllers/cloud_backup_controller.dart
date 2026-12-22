import 'dart:async';
import 'package:flutter/foundation.dart';
import 'package:flutter/widgets.dart';
import 'package:google_sign_in/google_sign_in.dart';
import 'package:hive_flutter/hive_flutter.dart';
import '../services/google_auth_service.dart';
import '../services/google_drive_service.dart';
import '../services/database_backup_service.dart';
import '../services/database_service.dart';
import '../services/data_export_service.dart';
import '../services/hive_service.dart';
import '../services/settings_service.dart';

/// Coordinates Google Sign-In and Drive backup for log_app_offline.
class CloudBackupController extends ChangeNotifier with WidgetsBindingObserver {
  final GoogleAuthService _authService;
  final GoogleDriveService _driveService;
  final DatabaseBackupService _backupService;
  final SettingsService _settingsService;

  bool _isSigningIn = false;
  bool _isSyncing = false;
  bool _isRestoring = false;
  bool _isDeleting = false;
  bool _isCheckingAuth = true;
  String? _errorMessage;
  DateTime? _lastBackupDate;
  GoogleSignInAccount? _account;
  bool _disposed = false;
  Timer? _debounceTimer;
  StreamSubscription<String>? _dbChangeSubscription;
  final List<StreamSubscription<BoxEvent>> _hiveSubscriptions = [];
  static const Duration _debounceDuration = Duration(seconds: 5);

  factory CloudBackupController({
    GoogleAuthService? authService,
    GoogleDriveService? driveService,
    DatabaseBackupService? backupService,
    SettingsService? settingsService,
  }) {
    final auth = authService ?? GoogleAuthService();
    return CloudBackupController._(
      auth,
      driveService ?? GoogleDriveService(auth),
      backupService ?? DatabaseBackupService(),
      settingsService ?? SettingsService(),
    );
  }

  CloudBackupController._(
    this._authService,
    this._driveService,
    this._backupService,
    this._settingsService,
  ) {
    WidgetsBinding.instance.addObserver(this);
    _startChangeListeners();
    unawaited(init());
  }

  void _startChangeListeners() {
    _dbChangeSubscription = DatabaseService.instance.onDataChanged.listen((_) {
      _scheduleDebouncedBackup();
    });

    for (final box in [
      HiveService.notesBox,
      HiveService.waterLogsBox,
      HiveService.waterSettingsBox,
    ]) {
      _hiveSubscriptions.add(
        box.watch().listen((_) {
          if (DatabaseService.instance.isSuppressingNotifications) return;
          _scheduleDebouncedBackup();
        }),
      );
    }
  }

  void _scheduleDebouncedBackup() {
    if (_disposed || !isSignedIn || _isRestoring || _isDeleting) return;
    _debounceTimer?.cancel();
    _debounceTimer = Timer(_debounceDuration, () {
      if (!_disposed && isSignedIn && !_isRestoring && !_isDeleting && !_isSyncing) {
        unawaited(backupToDrive(silent: true));
      }
    });
  }

  bool get isSigningIn => _isSigningIn;
  bool get isSyncing => _isSyncing;
  bool get isRestoring => _isRestoring;
  bool get isDeleting => _isDeleting;
  bool get isCheckingAuth => _isCheckingAuth;
  bool get isBusy =>
      _isSigningIn || _isSyncing || _isRestoring || _isDeleting;
  bool get isSignedIn =>
      _account != null || _authService.isSignedIn;
  String? get userEmail =>
      _account?.email ?? _authService.currentUser?.email;
  String? get displayName =>
      _account?.displayName ?? _authService.currentUser?.displayName;
  String? get photoUrl =>
      _account?.photoUrl ?? _authService.currentUser?.photoUrl;
  String? get errorMessage => _errorMessage;
  DateTime? get lastBackupDate => _lastBackupDate;

  Future<void> init() async {
    try {
      final account = await _authService.signInSilently();
      if (account != null) {
        _account = account;
        await _syncProfileFromGoogle(account);
        await _fetchLastBackupTime();
      }
    } catch (_) {
      // Silent auth failure is non-fatal.
    } finally {
      _isCheckingAuth = false;
      _notify();
    }
  }

  Future<void> _fetchLastBackupTime() async {
    try {
      final timestamp = await _driveService.getLastBackupTimestamp();
      if (timestamp != null) {
        _lastBackupDate = timestamp;
        _notify();
      }
    } catch (_) {
      // Ignore network/auth errors while refreshing timestamp.
    }
  }

  Future<bool> signIn() async {
    _isSigningIn = true;
    _errorMessage = null;
    _notify();
    try {
      final account = await _authService.signIn();
      if (account == null) {
        _errorMessage = 'No Google account selected.';
        return false;
      }
      _account = account;
      await _handlePostSignIn(account);
      await _fetchLastBackupTime();
      return true;
    } catch (e) {
      _errorMessage = e.toString().replaceFirst('Exception: ', '');
      return false;
    } finally {
      _isSigningIn = false;
      _notify();
    }
  }

  Future<void> _handlePostSignIn(GoogleSignInAccount account) async {
    final newEmail = account.email.trim().toLowerCase();
    final activeEmail =
        await _settingsService.getSyncValue('active_account_email');
    final normalizedActive = activeEmail?.trim().toLowerCase();

    if (normalizedActive == null || normalizedActive.isEmpty) {
      final cloudBackup = await _driveService.restoreDatabase();
      if (cloudBackup != null) {
        await _backupService.importAllFromJson(cloudBackup);
      }
    } else if (normalizedActive != newEmail) {
      final cloudBackup = await _driveService.restoreDatabase();
      if (cloudBackup != null) {
        await _backupService.importAllFromJson(cloudBackup);
      } else {
        await DataExportService.clearAllData();
      }
    }

    await _settingsService.setSyncValue('active_account_email', newEmail);
    await _syncProfileFromGoogle(account);
  }

  Future<void> _syncProfileFromGoogle(GoogleSignInAccount account) async {
    try {
      final profile = await _settingsService.getUserProfile();
      final googleName = (account.displayName ?? '').trim();
      final googleEmail = account.email.trim();
      final googlePhoto = account.photoUrl;

      final updated = profile.copyWith(
        name: googleName.isNotEmpty ? googleName : profile.name,
        email: googleEmail.isNotEmpty ? googleEmail : profile.email,
        photoUrl: googlePhoto ?? profile.photoUrl,
      );

      await DatabaseService.instance.runWithoutNotifications(
        () => _settingsService.saveUserProfile(updated),
      );
    } catch (e) {
      debugPrint('[CloudBackupController] Profile sync failed: $e');
    }
  }

  Future<bool> backupToDrive({bool silent = false}) async {
    if (!isSignedIn || _isSyncing) return false;
    _isSyncing = true;
    if (!silent) _errorMessage = null;
    _notify();
    try {
      final payload = await _backupService.exportAllToJson();
      await _driveService.backupDatabase(payload);
      _lastBackupDate = DateTime.now();
      await _settingsService.setSyncValue(
        'last_backup_at',
        _lastBackupDate!.toIso8601String(),
      );
      return true;
    } catch (e) {
      if (!silent) {
        _errorMessage = 'Cloud backup failed: $e';
      }
      return false;
    } finally {
      _isSyncing = false;
      _notify();
    }
  }

  Future<bool> restoreFromDrive() async {
    if (!isSignedIn || _isRestoring) return false;
    _debounceTimer?.cancel();
    _isRestoring = true;
    _errorMessage = null;
    _notify();
    try {
      final data = await _driveService.restoreDatabase();
      if (data == null) {
        _errorMessage = 'No existing backup found in your Google Drive.';
        return false;
      }
      await _backupService.importAllFromJson(data);
      await _settingsService.setSyncValue(
        'active_account_email',
        (userEmail ?? '').trim().toLowerCase(),
      );
      return true;
    } catch (e) {
      _errorMessage = 'Cloud restore failed: $e';
      return false;
    } finally {
      _isRestoring = false;
      _notify();
    }
  }

  Future<bool> deleteBackup() async {
    if (!isSignedIn || _isDeleting) return false;
    _debounceTimer?.cancel();
    _isDeleting = true;
    _errorMessage = null;
    _notify();
    try {
      await _driveService.deleteBackup();
      _lastBackupDate = null;
      await _settingsService.removeSyncValue('last_backup_at');
      return true;
    } catch (e) {
      _errorMessage = 'Failed to delete Drive backup: $e';
      return false;
    } finally {
      _isDeleting = false;
      _notify();
    }
  }

  Future<void> signOut() async {
    _debounceTimer?.cancel();
    if (isSignedIn) {
      await backupToDrive(silent: true);
    }
    try {
      await _authService.signOut();
    } finally {
      try {
        await DataExportService.clearAllData();
      } catch (e) {
        _errorMessage = 'Signed out, but failed to clear local data: $e';
      }
      _account = null;
      _lastBackupDate = null;
      _notify();
    }
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.paused && isSignedIn && !_isSyncing) {
      _debounceTimer?.cancel();
      unawaited(backupToDrive(silent: true));
    }
  }

  void _notify() {
    if (!_disposed) notifyListeners();
  }

  @override
  void dispose() {
    _disposed = true;
    _debounceTimer?.cancel();
    _dbChangeSubscription?.cancel();
    for (final sub in _hiveSubscriptions) {
      sub.cancel();
    }
    _hiveSubscriptions.clear();
    WidgetsBinding.instance.removeObserver(this);
    super.dispose();
  }
}
