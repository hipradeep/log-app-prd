import '../utils/db_utils.dart';

class UserProfile {
  static const String defaultId = 'default_user';

  final String id;
  final String name;
  final String email;
  final String? photoUrl;
  final int coins;
  final int xp;
  final DateTime? createdAt;
  final DateTime? updatedAt;

  const UserProfile({
    this.id = defaultId,
    this.name = '',
    this.email = '',
    this.photoUrl,
    this.coins = 0,
    this.xp = 0,
    this.createdAt,
    this.updatedAt,
  });

  static DateTime? _parseDate(dynamic value) {
    if (value is int) return DateTime.fromMillisecondsSinceEpoch(value);
    if (value is DateTime) return value;
    if (value is String) return DateTime.tryParse(value);
    return null;
  }

  factory UserProfile.fromMap(String id, Map<String, dynamic> map) {
    return UserProfile(
      id: map['id'] as String? ?? id,
      name: map['name'] as String? ?? '',
      email: map['email'] as String? ?? '',
      photoUrl: map['photoUrl'] as String?,
      coins: (map['coins'] as num?)?.toInt() ?? 0,
      xp: (map['xp'] as num?)?.toInt() ?? 0,
      createdAt: _parseDate(map['createdAt']),
      updatedAt: _parseDate(map['updatedAt']),
    );
  }

  factory UserProfile.fromJson(Map<String, dynamic> json) =>
      UserProfile.fromMap(json['id'] as String? ?? defaultId, json);

  Map<String, dynamic> toMap() {
    final now = DateTime.now();
    return {
      'id': id,
      'name': name,
      'email': email,
      'photoUrl': photoUrl,
      'coins': coins,
      'xp': xp,
      'createdAt': DbUtils.dateToMs(createdAt ?? now),
      'updatedAt': DbUtils.dateToMs(updatedAt ?? now),
    };
  }

  Map<String, dynamic> toJson() {
    return {
      'id': id,
      'name': name,
      'email': email,
      'photoUrl': photoUrl,
      'coins': coins,
      'xp': xp,
      'createdAt': (createdAt ?? DateTime.now()).toIso8601String(),
      'updatedAt': (updatedAt ?? createdAt ?? DateTime.now()).toIso8601String(),
    };
  }

  UserProfile copyWith({
    String? id,
    String? name,
    String? email,
    String? photoUrl,
    int? coins,
    int? xp,
    DateTime? createdAt,
    DateTime? updatedAt,
  }) {
    return UserProfile(
      id: id ?? this.id,
      name: name ?? this.name,
      email: email ?? this.email,
      photoUrl: photoUrl ?? this.photoUrl,
      coins: coins ?? this.coins,
      xp: xp ?? this.xp,
      createdAt: createdAt ?? this.createdAt,
      updatedAt: updatedAt ?? this.updatedAt,
    );
  }
}
