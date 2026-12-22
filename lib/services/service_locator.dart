import 'package:get_it/get_it.dart';
import 'activity_service.dart';
import 'check_in_service.dart';
import 'note_service.dart';
import 'budget_service.dart';
import 'notification_service.dart';
import 'water_service.dart';
import 'fasting_service.dart';
import 'hour_log_service.dart';
import 'sticky_reminder_service.dart';
import 'rule_secret_service.dart';
import 'settings_service.dart';
import 'day_plan_service.dart';
import 'pomodoro_history_service.dart';
import 'data_export_service.dart';
import 'database_backup_service.dart';
import 'google_auth_service.dart';
import 'google_drive_service.dart';
import '../controllers/cloud_backup_controller.dart';

final GetIt getIt = GetIt.instance;

void setupLocator() {
  getIt.registerLazySingleton<ActivityService>(() => ActivityService());
  getIt.registerLazySingleton<CheckInService>(() => CheckInService());
  getIt.registerLazySingleton<NoteService>(() => NoteService());
  getIt.registerLazySingleton<BudgetService>(() => BudgetService());
  getIt.registerLazySingleton<NotificationService>(() => NotificationService());
  getIt.registerLazySingleton<WaterService>(() => WaterService());
  getIt.registerLazySingleton<FastingService>(() => FastingService());
  getIt.registerLazySingleton<HourLogService>(() => HourLogService());
  getIt.registerLazySingleton<StickyReminderService>(() => StickyReminderService());
  getIt.registerLazySingleton<RuleSecretService>(() => RuleSecretService());
  getIt.registerLazySingleton<SettingsService>(() => SettingsService());
  getIt.registerLazySingleton<DayPlanService>(() => DayPlanService());
  getIt.registerLazySingleton<PomodoroHistoryService>(() => PomodoroHistoryService());
  getIt.registerLazySingleton<DataExportService>(() => DataExportService());
  getIt.registerLazySingleton<DatabaseBackupService>(() => DatabaseBackupService());
  getIt.registerLazySingleton<GoogleAuthService>(() => GoogleAuthService());
  getIt.registerLazySingleton<GoogleDriveService>(
    () => GoogleDriveService(getIt<GoogleAuthService>()),
  );
  getIt.registerLazySingleton<CloudBackupController>(
    () => CloudBackupController(
      authService: getIt<GoogleAuthService>(),
      driveService: getIt<GoogleDriveService>(),
      backupService: getIt<DatabaseBackupService>(),
      settingsService: getIt<SettingsService>(),
    ),
  );
}
