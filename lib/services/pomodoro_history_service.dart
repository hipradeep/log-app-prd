import 'dart:async';
import 'package:sqflite/sqflite.dart';
import '../models/focus_session.dart';
import '../utils/id_utils.dart';
import 'database_service.dart';

export '../models/focus_session.dart';

/// Stores Pomodoro focus sessions in SQLite `pomodoro_sessions`.
///
/// Offline adaptation of Firebase `PomodoroHistoryService`. Instance methods
/// are preferred; static helpers delegate to a shared instance for parity with
/// Firebase call-sites during migration.
class PomodoroHistoryService {
  PomodoroHistoryService();

  static final PomodoroHistoryService _shared = PomodoroHistoryService();

  Future<Database> get _database async => DatabaseService.instance.database;

  Stream<T> _pollStream<T>(Future<T> Function() query) {
    final controller = StreamController<T>.broadcast();
    Timer? timer;

    Future<void> emit() async {
      try {
        if (!controller.isClosed) controller.add(await query());
      } catch (e) {
        if (!controller.isClosed) controller.addError(e);
      }
    }

    controller.onListen = () async {
      await emit();
      timer = Timer.periodic(const Duration(seconds: 3), (_) => emit());
    };
    controller.onCancel = () => timer?.cancel();

    return controller.stream;
  }

  Future<void> recordSessionEntry({
    String? id,
    required String activityId,
    required String activityName,
    required String symbol,
    required int durationMinutes,
    String status = 'completed',
    DateTime? startedAt,
    DateTime? completedAt,
  }) async {
    final now = completedAt ?? DateTime.now();
    final updatedAt = DateTime.now();
    final start = startedAt ?? now.subtract(Duration(minutes: durationMinutes));
    final session = FocusSession(
      id: id ?? IdUtils.generateId(),
      activityId: activityId,
      activityName: activityName,
      symbol: symbol,
      durationMinutes: durationMinutes,
      status: status,
      startedAt: start,
      completedAt: status == 'in_progress' ? null : now,
      updatedAt: updatedAt,
    );

    final db = await _database;
    await db.insert(
      'pomodoro_sessions',
      session.toMap(),
      conflictAlgorithm: ConflictAlgorithm.replace,
    );
    DatabaseService.instance.notifyDataChanged('pomodoro_sessions');
    return;
  }

  Future<List<FocusSession>> getSessions({int limit = 50}) async {
    final db = await _database;
    final rows = await db.query(
      'pomodoro_sessions',
      orderBy: 'startedAt DESC',
      limit: limit,
    );
    return rows.map((r) => FocusSession.fromMap(r['id'] as String, r)).toList();
  }

  Stream<List<FocusSession>> watchSessionsList({int limit = 50}) =>
      _pollStream(() => getSessions(limit: limit));

  Future<List<FocusSession>> getSessionsSince(DateTime since) async {
    final db = await _database;
    final sinceMs = since.millisecondsSinceEpoch;
    final rows = await db.query(
      'pomodoro_sessions',
      where: 'startedAt >= ? OR completedAt >= ?',
      whereArgs: [sinceMs, sinceMs],
      orderBy: 'startedAt DESC',
    );
    return rows.map((r) => FocusSession.fromMap(r['id'] as String, r)).toList();
  }

  Stream<List<FocusSession>> watchSessionsSinceList(DateTime since) =>
      _pollStream(() => getSessionsSince(since));

  Future<void> deleteSessionById(String id) async {
    final db = await _database;
    await db.delete('pomodoro_sessions', where: 'id = ?', whereArgs: [id]);
    DatabaseService.instance.notifyDataChanged('pomodoro_sessions');
  }

  // ─── Firebase-parity static helpers ───────────────────────────────────────

  static Future<void> recordSession({
    String? id,
    required String activityId,
    required String activityName,
    required String symbol,
    required int durationMinutes,
    String status = 'completed',
    DateTime? startedAt,
    DateTime? completedAt,
  }) =>
      _shared.recordSessionEntry(
        id: id,
        activityId: activityId,
        activityName: activityName,
        symbol: symbol,
        durationMinutes: durationMinutes,
        status: status,
        startedAt: startedAt,
        completedAt: completedAt,
      );

  static Stream<List<FocusSession>> watchSessions({int limit = 50}) =>
      _shared.watchSessionsList(limit: limit);

  static Stream<List<FocusSession>> watchSessionsSince(DateTime since) =>
      _shared.watchSessionsSinceList(since);

  static Future<void> deleteSession(String id) => _shared.deleteSessionById(id);
}
