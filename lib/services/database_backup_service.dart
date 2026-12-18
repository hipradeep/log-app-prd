import 'data_export_service.dart';

/// Offline backup facade used by local backup and Google Drive sync.
///
/// Serializes the complete local SQLite + Hive state to JSON and restores it
/// transactionally through [DataExportService].
class DatabaseBackupService {
  Future<Map<String, dynamic>> exportAllToJson() =>
      DataExportService.exportAllToJson();

  Future<void> importAllFromJson(Map<String, dynamic> data) =>
      DataExportService.importAllFromJson(data);

  Future<String?> exportToFile() async {
    final result = await DataExportService.exportAllData();
    return result.filePath;
  }

  Future<bool> importFromFile() => DataExportService.importFromFile();
}
