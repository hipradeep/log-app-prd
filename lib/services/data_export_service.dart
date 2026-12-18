import 'dart:convert';
import 'dart:io';
import 'package:file_picker/file_picker.dart';
import 'package:path_provider/path_provider.dart';
import 'package:sqflite/sqflite.dart' show ConflictAlgorithm;
import 'database_service.dart';
import 'hive_service.dart';

class DataExportResult {
  final String filePath;
  final int totalRecords;

  const DataExportResult({
    required this.filePath,
    required this.totalRecords,
  });
}

/// Exports all offline data (SQLite + Hive) to a JSON backup file.
///
/// This is the local-file counterpart of Firebase DataExportService. The
/// Google Drive backup payload in Phase 6 reuses the same collections shape.
class DataExportService {
  static Future<List<Map<String, dynamic>>> _tableRows(String table) async {
    final db = await DatabaseService.instance.database;
    final rows = await db.query(table);
    return rows.map((r) => Map<String, dynamic>.from(r)).toList();
  }

  static List<Map<String, dynamic>> _hiveRows(dynamic box) {
    try {
      final result = <Map<String, dynamic>>[];
      for (final key in box.keys) {
        final value = box.get(key);
        final map = value is Map
            ? Map<String, dynamic>.from(value)
            : <String, dynamic>{'value': value};
        map['id'] = key.toString();
        result.add(map);
      }
      return result;
    } catch (_) {
      return <Map<String, dynamic>>[];
    }
  }

  static Map<String, dynamic> _hiveObject(dynamic box, dynamic key) {
    try {
      final value = box.get(key);
      if (value is Map) return Map<String, dynamic>.from(value);
      if (value == null) return <String, dynamic>{};
      return {'value': value};
    } catch (_) {
      return <String, dynamic>{};
    }
  }

  static Future<Map<String, dynamic>> exportAllToJson() async {
    final collections = <String, dynamic>{};

    collections['budgets'] = await _tableRows('budgets');
    collections['transactions'] = await _tableRows('transactions');
    collections['activities'] = await _tableRows('activities');
    collections['tasks'] = await _tableRows('tasks');
    collections['checkins'] = await _tableRows('check_ins');
    collections['pomodoro_sessions'] = await _tableRows('pomodoro_sessions');
    collections['day_plans'] = await _tableRows('day_plans');
    collections['profile'] = await _tableRows('user_profile');
    collections['app_settings'] = await _tableRows('app_settings');
    collections['sync_metadata'] = await _tableRows('sync_metadata');
    collections['notes'] = _hiveRows(HiveService.notesBox);
    collections['water_logs'] = _hiveRows(HiveService.waterLogsBox);
    collections['metadata'] = {
      'budget_settings': await _tableRows('budget_settings'),
      'water_settings': _hiveObject(HiveService.waterSettingsBox, 'settings'),
    };

    return {
      'version': 1,
      'schemaVersion': 7,
      'exportedAt': DateTime.now().toIso8601String(),
      'collections': collections,
    };
  }

  static Future<DataExportResult> exportAllData() async {    final exportData = await exportAllToJson();
    final collections = exportData['collections'] as Map<String, dynamic>;

    var totalRecords = 0;
    for (final value in collections.values) {
      if (value is List) totalRecords += value.length;
      if (value is Map) {
        for (final nested in value.values) {
          if (nested is List) totalRecords += nested.length;
          if (nested is Map && nested.isNotEmpty) totalRecords += 1;
        }
      }
    }

    final jsonString = const JsonEncoder.withIndent('  ').convert(exportData);
    final timestamp = DateTime.now()
        .toIso8601String()
        .replaceAll(':', '-')
        .split('.')
        .first;
    final fileName = 'log_offline_backup_$timestamp.json';
    final file = await _writeBackupFile(fileName, jsonString);

    return DataExportResult(filePath: file.path, totalRecords: totalRecords);
  }

  static const Map<String, String> _tableCollections = {
    'budgets': 'budgets',
    'activities': 'activities',
    'tasks': 'tasks',
    'checkins': 'check_ins',
    'transactions': 'transactions',
    'pomodoro_sessions': 'pomodoro_sessions',
    'day_plans': 'day_plans',
    'profile': 'user_profile',
    'app_settings': 'app_settings',
    'sync_metadata': 'sync_metadata',
  };

