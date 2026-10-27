import 'package:sqflite/sqflite.dart';
import '../database/local_database.dart';
import '../database/db_extensions.dart';

typedef UserRow = Map<String, dynamic>;

/// DAO for the [users] table.
class UserDao {
  final LocalDatabase _db;

  UserDao({LocalDatabase? db}) : _db = db ?? LocalDatabase.instance;

  Future<Database> get _database => _db.database;

  /// Ensures a user row exists to satisfy foreign key constraints.
  Future<void> ensureUserExists({
    required String userId,
    required String email,
    required String fullName,
    String? avatarUrl,
  }) async {
    final db = await _database;
    await db.insert(
      'users',
      {
        'user_id': userId,
        'email': email,
        'full_name': fullName,
        'avatar_url': avatarUrl,
        'created_at': DateTime.now().toUtcIso(),
        'updated_at': DateTime.now().toUtcIso(),
      },
      conflictAlgorithm: ConflictAlgorithm.ignore,
    );
  }

  Future<void> insertUser(UserRow user) async {
    final db = await _database;
    await db.insert(
      'users',
      _toDbRow(user),
      conflictAlgorithm: ConflictAlgorithm.replace,
    );
  }

  Future<UserRow?> getUserById(String userId) async {
    final db = await _database;
    final rows = await db.query(
      'users',
      where: 'user_id = ?',
      whereArgs: [userId],
      limit: 1,
    );
    return rows.isEmpty ? null : rows.first;
  }

  Future<void> updateUser(UserRow user) async {
    final db = await _database;
    final row = _toDbRow(user)
      ..['updated_at'] = DateTime.now().toUtcIso();
    await db.update(
      'users',
      row,
      where: 'user_id = ?',
      whereArgs: [user['user_id']],
    );
  }

  Map<String, dynamic> _toDbRow(UserRow user) {
    final r = Map<String, dynamic>.from(user);
    if (r['created_at'] is DateTime) r['created_at'] = (r['created_at'] as DateTime).toUtcIso();
    if (r['updated_at'] is DateTime) r['updated_at'] = (r['updated_at'] as DateTime).toUtcIso();
    return r;
  }
}
