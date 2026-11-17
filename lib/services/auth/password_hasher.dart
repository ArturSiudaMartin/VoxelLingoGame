import 'dart:convert';
import 'dart:math';
import 'dart:typed_data';

import 'package:crypto/crypto.dart';
import 'package:flutter/foundation.dart';

/// Password hashing shared by every account store.
///
/// PBKDF2-HMAC-SHA256 with a per-account random salt. Hashes are stored with
/// their parameters (`pbkdf2-sha256$<iterations>$<hash>`) so the cost can be
/// raised later without locking anyone out: an older hash still verifies,
/// and [needsRehash] tells the caller to upgrade it on the next sign-in.
///
/// Hashing runs on a background isolate — at this cost it takes long enough
/// that doing it on the UI thread visibly froze the sign-in button.
class PasswordHasher {
  const PasswordHasher({this.iterations = defaultIterations});

  final int iterations;

  /// High enough to make offline guessing slow, low enough to stay under a
  /// second on a mid-range phone. Hashes made before versioning used 12,000
  /// and are upgraded on sign-in.
  static const int defaultIterations = 150000;
  static const int legacyIterations = 12000;
  static const int _keyLength = 32;
  static const String _scheme = 'pbkdf2-sha256';

  /// Passwords longer than this are refused: stretching a megabyte "password"
  /// would let anyone stall the app.
  static const int maxPasswordLength = 128;

  static String newSalt() {
    final rng = Random.secure();
    return base64Encode(List<int>.generate(16, (_) => rng.nextInt(256)));
  }

  /// Hashes [password] with [salt] into the stored format.
  Future<String> hash(String password, String salt) async {
    final derived = await compute(_derive, (password, salt, iterations));
    return '$_scheme\$$iterations\$$derived';
  }

  /// Checks [password] against a stored hash, in either format.
  Future<bool> verify(String password, String salt, String stored) async {
    final parsed = _parse(stored);
    final derived = await compute(_derive, (password, salt, parsed.iterations));
    return constantTimeEquals(derived, parsed.hash);
  }

  /// Whether [stored] was made with weaker settings than today's.
  bool needsRehash(String stored) => _parse(stored).iterations < iterations;

  static ({int iterations, String hash}) _parse(String stored) {
    final parts = stored.split(r'$');
    if (parts.length == 3 && parts[0] == _scheme) {
      final n = int.tryParse(parts[1]);
      if (n != null && n > 0) return (iterations: n, hash: parts[2]);
    }
    // Pre-versioning format: a bare base64 hash at the old cost.
    return (iterations: legacyIterations, hash: stored);
  }

  /// Compares without stopping at the first difference, so how long a
  /// comparison takes says nothing about how close a guess was.
  static bool constantTimeEquals(String a, String b) {
    final x = utf8.encode(a);
    final y = utf8.encode(b);
    var diff = x.length ^ y.length;
    for (var i = 0; i < min(x.length, y.length); i++) {
      diff |= x[i] ^ y[i];
    }
    return diff == 0;
  }

  static String _derive((String, String, int) args) {
    final (password, salt, iterations) = args;
    final hmac = Hmac(sha256, utf8.encode(password));
    final saltBytes = base64Decode(salt);
    final output = BytesBuilder(copy: false);
    var block = 1;
    while (output.length < _keyLength) {
      var u = hmac.convert([
        ...saltBytes,
        (block >> 24) & 0xFF,
        (block >> 16) & 0xFF,
        (block >> 8) & 0xFF,
        block & 0xFF,
      ]).bytes;
      final acc = Uint8List.fromList(u);
      for (var i = 1; i < iterations; i++) {
        u = hmac.convert(u).bytes;
        for (var j = 0; j < acc.length; j++) {
          acc[j] ^= u[j];
        }
      }
      output.add(acc);
      block++;
    }
    return base64Encode(output.toBytes().sublist(0, _keyLength));
  }
}

/// Slows down password guessing on this device.
///
/// After [freeAttempts] wrong passwords for an email, each further attempt
/// has to wait, doubling from [baseDelay] up to [maxDelay]. Kept in memory:
/// it resets when the app restarts, which is fine for a device-local
/// account — it exists to make guessing at the screen tedious, not to be a
/// server-grade lockout.
class SignInThrottle {
  SignInThrottle({
    this.freeAttempts = 5,
    this.baseDelay = const Duration(seconds: 15),
    this.maxDelay = const Duration(minutes: 15),
    DateTime Function()? clock,
  }) : _clock = clock ?? DateTime.now;

  final int freeAttempts;
  final Duration baseDelay;
  final Duration maxDelay;
  final DateTime Function() _clock;

  final Map<String, ({int failures, DateTime until})> _state = {};

  /// How long [email] must still wait, or null if it may try now.
  Duration? waitFor(String email) {
    final s = _state[email];
    if (s == null) return null;
    final left = s.until.difference(_clock());
    return left > Duration.zero ? left : null;
  }

  void recordFailure(String email) {
    final failures = (_state[email]?.failures ?? 0) + 1;
    var until = _clock();
    if (failures >= freeAttempts) {
      final steps = failures - freeAttempts;
      final ms = baseDelay.inMilliseconds * (1 << min(steps, 16));
      until = until.add(Duration(milliseconds: min(ms, maxDelay.inMilliseconds)));
    }
    _state[email] = (failures: failures, until: until);
  }

  void recordSuccess(String email) => _state.remove(email);
}
