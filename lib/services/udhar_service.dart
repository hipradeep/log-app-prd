import '../models/contact.dart';
import '../models/udhar_entry.dart';
import '../services/database_service.dart';
import '../utils/db_stream_utils.dart';
import '../utils/id_utils.dart';

/// Offline replacement for the Firestore-backed UdharService.
///
/// Contacts live in `contacts`, credit entries in `udhar_entries`. Settling an
/// entry mirrors the Firebase logic: the entry is updated and a matching
/// transaction is written under the synthetic `udhar` budget.
class UdharService {
  static const String settlementBudgetId = 'udhar';
  static const String settlementTag = 'Udhar';
  static const String _source = 'udhar';

  // ==================== CONTACT OPERATIONS ====================

  Stream<List<Contact>> getContactsStream() =>
      DbStreamUtils.watch(getContacts, sources: {_source});

  Future<List<Contact>> getContacts() async {
    final db = await DatabaseService.instance.database;
    final rows = await db.query('contacts');
    final list = rows.map(Contact.fromMap).toList();
    list.sort((a, b) => a.name.toLowerCase().compareTo(b.name.toLowerCase()));
    return list;
  }

  Future<Contact> addContact(Contact contact) async {
    final db = await DatabaseService.instance.database;
    final id = contact.id.isEmpty ? IdUtils.generateId() : contact.id;
    final saved = contact.copyWith(id: id);
    await db.insert('contacts', saved.toMap());
    DatabaseService.instance.notifyDataChanged(_source);
    return saved;
  }

  Future<void> updateContact(Contact contact) async {
    final db = await DatabaseService.instance.database;
    await db.update('contacts', contact.toMap(), where: 'id = ?', whereArgs: [contact.id]);
    DatabaseService.instance.notifyDataChanged(_source);
  }

  Future<void> deleteContact(String contactId) async {
    final db = await DatabaseService.instance.database;
    await db.transaction((txn) async {
      await txn.delete('udhar_entries', where: 'contactId = ?', whereArgs: [contactId]);
      await txn.delete('contacts', where: 'id = ?', whereArgs: [contactId]);
    });
    DatabaseService.instance.notifyDataChanged(_source);
  }

  // ==================== ENTRY OPERATIONS ====================

  Stream<List<UdharEntry>> getEntriesStream() =>
      DbStreamUtils.watch(getEntries, sources: {_source});

  Future<List<UdharEntry>> getEntries() async {
    final db = await DatabaseService.instance.database;
    final rows = await db.query('udhar_entries', orderBy: 'createdAt DESC');
    return rows.map(UdharEntry.fromMap).toList();
  }

  Future<UdharEntry> addEntry(UdharEntry entry) async {
    final db = await DatabaseService.instance.database;
    final id = entry.id.isEmpty ? IdUtils.generateId() : entry.id;
    final saved = entry.copyWith(id: id);
    await db.insert('udhar_entries', saved.toMap());
    DatabaseService.instance.notifyDataChanged(_source);
    return saved;
  }

  Future<void> deleteEntry(String entryId) async {
    final db = await DatabaseService.instance.database;
    await db.delete('udhar_entries', where: 'id = ?', whereArgs: [entryId]);
    DatabaseService.instance.notifyDataChanged(_source);
  }

  Future<void> settleEntry({
    required String entryId,
    required double paymentAmount,
    required String contactName,
    required String paymentMethod,
  }) async {
    final db = await DatabaseService.instance.database;
    await db.transaction((txn) async {
      final rows = await txn.query(
        'udhar_entries',
        where: 'id = ?',
        whereArgs: [entryId],
        limit: 1,
      );
      if (rows.isEmpty) return;

      final entry = UdharEntry.fromMap(rows.first);
      final applied = paymentAmount.clamp(0, entry.outstanding).toDouble();
      if (applied <= 0) return;

      final nextSettled =
          (entry.settledAmount + applied).clamp(0, entry.amount).toDouble();
      final fullySettled = nextSettled >= entry.amount - 0.000001;
      final nextStatus = fullySettled
          ? 'settled'
          : nextSettled > 0
              ? 'partially_settled'
              : 'pending';
      final now = DateTime.now();
      final name = contactName.trim().isEmpty ? 'Contact' : contactName.trim();
      final transactionId = IdUtils.generateId();

      await txn.update(
        'udhar_entries',
        {
          'settledAmount': nextSettled,
          'status': nextStatus,
          'settledAt': fullySettled ? now.millisecondsSinceEpoch : null,
          'transactionId': transactionId,
        },
        where: 'id = ?',
        whereArgs: [entryId],
      );

      // Ensure the synthetic settlement budget exists (FK-safe).
      final budgetRows = await txn.query(
        'budgets',
        where: 'id = ?',
        whereArgs: [settlementBudgetId],
        limit: 1,
      );
      if (budgetRows.isEmpty) {
        await txn.insert('budgets', {
          'id': settlementBudgetId,
          'name': 'Udhar',
          'categoryName': 'Udhar',
          'createdAt': now.millisecondsSinceEpoch,
        });
      }

      await txn.insert('transactions', {
        'id': transactionId,
        'budgetId': settlementBudgetId,
        'tag': settlementTag,
        'description': entry.isGiven ? '$name repaid' : 'Repaid $name',
        'amount': entry.isGiven ? -applied : applied,
        'entryDate': now.millisecondsSinceEpoch,
        'expenseDate': now.millisecondsSinceEpoch,
        'isValidated': 1,
        'rawBody': null,
        'paymentMethod': paymentMethod,
        'createdAt': now.millisecondsSinceEpoch,
      });
    });
    DatabaseService.instance.notifyDataChanged(_source);
    DatabaseService.instance.notifyDataChanged('budget');
  }
}
