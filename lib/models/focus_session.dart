import '../utils/db_utils.dart';

class FocusSession {
  final String id;
  final String activityId;
  final String activityName;
  final String symbol;
  final int durationMinutes;
  final String status; // in_progress | completed | cancelled
  final DateTime? startedAt;
  final DateTime? completedAt;
  final DateTime? updatedAt;

  const FocusSession({
    required this.id,
    required this.activityId,
    required this.activityName,
    required this.symbol,
    required this.durationMinutes,
    this.status = 'completed',
    this.startedAt,
    this.completedAt,
    this.updatedAt,
  });

  static DateTime? _parseDate(dynamic value) {
    if (value is int) return DateTime.fromMillisecondsSinceEpoch(value);
    if (value is DateTime) return value;
    if (value is String) return DateTime.tryParse(value);
    return null;
  }

  factory FocusSession.fromMap(String id, Map<String, dynamic> map) {
    return FocusSession(
      id: map['id'] as String? ?? id,
      activityId: map['activityId'] as String? ?? '',
      activityName: map['activityName'] as String? ?? 'Focus Session',
      symbol: map['symbol'] as String? ?? '🎯',
      durationMinutes: (map['durationMinutes'] as num?)?.toInt() ?? 0,
      status: map['status'] as String? ?? 'completed',
      startedAt: _parseDate(map['startedAt']),
      completedAt: _parseDate(map['completedAt']),
      updatedAt: _parseDate(map['updatedAt']),
    );
  }

  factory FocusSession.fromJson(Map<String, dynamic> json) =>
      FocusSession.fromMap(json['id'] as String? ?? '', json);

  Map<String, dynamic> toMap() {
    return {
      'id': id,
      'activityId': activityId,
      'activityName': activityName,
      'symbol': symbol,
      'durationMinutes': durationMinutes,
      'status': status,
      'startedAt': startedAt != null ? DbUtils.dateToMs(startedAt!) : null,
      'completedAt': completedAt != null ? DbUtils.dateToMs(completedAt!) : null,
      'updatedAt': DbUtils.dateToMs(updatedAt ?? completedAt ?? startedAt ?? DateTime.now()),
    };
  }

  Map<String, dynamic> toJson() {
    return {
      'id': id,
      'activityId': activityId,
      'activityName': activityName,
      'symbol': symbol,
      'durationMinutes': durationMinutes,
      'status': status,
      'startedAt': startedAt?.toIso8601String(),
      'completedAt': completedAt?.toIso8601String(),
      'updatedAt': (updatedAt ?? completedAt ?? startedAt)?.toIso8601String(),
    };
  }

  FocusSession copyWith({
    String? id,
    String? activityId,
    String? activityName,
    String? symbol,
    int? durationMinutes,
    String? status,
    DateTime? startedAt,
    DateTime? completedAt,
    DateTime? updatedAt,
  }) {
    return FocusSession(
      id: id ?? this.id,
      activityId: activityId ?? this.activityId,
      activityName: activityName ?? this.activityName,
      symbol: symbol ?? this.symbol,
      durationMinutes: durationMinutes ?? this.durationMinutes,
      status: status ?? this.status,
      startedAt: startedAt ?? this.startedAt,
      completedAt: completedAt ?? this.completedAt,
      updatedAt: updatedAt ?? this.updatedAt,
    );
  }
}

/// Compatibility name used by Firebase Pomodoro code.
typedef PomodoroSessionRecord = FocusSession;
