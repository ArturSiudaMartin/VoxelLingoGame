import 'dart:convert';

import 'package:sqflite/sqflite.dart';

import '../../data/models/avatar.dart';
import '../../data/models/user_profile.dart';
import '../../data/store/app_database.dart';
import '../cloud/cloud_account.dart';
import 'auth_service.dart';
import 'password_hasher.dart';

/// Accounts stored in SQLite.
///
/// Passwords are salted and stretched (see [PasswordHasher]) rather than
/// stored raw, every query is parameterised, sign-up is one transaction, and
/// repeated wrong passwords are slowed down by [SignInThrottle]. There's no
/// server to protect, but a readable password on a shared phone is the kind
/// of avoidable carelessness worth not committing.
class SqlAuthService implements AuthService {
  SqlAuthService(
    this._database, {
    PasswordHasher hasher = const PasswordHasher(),
    SignInThrottle? throttle,
  })  : _hasher = hasher,
        _throttle = throttle ?? SignInThrottle();

  final AppDatabase _database;
  final PasswordHasher _hasher;
  final SignInThrottle _throttle;

  @override
  Future<UserProfile> signUpWithEmail({
    required String email,
    required String password,
    required String displayName,
  }) async {
    final normalizedEmail = AuthInput.email(email);
    AuthInput.validateEmail(normalizedEmail);
    AuthInput.validateNewPassword(password);

    final db = _database.db;
    final existing = await db.query(
      'accounts',
      columns: ['user_id'],
      where: 'email = ?',
      whereArgs: [normalizedEmail],
      limit: 1,
    );
    if (existing.isNotEmpty) {
      throw const AuthFailure('An account with that email already exists.');
    }

    final salt = PasswordHasher.newSalt();
    final hash = await _hasher.hash(password, salt);
    final userId = 'u_${DateTime.now().microsecondsSinceEpoch}';
    final profile = UserProfile(
      id: userId,
      email: normalizedEmail,
      displayName: AuthInput.name(displayName, fallbackEmail: normalizedEmail),
      provider: AuthProvider.email,
      language: LearningLanguage.spanish,
      level: ProficiencyLevel.beginner,
      createdAt: DateTime.now(),
    );

    // One transaction: an interrupted sign-up must not leave an account with
    // no profile.
    try {
      await db.transaction((txn) async {
        await txn.insert('accounts', {
          'user_id': userId,
          'email': normalizedEmail,
          'password_salt': salt,
          'password_hash': hash,
          'provider': AuthProvider.email.name,
          'created_at': profile.createdAt.toIso8601String(),
        });
        await txn.insert('profiles', _profileRow(profile));
        await txn.delete('session');
        await txn.insert('session', {'id': 1, 'user_id': userId});
      });
    } on DatabaseException catch (e) {
      // Two sign-ups racing for one email: the UNIQUE constraint wins.
      if (e.isUniqueConstraintError()) {
        throw const AuthFailure('An account with that email already exists.');
      }
      rethrow;
    }

    return profile;
  }

  @override
  Future<UserProfile> signInWithEmail({
    required String email,
    required String password,
  }) async {
    final normalizedEmail = AuthInput.email(email);
    final wait = _throttle.waitFor(normalizedEmail);
    if (wait != null) throw AuthInput.tooManyAttempts(wait);

    // Same message for "no such user" and "wrong password" so the screen
    // doesn't confirm which emails are registered.
    const genericFailure = AuthFailure('Email or password is incorrect.');
    if (password.length > AuthInput.maxPasswordLength) throw genericFailure;

    final db = _database.db;
    final rows = await db.query(
      'accounts',
      where: 'email = ?',
      whereArgs: [normalizedEmail],
      limit: 1,
    );
    if (rows.isEmpty) {
      // Spend the same time as a real check so timing doesn't reveal which
      // emails exist.
      await _hasher.hash(password, PasswordHasher.newSalt());
      _throttle.recordFailure(normalizedEmail);
      throw genericFailure;
    }

    final account = rows.first;
    final salt = account['password_salt'] as String;
    final stored = account['password_hash'] as String;
    if (!await _hasher.verify(password, salt, stored)) {
      _throttle.recordFailure(normalizedEmail);
      throw genericFailure;
    }
    _throttle.recordSuccess(normalizedEmail);

    final userId = account['user_id'] as String;

    // Hashes made at an older, cheaper cost are upgraded now, while the
    // plain password is briefly in hand.
    if (_hasher.needsRehash(stored)) {
      final fresh = PasswordHasher.newSalt();
      await db.update(
        'accounts',
        {'password_salt': fresh, 'password_hash': await _hasher.hash(password, fresh)},
        where: 'user_id = ?',
        whereArgs: [userId],
      );
    }

    final profile = await _readProfile(userId);
    if (profile == null) throw const AuthFailure('Profile data is missing.');

    await db.transaction((txn) async {
      await txn.delete('session');
      await txn.insert('session', {'id': 1, 'user_id': userId});
    });
    return profile;
  }

