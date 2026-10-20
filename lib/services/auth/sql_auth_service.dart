import 'dart:convert';
import 'dart:math';

import 'package:crypto/crypto.dart';
import 'package:sqflite/sqflite.dart';

import '../../data/models/avatar.dart';
import '../../data/models/user_profile.dart';
import '../../data/store/app_database.dart';
import 'auth_service.dart';

/// Accounts stored in SQLite.
///
/// Passwords are salted and stretched with PBKDF2-HMAC-SHA256 rather than
/// stored raw. There's no server to protect, but a plaintext password on a
/// shared phone is the kind of avoidable carelessness worth not committing
/// even while formal compliance work is deferred.
class SqlAuthService implements AuthService {
  SqlAuthService(this._database);

  final AppDatabase _database;

  /// Cost factor: enough to be a nuisance to brute force, fast enough that
  /// sign-in stays instant on a mid-range phone.
  static const int _iterations = 12000;
  static const int _keyLength = 32;

  @override
  Future<UserProfile> signUpWithEmail({
    required String email,
    required String password,
    required String displayName,
  }) async {
    final normalizedEmail = email.trim().toLowerCase();
    _validate(normalizedEmail, password);

    final db = _database.db;
    final existing = await db.query(
      'accounts',
      where: 'email = ?',
      whereArgs: [normalizedEmail],
      limit: 1,
    );
    if (existing.isNotEmpty) {
      throw const AuthFailure('An account with that email already exists.');
    }

    final salt = _randomSalt();
    final userId = 'u_${DateTime.now().microsecondsSinceEpoch}';
    final profile = UserProfile(
      id: userId,
      email: normalizedEmail,
      displayName: displayName.trim().isEmpty
          ? normalizedEmail.split('@').first
          : displayName.trim(),
      provider: AuthProvider.email,
      language: LearningLanguage.spanish,
      level: ProficiencyLevel.beginner,
      createdAt: DateTime.now(),
    );

    // One transaction: an interrupted sign-up must not leave an account with
    // no profile, which is exactly how the old file store could break.
    await db.transaction((txn) async {
      await txn.insert('accounts', {
        'user_id': userId,
        'email': normalizedEmail,
        'password_salt': salt,
        'password_hash': _hash(password, salt),
        'provider': AuthProvider.email.name,
        'created_at': profile.createdAt.toIso8601String(),
      });
      await txn.insert('profiles', _profileRow(profile));
      await txn.delete('session');
      await txn.insert('session', {'id': 1, 'user_id': userId});
    });

    return profile;
  }

  @override
  Future<UserProfile> signInWithEmail({
    required String email,
    required String password,
  }) async {
    final normalizedEmail = email.trim().toLowerCase();
    final db = _database.db;

    // Same message for "no such user" and "wrong password" so the screen
    // doesn't confirm which emails are registered.
    const genericFailure = AuthFailure('Email or password is incorrect.');

    final rows = await db.query(
      'accounts',
      where: 'email = ?',
      whereArgs: [normalizedEmail],
      limit: 1,
    );
    if (rows.isEmpty) throw genericFailure;

    final account = rows.first;
    final salt = account['password_salt'] as String;
    if (_hash(password, salt) != account['password_hash']) throw genericFailure;

    final userId = account['user_id'] as String;
    final profile = await _readProfile(userId);
    if (profile == null) throw const AuthFailure('Profile data is missing.');

    await db.transaction((txn) async {
      await txn.delete('session');
      await txn.insert('session', {'id': 1, 'user_id': userId});
    });
    return profile;
  }

  @override
  Future<UserProfile> signInWithProvider(AuthProvider provider) async {
    // Structured, not implemented. Wiring these up needs `google_sign_in` /
    // `sign_in_with_apple` plus platform config (OAuth client ids, an Apple
    // capability). Everything downstream already works the same way for any
    // provider, so it's a self-contained job when you get to it.
    throw AuthFailure(
      '${provider.name[0].toUpperCase()}${provider.name.substring(1)} '
      'sign-in is not connected yet. Use email for now.',
    );
  }

  @override
  Future<void> signOut() async {
    await _database.db.delete('session');
  }

