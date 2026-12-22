import 'dart:convert';
import 'package:sqflite/sqflite.dart' show ConflictAlgorithm;
import '../models/fasting_entry.dart';
import '../services/database_service.dart';
import '../utils/db_stream_utils.dart';
import '../utils/id_utils.dart';

/// Offline replacement for the Firestore-backed FastingService.
///
/// Fasting logs live in the SQLite `fasting_entries` table; the goal hours
/// setting is stored as JSON under `app_settings['fasting_settings']`.
class FastingService {
  static const String _settingsKey = 'fasting_settings';
  static const String _source = 'fasting';

  Stream<List<FastingEntry>> getFastingLogsStream() =>
      DbStreamUtils.watch(getAllLogs, sources: {_source});

  Stream<FastingSettings> getFastingSettingsStream() =>
      DbStreamUtils.watch(getSettings, sources: {_source});

  Future<List<FastingEntry>> getAllLogs() async {
    final db = await DatabaseService.instance.database;
    final rows = await db.query('fasting_entries', orderBy: 'startTime DESC');
    return rows.map(FastingEntry.fromMap).toList();
  }

  Future<FastingSettings> getSettings() async {
    final db = await DatabaseService.instance.database;
    final rows = await db.query(
      'app_settings',
      where: 'key = ?',
      whereArgs: [_settingsKey],
      limit: 1,
    );
    if (rows.isEmpty) return const FastingSettings();
    try {
      final decoded = jsonDecode(rows.first['value'] as String);
      if (decoded is Map) {
        return FastingSettings.fromJson(Map<String, dynamic>.from(decoded));
      }
    } catch (_) {
      // Fall through to defaults on malformed data.
    }
    return const FastingSettings();
  }

  Future<void> startFast(int goalHours, {DateTime? startTime}) async {
    final db = await DatabaseService.instance.database;
    final entry = FastingEntry(
      id: IdUtils.generateId(),
      startTime: startTime ?? DateTime.now(),
      goalHours: goalHours,
    );
    await db.insert('fasting_entries', entry.toMap());
    DatabaseService.instance.notifyDataChanged(_source);
  }

  Future<void> endFast(String id, {DateTime? endTime}) async {
    final db = await DatabaseService.instance.database;
    await db.update(
      'fasting_entries',
      {'endTime': (endTime ?? DateTime.now()).millisecondsSinceEpoch},
      where: 'id = ?',
      whereArgs: [id],
    );
    DatabaseService.instance.notifyDataChanged(_source);
  }

  Future<void> updateStartTime(String id, DateTime startTime) async {
    final db = await DatabaseService.instance.database;
    await db.update(
      'fasting_entries',
      {'startTime': startTime.millisecondsSinceEpoch},
      where: 'id = ?',
      whereArgs: [id],
    );
    DatabaseService.instance.notifyDataChanged(_source);
  }

  Future<void> updateActiveGoalHours(String id, int goalHours) async {
    final db = await DatabaseService.instance.database;
    await db.update(
      'fasting_entries',
      {'goalHours': goalHours},
      where: 'id = ?',
      whereArgs: [id],
    );
    DatabaseService.instance.notifyDataChanged(_source);
  }

  Future<void> updateGoalHours(int goalHours) async {
    final db = await DatabaseService.instance.database;
    final value = jsonEncode(FastingSettings(goalHours: goalHours).toJson());
    await db.insert(
      'app_settings',
      {'key': _settingsKey, 'value': value},
      conflictAlgorithm: ConflictAlgorithm.replace,
    );
    DatabaseService.instance.notifyDataChanged(_source);
  }

  Future<void> deleteFast(String id) async {
    final db = await DatabaseService.instance.database;
    await db.delete('fasting_entries', where: 'id = ?', whereArgs: [id]);
    DatabaseService.instance.notifyDataChanged(_source);
  }
}
