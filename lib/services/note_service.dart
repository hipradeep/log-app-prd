import 'dart:async';
import '../models/note_entity.dart';
import '../services/hive_service.dart';
import '../utils/id_utils.dart';
import '../utils/hive_utils.dart';

class NoteService {
  // ─── Reactive stream ──────────────────────────────────────────────────────

  /// Emits sorted list of notes whenever Hive box changes.
  Stream<List<NoteEntity>> getNotesStream({
    DateTime? oldestDate,
    bool includeHidden = false,
  }) {
    return _allNotesStream(oldestDate: oldestDate).map((notes) {
      return notes
          .where((n) =>
              n.type == 'note' ||
              n.type == 'reminder' ||
              (includeHidden && n.type == 'hidden'))
          .toList();
    });
  }

  Stream<List<NoteEntity>> _allNotesStream({DateTime? oldestDate}) {
    return HiveUtils.boxToStream<NoteEntity>(
      HiveService.notesBox,
      (id, map) => NoteEntity.fromJson(id, map),
    ).map((notes) {
      var result = notes;
      if (oldestDate != null) {
        result = result.where((n) => !n.timestamp.isBefore(oldestDate)).toList();
      }
      result.sort((a, b) => b.timestamp.compareTo(a.timestamp));
      return result;
    });
  }

  // ─── Queries ──────────────────────────────────────────────────────────────

  Stream<List<NoteEntity>> _getNotesByTypeStream(String type) {
    return _allNotesStream().map(
      (notes) => notes.where((n) => n.type == type).toList(),
    );
  }

  Stream<List<NoteEntity>> getRemindersStream() =>
      _getNotesByTypeStream('reminder');

  Stream<List<NoteEntity>> getHiddenNotesStream() =>
      _getNotesByTypeStream('hidden');

  Future<List<NoteEntity>> getUnacknowledgedReminders() async {
    final notes = HiveUtils.readAll<NoteEntity>(
      HiveService.notesBox,
      (id, map) => NoteEntity.fromJson(id, map),
    );
    final result = notes
        .where((n) => n.type == 'reminder' && !n.isAcknowledged)
        .toList()
      ..sort((a, b) => b.timestamp.compareTo(a.timestamp));
    return result;
  }

  Future<int> getNextDayNumber() async {
    final notes = HiveUtils.readAll<NoteEntity>(
      HiveService.notesBox,
      (id, map) => NoteEntity.fromJson(id, map),
    );
    final uniqueDates = <String>{};
    final now = DateTime.now();
    final todayStr = '${now.year}-${now.month}-${now.day}';

    for (final note in notes) {
      final d = note.timestamp;
      uniqueDates.add('${d.year}-${d.month}-${d.day}');
    }

    return uniqueDates.contains(todayStr)
        ? uniqueDates.length
        : uniqueDates.length + 1;
  }

  // ─── Write operations ─────────────────────────────────────────────────────

  Future<String> createEntry(
    String title,
    String content,
    String mood,
    List<String> tags, {
    String color = '',
    bool isPinned = false,
    String type = 'note',
    bool isAcknowledged = false,
  }) async {
    final id = IdUtils.generateId();
    final entry = NoteEntity(
      id: id,
      title: title,
      content: content,
      timestamp: DateTime.now(),
      mood: mood,
      tags: tags,
      color: color,
      isPinned: isPinned,
      type: type,
      isAcknowledged: isAcknowledged,
    );
    await HiveService.notesBox.put(id, entry.toJson());
    return id;
  }

  Future<String> addEntry(
    String title,
    String content,
    String mood,
    List<String> tags, {
    String color = '',
    bool isPinned = false,
    String type = 'note',
    bool isAcknowledged = false,
  }) {
    return createEntry(
      title,
      content,
      mood,
      tags,
      color: color,
      isPinned: isPinned,
      type: type,
      isAcknowledged: isAcknowledged,
    );
  }

  Future<void> updateEntry(
    String id,
    String title,
    String content,
    String mood,
    List<String> tags, {
    String color = '',
    bool isPinned = false,
    String? type,
    bool? isAcknowledged,
  }) async {
    final existing = HiveUtils.safeGet(HiveService.notesBox, id);
    if (existing == null) return;

    final updated = NoteEntity.fromJson(id, existing).copyWith(
      title: title,
      content: content,
      mood: mood,
      color: color,
      tags: tags,
      isPinned: isPinned,
      type: type,
      isAcknowledged: isAcknowledged,
    );
    await HiveService.notesBox.put(id, updated.toJson());
  }

  Future<void> acknowledgeReminder(String id) async {
    final existing = HiveUtils.safeGet(HiveService.notesBox, id);
    if (existing == null) return;
    final updated =
        NoteEntity.fromJson(id, existing).copyWith(isAcknowledged: true);
    await HiveService.notesBox.put(id, updated.toJson());
  }

  Future<void> reactivateReminder(String id) async {
    final existing = HiveUtils.safeGet(HiveService.notesBox, id);
    if (existing == null) return;
    final updated =
        NoteEntity.fromJson(id, existing).copyWith(isAcknowledged: false);
    await HiveService.notesBox.put(id, updated.toJson());
  }

  Future<void> togglePin(String id, bool isPinned) async {
    final existing = HiveUtils.safeGet(HiveService.notesBox, id);
    if (existing == null) return;
    final updated = NoteEntity.fromJson(id, existing).copyWith(isPinned: isPinned);
    await HiveService.notesBox.put(id, updated.toJson());
  }

  Future<void> deleteEntry(String id) async {
    await HiveService.notesBox.delete(id);
  }
}
