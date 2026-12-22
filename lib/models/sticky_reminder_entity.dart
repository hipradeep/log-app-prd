import '../utils/db_utils.dart';

class StickyReminderEntity {
  final String id;
  final String title;
  final String content;
  final int colorIndex;
  final bool isAcknowledged;
  final DateTime? acknowledgedAt;
  final DateTime createdAt;
  final DateTime updatedAt;

  StickyReminderEntity({
    required this.id,
    required this.title,
    required this.content,
    this.colorIndex = 0,
    this.isAcknowledged = false,
    this.acknowledgedAt,
    required this.createdAt,
    required this.updatedAt,
  });

  Map<String, dynamic> toMap() {
    return {
      'id': id,
      'title': title,
      'content': content,
      'colorIndex': colorIndex,
      'isAcknowledged': isAcknowledged ? 1 : 0,
      'acknowledgedAt':
          acknowledgedAt == null ? null : DbUtils.dateToMs(acknowledgedAt!),
      'createdAt': DbUtils.dateToMs(createdAt),
      'updatedAt': DbUtils.dateToMs(updatedAt),
    };
  }

  factory StickyReminderEntity.fromMap(Map<String, dynamic> map) {
    return StickyReminderEntity(
      id: map['id'] as String,
      title: map['title']?.toString() ?? '',
      content: map['content']?.toString() ?? '',
      colorIndex: (map['colorIndex'] as num?)?.toInt() ?? 0,
      isAcknowledged: map['isAcknowledged'] == 1 || map['isAcknowledged'] == true,
      acknowledgedAt: DbUtils.msToDateNullable(map['acknowledgedAt'] as int?),
      createdAt: DbUtils.msToDate(map['createdAt'] as int?),
      updatedAt: DbUtils.msToDate(map['updatedAt'] as int?),
    );
  }

  StickyReminderEntity copyWith({
    String? id,
    String? title,
    String? content,
    int? colorIndex,
    bool? isAcknowledged,
    DateTime? acknowledgedAt,
    bool clearAcknowledgedAt = false,
    DateTime? createdAt,
    DateTime? updatedAt,
  }) {
    return StickyReminderEntity(
      id: id ?? this.id,
      title: title ?? this.title,
      content: content ?? this.content,
      colorIndex: colorIndex ?? this.colorIndex,
      isAcknowledged: isAcknowledged ?? this.isAcknowledged,
      acknowledgedAt:
          clearAcknowledgedAt ? null : (acknowledgedAt ?? this.acknowledgedAt),
      createdAt: createdAt ?? this.createdAt,
      updatedAt: updatedAt ?? this.updatedAt,
    );
  }
}
