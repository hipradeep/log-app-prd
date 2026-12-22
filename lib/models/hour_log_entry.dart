import '../utils/db_utils.dart';

/// Canonical source values for an [HourLogEntry].
class HourLogSource {
  static const String manual = 'manual';
  static const String appUsage = 'app_usage';
  static const String focus = 'focus';
}

/// A single block of logged time (manual hours, app usage or a focus session).
class HourLogEntry {
  final String id;
  final String label;
  final String source;
  final String? appName;
  final String? activityId;
  final DateTime startTime;
  final DateTime endTime;
  final String? note;

  const HourLogEntry({
    required this.id,
    required this.label,
    required this.source,
    this.appName,
    this.activityId,
    required this.startTime,
    required this.endTime,
    this.note,
  });

  Duration get duration => endTime.difference(startTime);

  int get durationMinutes => duration.inMinutes;

  double get durationHours => duration.inMinutes / 60.0;

  bool get isFocus => source == HourLogSource.focus;

  /// Focus entries are derived from pomodoro sessions and cannot be edited here.
  bool get isReadOnly => isFocus;

  Map<String, dynamic> toMap() {
    return {
      'id': id,
      'label': label,
      'source': source,
      'appName': appName,
      'activityId': activityId,
      'startTime': DbUtils.dateToMs(startTime),
      'endTime': DbUtils.dateToMs(endTime),
      'note': note,
    };
  }

  factory HourLogEntry.fromMap(Map<String, dynamic> map) {
    final start = DbUtils.msToDate(map['startTime'] as int?);
    final end = map['endTime'] == null ? start : DbUtils.msToDate(map['endTime'] as int?);
    final rawLabel = (map['label'] as String?)?.trim() ?? '';

    return HourLogEntry(
      id: map['id'] as String,
      label: rawLabel.isEmpty ? 'Untitled' : rawLabel,
      source: map['source'] as String? ?? HourLogSource.manual,
      appName: map['appName'] as String?,
      activityId: map['activityId'] as String?,
      startTime: start,
      endTime: end,
      note: map['note'] as String?,
    );
  }

  HourLogEntry copyWith({
    String? id,
    String? label,
    String? source,
    String? appName,
    String? activityId,
    DateTime? startTime,
    DateTime? endTime,
    String? note,
  }) {
    return HourLogEntry(
      id: id ?? this.id,
      label: label ?? this.label,
      source: source ?? this.source,
      appName: appName ?? this.appName,
      activityId: activityId ?? this.activityId,
      startTime: startTime ?? this.startTime,
      endTime: endTime ?? this.endTime,
      note: note ?? this.note,
    );
  }
}
