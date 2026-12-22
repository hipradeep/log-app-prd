import '../utils/db_utils.dart';

class RuleSecretEntity {
  final String id;
  final String title;
  final String content;
  final bool isPinned;
  final DateTime createdAt;
  final DateTime updatedAt;

  RuleSecretEntity({
    required this.id,
    required this.title,
    required this.content,
    this.isPinned = false,
    required this.createdAt,
    required this.updatedAt,
  });

  Map<String, dynamic> toMap() {
    return {
      'id': id,
      'title': title,
      'content': content,
      'isPinned': isPinned ? 1 : 0,
      'createdAt': DbUtils.dateToMs(createdAt),
      'updatedAt': DbUtils.dateToMs(updatedAt),
    };
  }

  factory RuleSecretEntity.fromMap(Map<String, dynamic> map) {
    return RuleSecretEntity(
      id: map['id'] as String,
      title: map['title']?.toString() ?? '',
      content: map['content']?.toString() ?? '',
      isPinned: map['isPinned'] == 1 || map['isPinned'] == true,
      createdAt: DbUtils.msToDate(map['createdAt'] as int?),
      updatedAt: DbUtils.msToDate(map['updatedAt'] as int?),
    );
  }

  RuleSecretEntity copyWith({
    String? id,
    String? title,
    String? content,
    bool? isPinned,
    DateTime? createdAt,
    DateTime? updatedAt,
  }) {
    return RuleSecretEntity(
      id: id ?? this.id,
      title: title ?? this.title,
      content: content ?? this.content,
      isPinned: isPinned ?? this.isPinned,
      createdAt: createdAt ?? this.createdAt,
      updatedAt: updatedAt ?? this.updatedAt,
    );
  }
}
