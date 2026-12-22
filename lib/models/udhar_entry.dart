import '../utils/db_utils.dart';

class UdharEntry {
  final String id;
  final String contactId;
  final String? transactionId;
  final String direction;
  final double amount;
  final double settledAmount;
  final String status;
  final DateTime? dueDate;
  final String? notes;
  final DateTime createdAt;
  final DateTime? settledAt;

  const UdharEntry({
    required this.id,
    required this.contactId,
    this.transactionId,
    required this.direction,
    required this.amount,
    this.settledAmount = 0,
    this.status = 'pending',
    this.dueDate,
    this.notes,
    required this.createdAt,
    this.settledAt,
  });

  bool get isGiven => direction == 'give';
  bool get isTaken => direction == 'take';
  bool get isSettled => status == 'settled';
  double get outstanding =>
      (amount - settledAmount).clamp(0, amount).toDouble();

  Map<String, dynamic> toMap() {
    return {
      'id': id,
      'contactId': contactId,
      'transactionId': transactionId,
      'direction': direction,
      'amount': amount,
      'settledAmount': settledAmount,
      'status': status,
      'dueDate': dueDate == null ? null : DbUtils.dateToMs(dueDate!),
      'notes': notes,
      'createdAt': DbUtils.dateToMs(createdAt),
      'settledAt': settledAt == null ? null : DbUtils.dateToMs(settledAt!),
    };
  }

  factory UdharEntry.fromMap(Map<String, dynamic> map) {
    return UdharEntry(
      id: map['id'] as String,
      contactId: map['contactId'] as String? ?? '',
      transactionId: map['transactionId'] as String?,
      direction: map['direction'] as String? ?? 'give',
      amount: (map['amount'] as num?)?.toDouble() ?? 0,
      settledAmount: (map['settledAmount'] as num?)?.toDouble() ?? 0,
      status: map['status'] as String? ?? 'pending',
      dueDate: DbUtils.msToDateNullable(map['dueDate'] as int?),
      notes: map['notes'] as String?,
      createdAt: DbUtils.msToDate(map['createdAt'] as int?),
      settledAt: DbUtils.msToDateNullable(map['settledAt'] as int?),
    );
  }

  UdharEntry copyWith({
    String? id,
    String? contactId,
    String? transactionId,
    String? direction,
    double? amount,
    double? settledAmount,
    String? status,
    DateTime? dueDate,
    String? notes,
    DateTime? createdAt,
    DateTime? settledAt,
  }) {
    return UdharEntry(
      id: id ?? this.id,
      contactId: contactId ?? this.contactId,
      transactionId: transactionId ?? this.transactionId,
      direction: direction ?? this.direction,
      amount: amount ?? this.amount,
      settledAmount: settledAmount ?? this.settledAmount,
      status: status ?? this.status,
      dueDate: dueDate ?? this.dueDate,
      notes: notes ?? this.notes,
      createdAt: createdAt ?? this.createdAt,
      settledAt: settledAt ?? this.settledAt,
    );
  }
}