  @override
  Future<UserProfile?> restoreSession() async {
    final rows = await _database.db.query('session', limit: 1);
    if (rows.isEmpty) return null;
    return _readProfile(rows.first['user_id'] as String);
  }

  @override
  Future<void> saveProfile(UserProfile profile) async {
    await _database.db.insert(
      'profiles',
      _profileRow(profile),
      // The profile row always exists by this point; replace is simply the
      // cheapest correct upsert.
      conflictAlgorithm: ConflictAlgorithm.replace,
    );
  }

  // --- internals -----------------------------------------------------------

  Map<String, Object?> _profileRow(UserProfile profile) => {
        'user_id': profile.id,
        'display_name': profile.displayName,
        'language': profile.language.code,
        'level': profile.level.id,
        'avatar_json': jsonEncode(profile.avatar.toJson()),
        'settings_json': jsonEncode(profile.settings.toJson()),
        'placement_taken': profile.placementTaken ? 1 : 0,
        'intro_completed': profile.introCompleted ? 1 : 0,
        'avatar_chosen': profile.avatarChosen ? 1 : 0,
      };

  Future<UserProfile?> _readProfile(String userId) async {
    final db = _database.db;
    final rows = await db.rawQuery(
      '''
      SELECT p.*, a.email, a.provider, a.created_at
      FROM profiles p
      JOIN accounts a ON a.user_id = p.user_id
      WHERE p.user_id = ?
      LIMIT 1
      ''',
      [userId],
    );
    if (rows.isEmpty) return null;
    final row = rows.first;

    return UserProfile(
      id: userId,
      email: row['email'] as String,
      displayName: row['display_name'] as String,
      provider: AuthProvider.values.firstWhere(
        (p) => p.name == row['provider'],
        orElse: () => AuthProvider.email,
      ),
      language: LearningLanguage.fromCode(row['language'] as String),
      level: ProficiencyLevel.fromId(row['level'] as String),
      createdAt:
          DateTime.tryParse(row['created_at'] as String? ?? '') ?? DateTime.now(),
      avatar: AvatarConfig.fromJson(
        (jsonDecode(row['avatar_json'] as String) as Map).cast<String, dynamic>(),
      ),
      settings: AppSettings.fromJson(
        (jsonDecode(row['settings_json'] as String) as Map)
            .cast<String, dynamic>(),
      ),
      placementTaken: (row['placement_taken'] as int? ?? 0) == 1,
      introCompleted: (row['intro_completed'] as int? ?? 0) == 1,
      avatarChosen: (row['avatar_chosen'] as int? ?? 0) == 1,
    );
  }

  void _validate(String email, String password) {
    if (!RegExp(r'^[^@\s]+@[^@\s]+\.[^@\s]+$').hasMatch(email)) {
      throw const AuthFailure('That email address does not look right.');
    }
    if (password.length < 8) {
      throw const AuthFailure('Password must be at least 8 characters.');
    }
  }

  String _randomSalt() {
    final rng = Random.secure();
    return base64Encode(List<int>.generate(16, (_) => rng.nextInt(256)));
  }

  /// PBKDF2-HMAC-SHA256, hand-rolled because `crypto` doesn't ship it and
  /// pulling in another package for ~15 lines isn't worth it.
  String _hash(String password, String salt) {
    final hmac = Hmac(sha256, utf8.encode(password));
    final saltBytes = base64Decode(salt);
    final output = <int>[];
    var block = 1;

    while (output.length < _keyLength) {
      var u = hmac.convert([...saltBytes, ..._intToBytes(block)]).bytes;
      final acc = List<int>.from(u);
      for (var i = 1; i < _iterations; i++) {
        u = hmac.convert(u).bytes;
        for (var j = 0; j < acc.length; j++) {
          acc[j] ^= u[j];
        }
      }
      output.addAll(acc);
      block++;
    }
    return base64Encode(output.sublist(0, _keyLength));
  }

  List<int> _intToBytes(int value) => [
        (value >> 24) & 0xFF,
        (value >> 16) & 0xFF,
        (value >> 8) & 0xFF,
        value & 0xFF,
      ];
}
