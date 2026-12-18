import '../utils/db_utils.dart';

enum DayPlanPriority {
  high,
  medium,
  low;

  String get label {
    switch (this) {
      case DayPlanPriority.high:
        return 'High';
      case DayPlanPriority.medium:
        return 'Medium';
      case DayPlanPriority.low:
        return 'Low';
    }
  }

  static DayPlanPriority fromString(String? value) {
    switch (value) {
      case 'high':
        return DayPlanPriority.high;
      case 'low':
        return DayPlanPriority.low;
      case 'medium':
      default:
        return DayPlanPriority.medium;
    }
  }
}

class DayPlanItem {
  final String id;
  final String title;
  final DayPlanPriority priority;
  final String dateKey; // yyyy-MM-dd
  final bool isCompleted;
  final String? activityId;
  final String? symbolValue;
  final DateTime createdAt;
  final DateTime? updatedAt;

  const DayPlanItem({
    required this.id,
    required this.title,
    required this.priority,
    required this.dateKey,
    this.isCompleted = false,
    this.activityId,
    this.symbolValue,
    required this.createdAt,
    this.updatedAt,
  });

  static DateTime _parseDate(dynamic value, {DateTime? fallback}) {
    if (value is int) return DateTime.fromMillisecondsSinceEpoch(value);
    if (value is DateTime) return value;
    if (value is String) return DateTime.tryParse(value) ?? fallback ?? DateTime.now();
    return fallback ?? DateTime.now();
  }

  factory DayPlanItem.fromMap(String id, Map<String, dynamic> map) {
    return DayPlanItem(
      id: map['id'] as String? ?? id,
      title: map['title'] as String? ?? '',
      priority: DayPlanPriority.fromString(map['priority'] as String?),
      dateKey: map['dateKey'] as String? ?? '',
      isCompleted: map['isCompleted'] == 1 || map['isCompleted'] == true,
      activityId: map['activityId'] as String?,
      symbolValue: map['symbolValue'] as String?,
      createdAt: _parseDate(map['createdAt']),
      updatedAt: map['updatedAt'] == null ? null : _parseDate(map['updatedAt']),
    );
  }

  factory DayPlanItem.fromJson(Map<String, dynamic> json) =>
      DayPlanItem.fromMap(json['id'] as String? ?? '', json);

  Map<String, dynamic> toMap() {
    final now = DateTime.now();
    return {
      'id': id,
      'title': title,
      'priority': priority.name,
      'dateKey': dateKey,
      'isCompleted': isCompleted ? 1 : 0,
      'activityId': activityId,
      'symbolValue': symbolValue,
      'createdAt': DbUtils.dateToMs(createdAt),
      'updatedAt': DbUtils.dateToMs(updatedAt ?? now),
    };
  }

  Map<String, dynamic> toJson() {
    return {
      'id': id,
      'title': title,
      'priority': priority.name,
      'dateKey': dateKey,
      'isCompleted': isCompleted,
      'activityId': activityId,
      'symbolValue': symbolValue,
      'createdAt': createdAt.toIso8601String(),
      'updatedAt': (updatedAt ?? createdAt).toIso8601String(),
    };
  }

  DayPlanItem copyWith({
    String? id,
    String? title,
    DayPlanPriority? priority,
    String? dateKey,
    bool? isCompleted,
    String? activityId,
    String? symbolValue,
    DateTime? createdAt,
    DateTime? updatedAt,
  }) {
    return DayPlanItem(
      id: id ?? this.id,
      title: title ?? this.title,
      priority: priority ?? this.priority,
      dateKey: dateKey ?? this.dateKey,
      isCompleted: isCompleted ?? this.isCompleted,
      activityId: activityId ?? this.activityId,
      symbolValue: symbolValue ?? this.symbolValue,
      createdAt: createdAt ?? this.createdAt,
      updatedAt: updatedAt ?? this.updatedAt,
    );
  }
}
