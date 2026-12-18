import 'dart:async';
import 'package:sqflite/sqflite.dart';
import '../models/day_plan_item.dart';
import '../utils/id_utils.dart';
import 'database_service.dart';

class DayPlanService {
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

  static String formatDateKey(DateTime date) {
    final y = date.year.toString().padLeft(4, '0');
    final m = date.month.toString().padLeft(2, '0');
    final d = date.day.toString().padLeft(2, '0');
    return '$y-$m-$d';
  }

  Future<List<DayPlanItem>> getItemsForDate(DateTime date) async {
    final db = await _database;
    final rows = await db.query(
      'day_plans',
      where: 'dateKey = ?',
      whereArgs: [formatDateKey(date)],
      orderBy: 'createdAt ASC',
    );
    return rows.map((r) => DayPlanItem.fromMap(r['id'] as String, r)).toList();
  }

  Stream<List<DayPlanItem>> getItemsForDateStream(DateTime date) =>
      _pollStream(() => getItemsForDate(date));

  Future<List<DayPlanItem>> getDueCustomItems(DateTime today) async {
    final db = await _database;
    final todayKey = formatDateKey(today);
    final rows = await db.query(
      'day_plans',
      where: 'isCompleted = 0 AND activityId IS NULL AND dateKey < ?',
      whereArgs: [todayKey],
      orderBy: 'createdAt ASC',
    );
    return rows.map((r) => DayPlanItem.fromMap(r['id'] as String, r)).toList();
  }

  Stream<List<DayPlanItem>> getDueCustomItemsStream(DateTime today) =>
      _pollStream(() => getDueCustomItems(today));

  Future<void> addItem({
    required String title,
    required DayPlanPriority priority,
    required DateTime date,
    String? activityId,
    String? symbolValue,
  }) async {
    final trimmed = title.trim();
    if (trimmed.isEmpty) return;

    final now = DateTime.now();
    final item = DayPlanItem(
      id: IdUtils.generateId(),
      title: trimmed,
      priority: priority,
      dateKey: formatDateKey(date),
      isCompleted: false,
      activityId: activityId,
      symbolValue: symbolValue,
      createdAt: now,
      updatedAt: now,
    );

    final db = await _database;
    await db.insert('day_plans', item.toMap());
    DatabaseService.instance.notifyDataChanged('day_plans');
  }

  Future<void> updatePriority(String id, DayPlanPriority priority) async {
    final db = await _database;
    await db.update(
      'day_plans',
      {
        'priority': priority.name,
        'updatedAt': DateTime.now().millisecondsSinceEpoch,
      },
      where: 'id = ?',
      whereArgs: [id],
    );
    DatabaseService.instance.notifyDataChanged('day_plans');
  }

  Future<void> reprioritizeItem(
    String id,
    DayPlanPriority priority,
    DateTime date,
  ) async {
    final db = await _database;
    await db.update(
      'day_plans',
      {
        'priority': priority.name,
        'dateKey': formatDateKey(date),
        'updatedAt': DateTime.now().millisecondsSinceEpoch,
      },
      where: 'id = ?',
      whereArgs: [id],
    );
    DatabaseService.instance.notifyDataChanged('day_plans');
  }

  Future<void> toggleCompleted(String id, bool isCompleted) async {
    final db = await _database;
    await db.update(
      'day_plans',
      {
        'isCompleted': isCompleted ? 1 : 0,
        'updatedAt': DateTime.now().millisecondsSinceEpoch,
      },
      where: 'id = ?',
      whereArgs: [id],
    );
    DatabaseService.instance.notifyDataChanged('day_plans');
  }

  Future<void> deleteItem(String id) async {
    final db = await _database;
    await db.delete('day_plans', where: 'id = ?', whereArgs: [id]);
    DatabaseService.instance.notifyDataChanged('day_plans');
  }
}
