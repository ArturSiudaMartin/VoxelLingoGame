import 'dart:convert';
import 'dart:math';

import 'package:crypto/crypto.dart';

import '../../data/models/user_profile.dart';
import '../../data/store/key_value_store.dart';
import 'auth_service.dart';

/// Device-local accounts.
///
/// Passwords are salted and stretched with PBKDF2-HMAC-SHA256 rather than
/// stored raw. There's no server to protect here, but a plaintext password
/// file on a shared phone is the kind of avoidable carelessness the brief
/// asks us not to commit even while formal compliance work is deferred.
class LocalAuthService implements AuthService {
  LocalAuthService(this._store);

  final KeyValueStore _store;

  /// Cost factor. High enough to be a nuisance to brute force, low enough that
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

    final credentials = await _readCredentials();
    if (credentials.containsKey(normalizedEmail)) {
      throw const AuthFailure('An account with that email already exists.');
    }

    final salt = _randomSalt();
    final userId = 'u_${DateTime.now().microsecondsSinceEpoch}';
    credentials[normalizedEmail] = {
      'userId': userId,
      'salt': salt,
      'hash': _hash(password, salt),
      'provider': AuthProvider.email.name,
    };
    await _store.write(StoreKeys.credentials, credentials);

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
    await saveProfile(profile);
    await _store.write(StoreKeys.session, {'userId': userId});
    return profile;
  }

  @override
  Future<UserProfile> signInWithEmail({
    required String email,
    required String password,
  }) async {
    final normalizedEmail = email.trim().toLowerCase();
    final credentials = await _readCredentials();
    final record = credentials[normalizedEmail];
    // Same message for "no such user" and "wrong password" so the screen
    // doesn't confirm which emails are registered.
    const genericFailure = AuthFailure('Email or password is incorrect.');
    if (record == null) throw genericFailure;

    final salt = record['salt'] as String;
    if (_hash(password, salt) != record['hash']) throw genericFailure;

    final userId = record['userId'] as String;
    final stored = await _store.read(StoreKeys.profile(userId));
    if (stored == null) throw const AuthFailure('Profile data is missing.');

    await _store.write(StoreKeys.session, {'userId': userId});
    return UserProfile.fromJson(stored);
  }

  @override
  Future<UserProfile> signInWithProvider(AuthProvider provider) async {
    // Structured, not implemented. Wiring these up needs `google_sign_in` /
    // `sign_in_with_apple` plus platform config (OAuth client ids, an Apple
    // capability). Everything downstream — profile creation, session storage —
    // already works the same way for any provider, so it's a self-contained
    // job when you get to it.
    throw AuthFailure(
      '${provider.name[0].toUpperCase()}${provider.name.substring(1)} '
      'sign-in is not connected yet. Use email for now.',
    );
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

  // --- internals -----------------------------------------------------------

  void _validate(String email, String password) {
    if (!RegExp(r'^[^@\s]+@[^@\s]+\.[^@\s]+$').hasMatch(email)) {
      throw const AuthFailure('That email address does not look right.');
    }
    if (password.length < 8) {
      throw const AuthFailure('Password must be at least 8 characters.');
    }
  }

  Future<Map<String, dynamic>> _readCredentials() async {
    final raw = await _store.read(StoreKeys.credentials);
    return raw ?? <String, dynamic>{};
  }

  String _randomSalt() {
    final rng = Random.secure();
    final bytes = List<int>.generate(16, (_) => rng.nextInt(256));
    return base64Encode(bytes);
  }

  /// PBKDF2-HMAC-SHA256, hand-rolled because `crypto` doesn't ship it and
  /// pulling another package in for ~15 lines isn't worth it.
  String _hash(String password, String salt) {
    final hmac = Hmac(sha256, utf8.encode(password));
    final saltBytes = base64Decode(salt);
    final output = <int>[];
    var block = 1;

    while (output.length < _keyLength) {
      // U1 = HMAC(password, salt || INT_32_BE(block))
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