  @override
  Future<UserProfile> signInWithCloudUser(CloudUser user) async {
    final email = AuthInput.email(user.email);
    final db = _database.db;
    final rows = await db.query(
      'accounts',
      columns: ['user_id', 'cloud_uid'],
      where: 'cloud_uid = ? OR email = ?',
      whereArgs: [user.uid, email],
    );
    final row = rows.where((r) => r['cloud_uid'] == user.uid).firstOrNull ??
        rows.firstOrNull;

    final UserProfile profile;
    if (row != null) {
      if (row['cloud_uid'] != null && row['cloud_uid'] != user.uid) {
        throw AuthInput.otherAccountEmail;
      }
      final stored = await _readProfile(row['user_id'] as String);
      if (stored == null) throw const AuthFailure('Profile data is missing.');
      profile = await setCloudUid(stored, user.uid);
    } else {
      profile = UserProfile(
        id: 'u_${DateTime.now().microsecondsSinceEpoch}',
        email: email,
        displayName: AuthInput.name(user.displayName, fallbackEmail: email),
        provider: AuthProvider.google,
        language: LearningLanguage.spanish,
        level: ProficiencyLevel.beginner,
        createdAt: DateTime.now(),
        cloudUid: user.uid,
      );
    }

    await db.transaction((txn) async {
      if (row == null) {
        await txn.insert('accounts', {
          'user_id': profile.id,
          'email': email,
          // No password: an empty hash never matches one.
          'password_salt': '',
          'password_hash': '',
          'provider': AuthProvider.google.name,
          'created_at': profile.createdAt.toIso8601String(),
          'cloud_uid': user.uid,
        });
        await txn.insert('profiles', _profileRow(profile));
      }
      await txn.delete('session');
      await txn.insert('session', {'id': 1, 'user_id': profile.id});
    });
    return profile;
  }

  @override
  Future<UserProfile> setCloudUid(UserProfile profile, String? uid) async {
    try {
      await _database.db.update(
        'accounts',
        {'cloud_uid': uid},
        where: 'user_id = ?',
        whereArgs: [profile.id],
      );
    } on DatabaseException catch (e) {
      if (e.isUniqueConstraintError()) throw AuthInput.otherGoogleAccount;
      rethrow;
    }
    return profile.withCloudUid(uid);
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
      SELECT p.*, a.email, a.provider, a.created_at, a.cloud_uid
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
      createdAt: DateTime.tryParse(row['created_at'] as String? ?? '') ?? DateTime.now(),
      cloudUid: row['cloud_uid'] as String?,
      avatar: AvatarConfig.fromJson(_jsonMap(row['avatar_json'])),
      settings: AppSettings.fromJson(_jsonMap(row['settings_json'])),
      placementTaken: (row['placement_taken'] as int? ?? 0) == 1,
      introCompleted: (row['intro_completed'] as int? ?? 0) == 1,
      avatarChosen: (row['avatar_chosen'] as int? ?? 0) == 1,
    );
  }

  /// A corrupt JSON column falls back to defaults instead of locking the
  /// learner out of their account.
  static Map<String, dynamic> _jsonMap(Object? raw) {
    if (raw is! String) return const {};
    try {
      final decoded = jsonDecode(raw);
      return decoded is Map ? decoded.cast<String, dynamic>() : const {};
    } on FormatException {
      return const {};
    }
  }
}
