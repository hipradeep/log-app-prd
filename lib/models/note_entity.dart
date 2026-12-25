import '../utils/db_utils.dart';

class NoteEntity {
  final String id;
  final String title;
  final String content;
  final DateTime timestamp;
  final String mood;
  final String color;
  final List<String> tags;
  final bool isPinned;
  final String type;
  final bool isAcknowledged;

  NoteEntity({
    required this.id,
    required this.title,
    required this.content,
    required this.timestamp,
    required this.mood,
    required this.tags,
    this.color = '',
    this.isPinned = false,
    this.type = 'note',
    this.isAcknowledged = false,
  });

  // ─── Hive serialization ───────────────────────────────────────────────────

  Map<String, dynamic> toJson() {
    return {
      'title': title,
      'content': content,
      'timestamp': DbUtils.dateToMs(timestamp),
      'mood': mood,
      'color': color,
      'tags': tags,
      'isPinned': isPinned,
      'type': type,
      'isAcknowledged': isAcknowledged,
    };
  }

  factory NoteEntity.fromJson(String id, Map<String, dynamic> map) {
    final rawTags = map['tags'];
    final List<String> tagsList = rawTags is List
        ? List<String>.from(rawTags)
        : DbUtils.decodeStringList(rawTags as String?);

    return NoteEntity(
      id: id,
      title: map['title'] as String? ?? '',
      content: map['content'] as String? ?? '',
      timestamp: DbUtils.msToDate(map['timestamp'] as int?),
      mood: map['mood'] as String? ?? '😊',
      color: map['color'] as String? ?? '',
      tags: tagsList,
      isPinned: map['isPinned'] as bool? ?? false,
      type: map['type'] as String? ?? 'note',
      isAcknowledged: map['isAcknowledged'] as bool? ?? false,
    );
  }

  // ─── copyWith ─────────────────────────────────────────────────────────────

  NoteEntity copyWith({
    String? id,
    String? title,
    String? content,
    DateTime? timestamp,
    String? mood,
    String? color,
    List<String>? tags,
    bool? isPinned,
    String? type,
    bool? isAcknowledged,
  }) {
    return NoteEntity(
      id: id ?? this.id,
      title: title ?? this.title,
      content: content ?? this.content,
      timestamp: timestamp ?? this.timestamp,
      mood: mood ?? this.mood,
      color: color ?? this.color,
      tags: tags ?? this.tags,
      isPinned: isPinned ?? this.isPinned,
      type: type ?? this.type,
      isAcknowledged: isAcknowledged ?? this.isAcknowledged,
    );
  }
}
