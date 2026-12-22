import '../utils/db_utils.dart';

class CheckIn {
  final String id;
  final String activityId;
  final DateTime timestamp;
  final bool checked;
  final String? subTaskName;
  final bool? _skipped;

  /// Snapshot values captured at log time so history does not change when the
  /// parent activity is later edited.
  final double? pointsAwarded;
  final String? activityName;
  final String? symbol;

  CheckIn({
    required this.id,
    required this.activityId,
    required this.timestamp,
    required this.checked,
    this.subTaskName,
    bool? skipped = false,
    this.pointsAwarded,
    this.activityName,
    this.symbol,
  }) : _skipped = skipped;

  bool get skipped => _skipped ?? false;

  // ─── SQLite serialization ─────────────────────────────────────────────────

  Map<String, dynamic> toMap() {
    return {
      'id': id,
      'activityId': activityId,
      'timestamp': DbUtils.dateToMs(timestamp),
      'checked': checked ? 1 : 0,
      'skipped': skipped ? 1 : 0,
      'subTaskName': subTaskName,
      'pointsAwarded': pointsAwarded,
      'activityName': activityName,
      'symbol': symbol,
    };
  }

  factory CheckIn.fromMap(String id, Map<String, dynamic> map) {
    return CheckIn(
      id: id,
      activityId: map['activityId'] as String? ?? '',
      timestamp: DbUtils.msToDate(map['timestamp'] as int?),
      checked: map['checked'] == 1 || map['checked'] == true,
      skipped: map['skipped'] == 1 || map['skipped'] == true,
      subTaskName: map['subTaskName'] as String?,
      pointsAwarded: (map['pointsAwarded'] as num?)?.toDouble(),
      activityName: map['activityName'] as String?,
      symbol: map['symbol'] as String?,
    );
  }

  // ─── copyWith ─────────────────────────────────────────────────────────────

  CheckIn copyWith({
    String? id,
    String? activityId,
    DateTime? timestamp,
    bool? checked,
    String? subTaskName,
    bool? skipped,
    double? pointsAwarded,
    String? activityName,
    String? symbol,
  }) {
    return CheckIn(
      id: id ?? this.id,
      activityId: activityId ?? this.activityId,
      timestamp: timestamp ?? this.timestamp,
      checked: checked ?? this.checked,
      subTaskName: subTaskName ?? this.subTaskName,
      skipped: skipped ?? this.skipped,
      pointsAwarded: pointsAwarded ?? this.pointsAwarded,
      activityName: activityName ?? this.activityName,
      symbol: symbol ?? this.symbol,
    );
  }
}
