import '../utils/db_utils.dart';

class Contact {
  final String id;
  final String name;
  final String? phone;
  final String? upiId;
  final int avatarColorIndex;
  final DateTime createdAt;

  const Contact({
    required this.id,
    required this.name,
    this.phone,
    this.upiId,
    this.avatarColorIndex = 0,
    required this.createdAt,
  });

  String get initials {
    final parts = name.trim().split(RegExp(r'\s+'));
    if (parts.isEmpty || parts.first.isEmpty) return '?';
    if (parts.length == 1) return parts.first[0].toUpperCase();
    return '${parts.first[0]}${parts.last[0]}'.toUpperCase();
  }

  Map<String, dynamic> toMap() {
    return {
      'id': id,
      'name': name,
      'phone': phone,
      'upiId': upiId,
      'avatarColorIndex': avatarColorIndex,
      'createdAt': DbUtils.dateToMs(createdAt),
    };
  }

  factory Contact.fromMap(Map<String, dynamic> map) {
    return Contact(
      id: map['id'] as String,
      name: map['name'] as String? ?? 'Unknown',
      phone: map['phone'] as String?,
      upiId: map['upiId'] as String?,
      avatarColorIndex: (map['avatarColorIndex'] as num?)?.toInt() ?? 0,
      createdAt: DbUtils.msToDate(map['createdAt'] as int?),
    );
  }

  Contact copyWith({
    String? id,
    String? name,
    String? phone,
    String? upiId,
    int? avatarColorIndex,
    DateTime? createdAt,
  }) {
    return Contact(
      id: id ?? this.id,
      name: name ?? this.name,
      phone: phone ?? this.phone,
      upiId: upiId ?? this.upiId,
      avatarColorIndex: avatarColorIndex ?? this.avatarColorIndex,
      createdAt: createdAt ?? this.createdAt,
    );
  }
}