  static Future<void> clearAllData() async {
    await DatabaseService.instance.runWithoutNotifications(() async {
      final db = await DatabaseService.instance.database;
      await db.transaction((txn) async {
        for (final table in _tableCollections.values.toList().reversed) {
          await txn.delete(table);
        }
        await txn.delete('budget_settings');
      });
      await HiveService.notesBox.clear();
      await HiveService.waterLogsBox.clear();
      await HiveService.waterSettingsBox.clear();
    });
  }

  static Future<void> importAllFromJson(Map<String, dynamic> data) async {
    final rawCollections = data['collections'];
    if (rawCollections is! Map) {
      throw const FormatException('Invalid backup: missing collections');
    }
    final collections = Map<String, dynamic>.from(rawCollections);
    await DatabaseService.instance.runWithoutNotifications(() async {
      final db = await DatabaseService.instance.database;

    await db.transaction((txn) async {
      final tables = _tableCollections.values.toList().reversed;
      for (final table in tables) {
        await txn.delete(table);
      }
      await txn.delete('budget_settings');

      for (final entry in _tableCollections.entries) {
        final rows = collections[entry.key];
        if (rows is! List) continue;
        for (final row in rows) {
          if (row is Map) {
            await txn.insert(
              entry.value,
              Map<String, dynamic>.from(row),
              conflictAlgorithm: ConflictAlgorithm.replace,
            );
          }
        }
      }

      final metadata = collections['metadata'];
      if (metadata is Map) {
        final budgetSettings = metadata['budget_settings'];
        if (budgetSettings is List) {
          for (final row in budgetSettings) {
            if (row is Map) {
              await txn.insert(
                'budget_settings',
                Map<String, dynamic>.from(row),
                conflictAlgorithm: ConflictAlgorithm.replace,
              );
            }
          }
        }
      }
    });

    await _restoreHiveBox(HiveService.notesBox, collections['notes']);
    await _restoreHiveBox(HiveService.waterLogsBox, collections['water_logs']);

      final metadata = collections['metadata'];
      if (metadata is Map) {
        final waterSettings = metadata['water_settings'];
        if (waterSettings is Map && waterSettings.isNotEmpty) {
          await HiveService.waterSettingsBox.put(
            'settings',
            Map<String, dynamic>.from(waterSettings),
          );
        }
      }
    });
  }

  static Future<void> _restoreHiveBox(dynamic box, dynamic rows) async {
    if (rows is! List) return;
    await box.clear();
    for (final row in rows) {
      if (row is! Map) continue;
      final map = Map<String, dynamic>.from(row);
      final id = (map.remove('id') ?? map.remove('key') ?? '').toString();
      if (id.isEmpty) continue;
      await box.put(id, map);
    }
  }

  static Future<bool> importFromFile() async {
    final result = await FilePicker.platform.pickFiles(
      type: FileType.custom,
      allowedExtensions: ['json'],
      allowMultiple: false,
      withData: true,
    );
    if (result == null || result.files.isEmpty) return false;

    final file = result.files.single;
    String content;
    if (file.bytes != null && file.bytes!.isNotEmpty) {
      content = utf8.decode(file.bytes!);
    } else if (file.path != null) {
      content = await File(file.path!).readAsString();
    } else {
      return false;
    }

    var cleaned = content.trim();
    if (cleaned.startsWith('\uFEFF')) {
      cleaned = cleaned.substring(1).trim();
    }

    final decoded = jsonDecode(cleaned);
    if (decoded is! Map) {
      throw const FormatException('Invalid backup file');
    }
    await importAllFromJson(Map<String, dynamic>.from(decoded));
    return true;
  }

  static Future<File> _writeBackupFile(String fileName, String jsonString) async {
    try {
      final externalDir = await getExternalStorageDirectory();
      if (externalDir != null) {
        final logDir = Directory('${externalDir.path}/log');
        if (!await logDir.exists()) {
          await logDir.create(recursive: true);
        }
        final file = File('${logDir.path}/$fileName');
        await file.writeAsString(jsonString);
        return file;
      }
    } catch (_) {
      // Fall through to app documents storage.
    }

    final appDir = await getApplicationDocumentsDirectory();
    final logDir = Directory('${appDir.path}/log');
    if (!await logDir.exists()) {
      await logDir.create(recursive: true);
    }
    final file = File('${logDir.path}/$fileName');
    await file.writeAsString(jsonString);
    return file;
  }
}
