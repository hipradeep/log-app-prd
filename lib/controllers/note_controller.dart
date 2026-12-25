import 'dart:async';
import 'package:flutter/foundation.dart';
import 'package:intl/intl.dart';
import '../models/note_entity.dart';
import '../services/note_service.dart';

class NoteController extends ChangeNotifier {
  final NoteService _noteService = NoteService();
  StreamSubscription<List<NoteEntity>>? _notesub;

  List<NoteEntity> _notes = [];
  List<NoteEntity> _pinnedNotes = [];
  bool _isLoading = true;
  String? _errorMessage;
  bool _isDisposed = false;
  bool _includeHidden = false;

  // Getters
  List<NoteEntity> get notes => _notes;
  List<NoteEntity> get pinnedNotes => _pinnedNotes;
  bool get isLoading => _isLoading;
  String? get errorMessage => _errorMessage;
  bool get includeHidden => _includeHidden;

  // Memoized grouped journals for masonry layout (unpinned only)
  Map<String, List<NoteEntity>> _groupedJournals = {};
  Map<String, List<NoteEntity>> get groupedJournals => _groupedJournals;

  String _getFormattedDateLabel(DateTime date) {
    final now = DateTime.now();
    final today = DateTime(now.year, now.month, now.day);
    final yesterday = today.subtract(const Duration(days: 1));
    final entryDate = DateTime(date.year, date.month, date.day);

    if (entryDate == today) return 'Today';
    if (entryDate == yesterday) return 'Yesterday';
    
    return DateFormat('MMMM d, yyyy').format(date);
  }

  NoteController() {
    _initStream();
  }

  void _safeNotify() {
    if (!_isDisposed) {
      notifyListeners();
    }
  }

  void _initStream() {
    _isLoading = true;
    _safeNotify();
    _subscribeToStream();
  }

  Future<void> refresh() async {
    _subscribeToStream();
    await Future.delayed(const Duration(milliseconds: 500));
  }

  void setIncludeHidden(bool includeHidden) {
    if (_includeHidden == includeHidden) return;
    _includeHidden = includeHidden;
    _isLoading = true;
    _safeNotify();
    _subscribeToStream();
  }

  void _subscribeToStream() {
    _notesub?.cancel();

    try {
      _notesub = _noteService.getNotesStream(includeHidden: _includeHidden).listen(
        (journalsData) {
          _notes = journalsData;

          // Partition into pinned and unpinned
          _pinnedNotes = _notes.where((n) => n.isPinned).toList();
          final unpinned = _notes.where((n) => !n.isPinned).toList();

          // Pre-compute grouped journals (unpinned only) for masonry layout
          final Map<String, List<NoteEntity>> newGrouped = {};
          for (var entry in unpinned) {
            final label = _getFormattedDateLabel(entry.timestamp);
            newGrouped.putIfAbsent(label, () => []).add(entry);
          }
          _groupedJournals = newGrouped;

          _isLoading = false;
          _errorMessage = null;
          _safeNotify();
        },
        onError: (error) {
          _isLoading = false;
          _errorMessage = error.toString();
          _safeNotify();
        },
      );
    } catch (e) {
      _isLoading = false;
      _errorMessage = e.toString();
      _safeNotify();
    }
  }

  @override
  void dispose() {
    _isDisposed = true;
    _notesub?.cancel();
    super.dispose();
  }

  // ==================== ACTIONS ====================

  Future<void> createEntry(
    String title,
    String content,
    String mood,
    List<String> tags, {
    String color = '',
    bool isPinned = false,
    String type = 'note',
  }) async {
    try {
      await _noteService.addEntry(
        title,
        content,
        mood,
        tags,
        color: color,
        isPinned: isPinned,
        type: type,
      );
    } catch (e) {
      _errorMessage = e.toString();
      _safeNotify();
      rethrow;
    }
  }

  Future<void> updateEntry(
    String id,
    String title,
    String content,
    String mood,
    List<String> tags, {
    String color = '',
    bool isPinned = false,
    String type = 'note',
    bool? isAcknowledged,
  }) async {
    try {
      await _noteService.updateEntry(
        id,
        title,
        content,
        mood,
        tags,
        color: color,
        isPinned: isPinned,
        type: type,
        isAcknowledged: isAcknowledged ?? (type == 'reminder' ? false : null),
      );
    } catch (e) {
      _errorMessage = e.toString();
      _safeNotify();
      rethrow;
    }
  }

  Future<void> togglePin(String id, bool isPinned) async {
    try {
      await _noteService.togglePin(id, isPinned);
    } catch (e) {
      _errorMessage = e.toString();
      _safeNotify();
      rethrow;
    }
  }

  Future<void> deleteEntry(String id) async {
    try {
      await _noteService.deleteEntry(id);
    } catch (e) {
      _errorMessage = e.toString();
      _safeNotify();
      rethrow;
    }
  }
}
