import '../models/hour_log_entry.dart';
import '../services/database_service.dart';
import '../utils/db_stream_utils.dart';
import '../utils/id_utils.dart';

/// Offline replacement for the Firestore-backed HourLogService.
///
/// Manual hour logs and app usage entries live in the SQLite
/// `hour_log_entries` table. Focus sessions stay in `pomodoro_sessions` and
/// are merged in memory by the controller.
class HourLogService {
  static const String _source = 'hour_log';

  Stream<List<HourLogEntry>> getHourLogsStream() =>
      DbStreamUtils.watch(getAllHourLogs, sources: {_source});

  Future<List<HourLogEntry>> getAllHourLogs() async {
    final db = await DatabaseService.instance.database;
    final rows = await db.query('hour_log_entries', orderBy: 'endTime DESC');
    return rows.map(HourLogEntry.fromMap).toList();
  }

  Future<void> addHourLog(HourLogEntry entry) async {
    final db = await DatabaseService.instance.database;
    final now = DateTime.now().millisecondsSinceEpoch;
    final id = entry.id.isEmpty ? IdUtils.generateId() : entry.id;
    final map = entry.copyWith(id: id).toMap();
    map['createdAt'] = now;
    map['updatedAt'] = now;
    await db.insert('hour_log_entries', map);
    DatabaseService.instance.notifyDataChanged(_source);
  }

  Future<void> updateHourLog(HourLogEntry entry) async {
    if (entry.id.isEmpty) return;
    final db = await DatabaseService.instance.database;
    final map = entry.toMap();
    map['updatedAt'] = DateTime.now().millisecondsSinceEpoch;
    await db.update('hour_log_entries', map, where: 'id = ?', whereArgs: [entry.id]);
    DatabaseService.instance.notifyDataChanged(_source);
  }

  Future<void> deleteHourLog(String id) async {
    if (id.isEmpty) return;
    final db = await DatabaseService.instance.database;
    await db.delete('hour_log_entries', where: 'id = ?', whereArgs: [id]);
    DatabaseService.instance.notifyDataChanged(_source);
  }
}
