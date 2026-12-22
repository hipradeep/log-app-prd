import '../models/rule_secret_entity.dart';
import '../services/database_service.dart';
import '../utils/db_stream_utils.dart';
import '../utils/id_utils.dart';

/// Offline replacement for the Firestore-backed RuleSecretService.
///
/// Rules and secrets live in the SQLite `rules_secrets` table.
class RuleSecretService {
  static const String _source = 'rules_secrets';

  Stream<List<RuleSecretEntity>> getRulesStream() =>
      DbStreamUtils.watch(_getAllRules, sources: {_source});

  Future<List<RuleSecretEntity>> _getAllRules() async {
    final db = await DatabaseService.instance.database;
    final rows = await db.query('rules_secrets');
    final items = rows.map(RuleSecretEntity.fromMap).toList();
    items.sort((a, b) {
      if (a.isPinned != b.isPinned) return a.isPinned ? -1 : 1;
      return b.updatedAt.compareTo(a.updatedAt);
    });
    return items;
  }

  Future<String> addRule(
    String title,
    String content, {
    bool isPinned = false,
  }) async {
    final db = await DatabaseService.instance.database;
    final now = DateTime.now();
    final id = IdUtils.generateId();
    await db.insert(
      'rules_secrets',
      RuleSecretEntity(
        id: id,
        title: title,
        content: content,
        isPinned: isPinned,
        createdAt: now,
        updatedAt: now,
      ).toMap(),
    );
    DatabaseService.instance.notifyDataChanged(_source);
    return id;
  }

  Future<void> updateRule(
    String id,
    String title,
    String content, {
    bool? isPinned,
  }) async {
    final db = await DatabaseService.instance.database;
    final data = <String, dynamic>{
      'title': title,
      'content': content,
      'updatedAt': DateTime.now().millisecondsSinceEpoch,
    };
    if (isPinned != null) data['isPinned'] = isPinned ? 1 : 0;
    await db.update('rules_secrets', data, where: 'id = ?', whereArgs: [id]);
    DatabaseService.instance.notifyDataChanged(_source);
  }

  Future<void> deleteRule(String id) async {
    final db = await DatabaseService.instance.database;
    await db.delete('rules_secrets', where: 'id = ?', whereArgs: [id]);
    DatabaseService.instance.notifyDataChanged(_source);
  }
}
