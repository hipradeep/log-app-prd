import '../utils/db_utils.dart';

class FastingEntry {
  final String id;
  final DateTime startTime;
  final DateTime? endTime;
  final int goalHours;

  const FastingEntry({
    required this.id,
    required this.startTime,
    this.endTime,
    this.goalHours = 16,
  });

  bool get isActive => endTime == null;

  Duration get elapsed => (endTime ?? DateTime.now()).difference(startTime);

  double get durationHours => elapsed.inMinutes / 60.0;

  Map<String, dynamic> toMap() {
    return {
      'id': id,
      'startTime': DbUtils.dateToMs(startTime),
      'endTime': endTime == null ? null : DbUtils.dateToMs(endTime!),
      'goalHours': goalHours,
    };
  }

  factory FastingEntry.fromMap(Map<String, dynamic> map) {
    return FastingEntry(
      id: map['id'] as String,
      startTime: DbUtils.msToDate(map['startTime'] as int?),
      endTime: DbUtils.msToDateNullable(map['endTime'] as int?),
      goalHours: (map['goalHours'] as num?)?.toInt() ?? 16,
    );
  }

  FastingEntry copyWith({
    String? id,
    DateTime? startTime,
    DateTime? endTime,
    int? goalHours,
  }) {
    return FastingEntry(
      id: id ?? this.id,
      startTime: startTime ?? this.startTime,
      endTime: endTime ?? this.endTime,
      goalHours: goalHours ?? this.goalHours,
    );
  }
}

class FastingSettings {
  final int goalHours;

  const FastingSettings({
    this.goalHours = 16,
  });

  Map<String, dynamic> toJson() {
    return {
      'goalHours': goalHours,
    };
  }

  factory FastingSettings.fromJson(Map<String, dynamic> map) {
    return FastingSettings(
      goalHours: (map['goalHours'] as num?)?.toInt() ?? 16,
    );
  }
}
