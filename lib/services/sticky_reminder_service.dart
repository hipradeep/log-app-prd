import '../models/sticky_reminder_entity.dart';
import '../services/database_service.dart';
import '../utils/db_stream_utils.dart';
import '../utils/id_utils.dart';

/// Offline replacement for the Firestore-backed StickyReminderService.
///
/// Reminders live in the SQLite `sticky_reminders` table.
class StickyReminderService {
  static const String _source = 'sticky_reminders';

  Stream<List<StickyReminderEntity>> getRemindersStream() =>
      DbStreamUtils.watch(_getAllReminders, sources: {_source});

  Future<List<StickyReminderEntity>> _getAllReminders() async {
    final db = await DatabaseService.instance.database;
    final rows = await db.query('sticky_reminders');
    final items = rows.map(StickyReminderEntity.fromMap).toList();
    items.sort((a, b) {
      if (a.isAcknowledged != b.isAcknowledged) {
        return a.isAcknowledged ? 1 : -1;
      }
      return b.updatedAt.compareTo(a.updatedAt);
    });
    return items;
  }

  Future<List<StickyReminderEntity>> getUnacknowledgedReminders() async {
    final db = await DatabaseService.instance.database;
    final rows = await db.query('sticky_reminders', where: 'isAcknowledged = 0');
    final items = rows.map(StickyReminderEntity.fromMap).toList();
    items.sort((a, b) => b.updatedAt.compareTo(a.updatedAt));
    return items;
  }

  Future<String> addReminder(
    String title,
    String content, {
    int colorIndex = 0,
  }) async {
    final db = await DatabaseService.instance.database;
    final now = DateTime.now();
    final id = IdUtils.generateId();
    await db.insert(
      'sticky_reminders',
      StickyReminderEntity(
        id: id,
        title: title,
        content: content,
        colorIndex: colorIndex,
        isAcknowledged: false,
        createdAt: now,
        updatedAt: now,
      ).toMap(),
    );
    DatabaseService.instance.notifyDataChanged(_source);
    return id;
  }

  Future<void> updateReminder(
    String id,
    String title,
    String content, {
    int? colorIndex,
    bool? isAcknowledged,
  }) async {
    final db = await DatabaseService.instance.database;
    final data = <String, dynamic>{
      'title': title,
      'content': content,
      'updatedAt': DateTime.now().millisecondsSinceEpoch,
    };
    if (colorIndex != null) data['colorIndex'] = colorIndex;
    if (isAcknowledged != null) data['isAcknowledged'] = isAcknowledged ? 1 : 0;
    await db.update('sticky_reminders', data, where: 'id = ?', whereArgs: [id]);
    DatabaseService.instance.notifyDataChanged(_source);
  }

  Future<void> acknowledgeReminder(String id) async {
    final db = await DatabaseService.instance.database;
    final now = DateTime.now().millisecondsSinceEpoch;
    await db.update(
      'sticky_reminders',
      {'isAcknowledged': 1, 'acknowledgedAt': now, 'updatedAt': now},
      where: 'id = ?',
      whereArgs: [id],
    );
    DatabaseService.instance.notifyDataChanged(_source);
  }

  Future<void> reactivateReminder(String id) async {
    final db = await DatabaseService.instance.database;
    await db.update(
      'sticky_reminders',
      {
        'isAcknowledged': 0,
        'acknowledgedAt': null,
        'updatedAt': DateTime.now().millisecondsSinceEpoch,
      },
      where: 'id = ?',
      whereArgs: [id],
    );
    DatabaseService.instance.notifyDataChanged(_source);
  }

  Future<void> deleteReminder(String id) async {
    final db = await DatabaseService.instance.database;
    await db.delete('sticky_reminders', where: 'id = ?', whereArgs: [id]);
    DatabaseService.instance.notifyDataChanged(_source);
  }
}
