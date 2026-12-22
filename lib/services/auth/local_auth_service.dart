import '../../data/models/user_profile.dart';
import '../../data/store/key_value_store.dart';
import '../cloud/cloud_account.dart';
import 'auth_service.dart';
import 'password_hasher.dart';

/// Accounts in a key-value store. Used by the web build (where sqflite has
/// no implementation) and by tests; the device build uses [SqlAuthService].
///
/// Passwords go through the same [PasswordHasher] as the device store:
/// salted, stretched, versioned and compared in constant time.
class LocalAuthService implements AuthService {
  LocalAuthService(
    this._store, {
    PasswordHasher hasher = const PasswordHasher(),
    SignInThrottle? throttle,
  })  : _hasher = hasher,
        _throttle = throttle ?? SignInThrottle();

  final KeyValueStore _store;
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

    final credentials = await _readCredentials();
    if (credentials.containsKey(normalizedEmail)) {
      throw const AuthFailure('An account with that email already exists.');
    }

    final salt = PasswordHasher.newSalt();
    final userId = 'u_${DateTime.now().microsecondsSinceEpoch}';
    credentials[normalizedEmail] = {
      'userId': userId,
      'salt': salt,
      'hash': await _hasher.hash(password, salt),
      'provider': AuthProvider.email.name,
    };
    await _store.write(StoreKeys.credentials, credentials);

    final profile = UserProfile(
      id: userId,
      email: normalizedEmail,
      displayName: AuthInput.name(displayName, fallbackEmail: normalizedEmail),
      provider: AuthProvider.email,
      language: LearningLanguage.spanish,
      level: ProficiencyLevel.beginner,
      createdAt: DateTime.now(),
    );
    await saveProfile(profile);
    await _store.write(StoreKeys.session, {'userId': userId});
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

    final credentials = await _readCredentials();
    final record = credentials[normalizedEmail] as Map<String, dynamic>?;
    if (record == null) {
      // Spend the same time as a real check, so timing doesn't reveal which
      // emails exist.
      await _hasher.hash(password, PasswordHasher.newSalt());
      _throttle.recordFailure(normalizedEmail);
      throw genericFailure;
    }

    final salt = record['salt'] as String;
    final stored = record['hash'] as String;
    if (!await _hasher.verify(password, salt, stored)) {
      _throttle.recordFailure(normalizedEmail);
      throw genericFailure;
    }
    _throttle.recordSuccess(normalizedEmail);

    if (_hasher.needsRehash(stored)) {
      final fresh = PasswordHasher.newSalt();
      record['salt'] = fresh;
      record['hash'] = await _hasher.hash(password, fresh);
      await _store.write(StoreKeys.credentials, credentials);
    }

    final userId = record['userId'] as String;
    final profile = await _store.read(StoreKeys.profile(userId));
    if (profile == null) throw const AuthFailure('Profile data is missing.');

    await _store.write(StoreKeys.session, {'userId': userId});
    return UserProfile.fromJson(profile);
  }

  @override
  Future<UserProfile> signInWithCloudUser(CloudUser user) async {
    final email = AuthInput.email(user.email);
    final credentials = await _readCredentials();

    var record = credentials.values
        .cast<Map<String, dynamic>>()
        .where((r) => r['cloudUid'] == user.uid)
        .firstOrNull;
    if (record == null) {
      record = credentials[email] as Map<String, dynamic>?;
      if (record?['cloudUid'] != null) throw AuthInput.otherAccountEmail;
    }

    final UserProfile profile;
    if (record != null) {
      final stored = await _store.read(StoreKeys.profile(record['userId'] as String));
      if (stored == null) throw const AuthFailure('Profile data is missing.');
      profile = await setCloudUid(UserProfile.fromJson(stored), user.uid);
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
      // No password: an empty hash never matches one.
      credentials[email] = {
        'userId': profile.id,
        'salt': '',
        'hash': '',
        'provider': AuthProvider.google.name,
        'cloudUid': user.uid,
      };
      await _store.write(StoreKeys.credentials, credentials);
      await saveProfile(profile);
    }
    await _store.write(StoreKeys.session, {'userId': profile.id});
    return profile;
  }

  @override
  Future<UserProfile> setCloudUid(UserProfile profile, String? uid) async {
    final credentials = await _readCredentials();
    for (final record in credentials.values.cast<Map<String, dynamic>>()) {
      if (uid != null && record['cloudUid'] == uid && record['userId'] != profile.id) {
        throw AuthInput.otherGoogleAccount;
      }
    }
    credentials.updateAll((_, record) => {
          ...record as Map<String, dynamic>,
          if (record['userId'] == profile.id) 'cloudUid': uid,
        });
    await _store.write(StoreKeys.credentials, credentials);
    final updated = profile.withCloudUid(uid);
    await saveProfile(updated);
    return updated;
  }

  @override
  Future<void> signOut() async {
    await _store.delete(StoreKeys.session);
  }

  @override
  Future<UserProfile?> restoreSession() async {
    final session = await _store.read(StoreKeys.session);
    final userId = session?['userId'] as String?;
    if (userId == null) return null;
    final stored = await _store.read(StoreKeys.profile(userId));
    if (stored == null) return null;
    return UserProfile.fromJson(stored);
  }

  @override
  Future<void> saveProfile(UserProfile profile) async {
    await _store.write(StoreKeys.profile(profile.id), profile.toJson());
  }

  Future<Map<String, dynamic>> _readCredentials() async {
    final raw = await _store.read(StoreKeys.credentials);
    return raw ?? <String, dynamic>{};
  }
}
