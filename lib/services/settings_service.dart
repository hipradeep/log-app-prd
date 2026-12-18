import 'dart:convert';
import 'package:sqflite/sqflite.dart';
import '../models/user_profile.dart';
import 'database_service.dart';

/// SQLite-backed settings store for app preferences, sync metadata, and profile.
///
/// Legacy file-based [CacheService] remains in use by existing screens during
/// migration. New Phase 2+ services should prefer this service for durable
/// key/value settings that must be included in Drive backups.
class SettingsService {
  Future<Database> get _database async => DatabaseService.instance.database;

  // ─── Generic app_settings ─────────────────────────────────────────────────

  Future<String?> getString(String key) async {
    final db = await _database;
    final rows = await db.query(
      'app_settings',
      columns: ['value'],
      where: 'key = ?',
      whereArgs: [key],
      limit: 1,
    );
    if (rows.isEmpty) return null;
    return rows.first['value'] as String?;
  }

  Future<void> setString(String key, String value) async {
    final db = await _database;
    await db.insert(
      'app_settings',
      {'key': key, 'value': value},
      conflictAlgorithm: ConflictAlgorithm.replace,
    );
    DatabaseService.instance.notifyDataChanged('app_settings');
  }

  Future<bool?> getBool(String key) async {
    final value = await getString(key);
    if (value == null) return null;
    return value == 'true' || value == '1';
  }

  Future<void> setBool(String key, bool value) =>
      setString(key, value ? 'true' : 'false');

  Future<int?> getInt(String key) async {
    final value = await getString(key);
    if (value == null) return null;
    return int.tryParse(value);
  }

  Future<void> setInt(String key, int value) => setString(key, value.toString());

  Future<Map<String, dynamic>?> getJson(String key) async {
    final value = await getString(key);
    if (value == null || value.isEmpty) return null;
    try {
      final decoded = jsonDecode(value);
      if (decoded is Map<String, dynamic>) return decoded;
      if (decoded is Map) return Map<String, dynamic>.from(decoded);
    } catch (_) {
      return null;
    }
    return null;
  }

  Future<void> setJson(String key, Map<String, dynamic> value) =>
      setString(key, jsonEncode(value));

  // ─── Sync metadata ────────────────────────────────────────────────────────

  Future<String?> getSyncValue(String key) async {
    final db = await _database;
    final rows = await db.query(
      'sync_metadata',
      columns: ['value'],
      where: 'key = ?',
      whereArgs: [key],
      limit: 1,
    );
    if (rows.isEmpty) return null;
    return rows.first['value'] as String?;
  }

  Future<void> setSyncValue(String key, String value) async {
    final db = await _database;
    await db.insert(
      'sync_metadata',
      {'key': key, 'value': value},
      conflictAlgorithm: ConflictAlgorithm.replace,
    );
  }

  Future<void> removeSyncValue(String key) async {
    final db = await _database;
    await db.delete('sync_metadata', where: 'key = ?', whereArgs: [key]);
  }

  // ─── User profile ─────────────────────────────────────────────────────────

  Future<UserProfile> getUserProfile() async {
    final db = await _database;
    final rows = await db.query(
      'user_profile',
      where: 'id = ?',
      whereArgs: [UserProfile.defaultId],
      limit: 1,
    );
    if (rows.isEmpty) return const UserProfile();
    return UserProfile.fromMap(UserProfile.defaultId, rows.first);
  }

  Future<void> saveUserProfile(UserProfile profile) async {
    final db = await _database;
    final map = profile.toMap();
    map['updatedAt'] = DateTime.now().millisecondsSinceEpoch;
    await db.insert(
      'user_profile',
      map,
      conflictAlgorithm: ConflictAlgorithm.replace,
    );
    DatabaseService.instance.notifyDataChanged('user_profile');
  }

  Future<void> awardProfileCoinsAndXp({required int coins, required int xp}) async {
    final profile = await getUserProfile();
    await saveUserProfile(
      profile.copyWith(coins: profile.coins + coins, xp: profile.xp + xp),
    );
  }
}
