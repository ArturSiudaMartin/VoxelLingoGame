import 'dart:convert';

import 'package:crypto/crypto.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:voxel_lingo/data/models/user_profile.dart';
import 'package:voxel_lingo/data/store/key_value_store.dart';
import 'package:voxel_lingo/data/store/memory_store.dart';
import 'package:voxel_lingo/services/auth/auth_service.dart';
import 'package:voxel_lingo/services/auth/local_auth_service.dart';
import 'package:voxel_lingo/services/auth/password_hasher.dart';
import 'package:voxel_lingo/services/cloud/cloud_account.dart';

/// Account security: hashing, upgrades, guessing, enumeration and input.
void main() {
  // Real hashes at a low cost, so the suite stays fast.
  const fast = PasswordHasher(iterations: 2000);

  group('PasswordHasher', () {
    test('a password verifies against its own hash only', () async {
      final salt = PasswordHasher.newSalt();
      final hash = await fast.hash('correct horse', salt);
      expect(await fast.verify('correct horse', salt, hash), isTrue);
      expect(await fast.verify('correct hors', salt, hash), isFalse);
      expect(await fast.verify('Correct horse', salt, hash), isFalse);
    });

    test('never stores the password itself', () async {
      final hash = await fast.hash('hunter2hunter2', PasswordHasher.newSalt());
      expect(hash.contains('hunter2'), isFalse);
      expect(hash.startsWith(r'pbkdf2-sha256$2000$'), isTrue);
    });

    test('salts are random, so equal passwords hash differently', () async {
      final a = await fast.hash('same password', PasswordHasher.newSalt());
      final b = await fast.hash('same password', PasswordHasher.newSalt());
      expect(a, isNot(b));
      expect(PasswordHasher.newSalt(), isNot(PasswordHasher.newSalt()));
    });

    test('matches the PBKDF2-HMAC-SHA256 test vector', () async {
      // RFC 7914 §11: P="passwd", S="salt", c=1, dkLen=64 (first 32 bytes).
      const hasher = PasswordHasher(iterations: 1);
      final hash = await hasher.hash('passwd', base64Encode(utf8.encode('salt')));
      final derived = base64Decode(hash.split(r'$').last);
      expect(
        derived.map((b) => b.toRadixString(16).padLeft(2, '0')).join(),
        '55ac046e56e3089fec1691c22544b605f94185216dde0465e68b9d57c20dacbc',
      );
    });

    test('verifies hashes made before versioning, and asks to upgrade them', () async {
      final salt = PasswordHasher.newSalt();
      // The old format: bare base64, 12,000 rounds.
      final legacy = _legacyHash('old password', salt);
      const current = PasswordHasher();
      expect(await current.verify('old password', salt, legacy), isTrue);
      expect(await current.verify('wrong', salt, legacy), isFalse);
      expect(current.needsRehash(legacy), isTrue);
      expect(current.needsRehash(r'pbkdf2-sha256$150000$abc'), isFalse);
    });

    test('compares in constant time', () {
      expect(PasswordHasher.constantTimeEquals('abc', 'abc'), isTrue);
      expect(PasswordHasher.constantTimeEquals('abc', 'abd'), isFalse);
      expect(PasswordHasher.constantTimeEquals('abc', 'abcd'), isFalse);
      expect(PasswordHasher.constantTimeEquals('', ''), isTrue);
    });

    test('the default cost is a modern one', () {
      expect(PasswordHasher.defaultIterations, greaterThanOrEqualTo(100000));
    });
  });

  group('SignInThrottle', () {
    test('allows a few mistakes, then makes each guess wait longer', () {
      var now = DateTime(2026);
      final throttle = SignInThrottle(clock: () => now);
      for (var i = 0; i < 4; i++) {
        throttle.recordFailure('a@b.c');
        expect(throttle.waitFor('a@b.c'), isNull);
      }
      throttle.recordFailure('a@b.c');
      final first = throttle.waitFor('a@b.c')!;
      now = now.add(first + const Duration(seconds: 1));
      expect(throttle.waitFor('a@b.c'), isNull);
      throttle.recordFailure('a@b.c');
      expect(throttle.waitFor('a@b.c')!, greaterThan(first));
    });

    test('caps the wait and forgets on success', () {
      final now = DateTime(2026);
      final throttle = SignInThrottle(clock: () => now);
      for (var i = 0; i < 40; i++) {
        throttle.recordFailure('x@y.z');
      }
      expect(throttle.waitFor('x@y.z')!, lessThanOrEqualTo(const Duration(minutes: 15)));
      throttle.recordSuccess('x@y.z');
      expect(throttle.waitFor('x@y.z'), isNull);
    });

    test('one account being guessed does not lock another', () {
      final throttle = SignInThrottle();
      for (var i = 0; i < 10; i++) {
        throttle.recordFailure('victim@x.y');
      }
      expect(throttle.waitFor('other@x.y'), isNull);
    });
  });

  group('accounts', () {
    late MemoryStore store;
    late LocalAuthService auth;

    setUp(() {
      store = MemoryStore();
      auth = LocalAuthService(store, hasher: fast);
    });

    Future<UserProfile> signUp({
      String email = 'Ana@Example.com ',
      String password = 'longenough',
      String name = 'Ana',
    }) =>
        auth.signUpWithEmail(email: email, password: password, displayName: name);

    test('sign up then sign in, with the email normalised', () async {
      final created = await signUp();
      expect(created.email, 'ana@example.com');
      await auth.signOut();
      final back = await auth.signInWithEmail(email: 'ANA@example.com', password: 'longenough');
      expect(back.id, created.id);
    });

    test('the stored record never contains the password', () async {
      await signUp(password: 'my secret phrase');
      final raw = jsonEncode(await store.read(StoreKeys.credentials));
      expect(raw.contains('my secret phrase'), isFalse);
    });

    test('the same message for unknown email and wrong password', () async {
      await signUp();
      Future<String> fail(String email, String password) async {
        try {
          await auth.signInWithEmail(email: email, password: password);
          return 'signed in';
        } on AuthFailure catch (e) {
          return e.message;
        }
      }

      final wrongPassword = await fail('ana@example.com', 'not the one');
      final unknownEmail = await fail('nobody@example.com', 'whatever1');
      expect(wrongPassword, unknownEmail);
    });

    test('rejects weak, oversized and malformed input', () async {
      await expectLater(signUp(password: 'short'), throwsA(isA<AuthFailure>()));
      await expectLater(signUp(password: 'x' * 129), throwsA(isA<AuthFailure>()));
      await expectLater(signUp(email: 'not-an-email'), throwsA(isA<AuthFailure>()));
      await expectLater(signUp(email: '${'a' * 250}@b.co'), throwsA(isA<AuthFailure>()));
    });

    test('refuses a second account for one email', () async {
      await signUp();
      await expectLater(signUp(email: 'ana@example.com'), throwsA(isA<AuthFailure>()));
    });

    test('cleans display names', () async {
      final p = await signUp(
        name: '  Ana${String.fromCharCode(0)}${String.fromCharCode(0x202E)}  María${String.fromCharCode(10)} ',
      );
      expect(p.displayName, 'Ana María');
      final long = await signUp(email: 'b@c.de', name: 'x' * 100);
      expect(long.displayName.length, AuthInput.maxNameLength);
      final blank = await signUp(email: 'carla@d.es', name: '   ');
      expect(blank.displayName, 'carla');
    });

    test('locks out repeated guessing', () async {
      await signUp();
      for (var i = 0; i < 5; i++) {
        await expectLater(
          auth.signInWithEmail(email: 'ana@example.com', password: 'guess$i guess'),
          throwsA(isA<AuthFailure>()),
        );
      }
      // Even the right password has to wait now.
      await expectLater(
        auth.signInWithEmail(email: 'ana@example.com', password: 'longenough'),
        throwsA(predicate((e) => e is AuthFailure && e.message.startsWith('Too many attempts'))),
      );
    });

    test('upgrades an old, cheap hash on the next sign-in', () async {
      final created = await signUp();
      final creds = (await store.read(StoreKeys.credentials))!;
      final record = (creds['ana@example.com'] as Map).cast<String, dynamic>();
      final salt = record['salt'] as String;
      record['hash'] = _legacyHash('longenough', salt);
      creds['ana@example.com'] = record;
      await store.write(StoreKeys.credentials, creds);

      // Any cost above the legacy 12,000 counts as an upgrade.
      final upgrading = LocalAuthService(store, hasher: const PasswordHasher(iterations: 13000));
      final back = await upgrading.signInWithEmail(email: 'ana@example.com', password: 'longenough');
      expect(back.id, created.id);
      final after = ((await store.read(StoreKeys.credentials))!['ana@example.com'] as Map)['hash'] as String;
      expect(after.startsWith(r'pbkdf2-sha256$'), isTrue);
    });

    test('an account made with Google has no password that works', () async {
      await auth.signInWithCloudUser(
        const CloudUser(uid: 'g1', email: 'ana@example.com', displayName: 'Ana'),
      );
      for (final guess in ['', ' ', 'longenough']) {
        await expectLater(
          auth.signInWithEmail(email: 'ana@example.com', password: guess),
          throwsA(isA<AuthFailure>()),
        );
      }
    });
  });
}

/// The pre-versioning hash, computed the way the app used to.
String _legacyHash(String password, String salt) {
  final hmac = Hmac(sha256, utf8.encode(password));
  final saltBytes = base64Decode(salt);
  var u = hmac.convert([...saltBytes, 0, 0, 0, 1]).bytes;
  final acc = List<int>.from(u);
  for (var i = 1; i < 12000; i++) {
    u = hmac.convert(u).bytes;
    for (var j = 0; j < acc.length; j++) {
      acc[j] ^= u[j];
    }
  }
  return base64Encode(acc);
}
