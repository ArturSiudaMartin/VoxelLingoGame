import 'dart:convert';

import 'package:sqflite/sqflite.dart';

import 'models/progress.dart';
import 'progress_repository.dart';
import 'store/app_database.dart';

/// Game state in SQLite, one row per user.
///
/// Progress stays a JSON document in a single column rather than being spread
/// across tables. It's only ever read and written whole, it changes shape as
/// content is authored, and normalising it would buy nothing but migrations.
class SqlProgressRepository implements ProgressRepository {
  SqlProgressRepository(this._database);

  final AppDatabase _database;

  @override
  Future<Progress> load(String userId) async {
    final rows = await _database.db.query(
      'progress',
      where: 'user_id = ?',
      whereArgs: [userId],
      limit: 1,
    );
    if (rows.isEmpty) return Progress();

    final raw = rows.first['progress_json'] as String;
    return Progress.fromJson((jsonDecode(raw) as Map).cast<String, dynamic>());
  }

  @override
  Future<void> save(String userId, Progress progress) async {
    await _database.db.insert(
      'progress',
      {'user_id': userId, 'progress_json': jsonEncode(progress.toJson())},
      conflictAlgorithm: ConflictAlgorithm.replace,
    );
  }
}
