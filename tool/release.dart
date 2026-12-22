// Publishes a new version that phones can pick up in Settings > App updates.
//
//   dart run tool/release.dart "What changed"           1.1.2 -> 1.1.3
//   dart run tool/release.dart "What changed" 1.2.0     a version you choose
//   dart run tool/release.dart --dry-run "What changed" checks and builds only
//
// Stops at the first problem. Nothing is pushed or published until the
// analyzer, the tests and the build have all succeeded.

import 'dart:io';

import 'package:crypto/crypto.dart';
import 'package:voxel_lingo/services/update/update_config.dart';

/// The key every published build is signed with, by sha256 of the file.
/// Android refuses an update signed with a different key, and a new PC
/// quietly creates its own, so a mismatch has to stop the release.
const _keystoreSha256 =
    '1c808286488db596294135304554937642d4b0e4455fde866dc4709bf781132c';

const _apk = 'build/app/outputs/flutter-apk/app-arm64-v8a-release.apk';

Future<void> main(List<String> args) async {
  final dryRun = args.contains('--dry-run');
  final words = args.where((a) => a != '--dry-run').toList();
  if (words.isEmpty || words.length > 2) {
    _stop('Say what changed: dart run tool/release.dart "What changed"');
  }
  final notes = words.first;

  final pubspec = File('pubspec.yaml');
  if (!pubspec.existsSync()) _stop('Run this from the project folder.');
  final original = pubspec.readAsStringSync();
  final String next;
  try {
    next = nextVersion(original, words.length == 2 ? words[1] : null);
  } on FormatException catch (e) {
    _stop(e.message);
  }

  await _checkKeystore();
  if (!dryRun) {
    if (await _read('git', ['branch', '--show-current']) != 'main') {
      _stop('Releases are made from main: git switch main');
    }
    if (await _read('git', ['status', '--porcelain']) != '') {
      _stop('Commit your changes first (git status shows them).');
    }
    await _run('git', ['fetch', '--quiet', 'origin']);
    if (await _read('git', ['rev-list', 'HEAD..origin/main']) != '') {
      _stop('GitHub has newer commits: git pull');
    }
    await _run('gh', ['auth', 'status']);
  }

  stdout.writeln('Releasing $next${dryRun ? ' (dry run)' : ''}');
  pubspec.writeAsStringSync(withVersion(original, next));
  try {
    await _run('flutter', ['analyze']);
    await _run('flutter', ['test']);
    await _run('flutter', ['build', 'apk', '--release', '--split-per-abi']);
  } catch (_) {
    pubspec.writeAsStringSync(original);
    rethrow;
  }
  if (dryRun) {
    pubspec.writeAsStringSync(original);
    stdout.writeln('\nDry run passed. Built $_apk; nothing was published.');
    return;
  }

  await _run('git', [
    'commit',
    '--quiet',
    '-m',
    'Version $next',
    'pubspec.yaml',
  ]);
  await _run('git', ['push', '--quiet', 'origin', 'main']);
  await _run('gh', [
    ...['release', 'create', 'v$next', _apk],
    ...['--repo', releasesRepository],
    ...['--title', next.split('+').first, '--notes', notes],
  ]);
  stdout.writeln('\nPublished $next. Phones see it in Settings > App updates.');
}

final _versionLine = RegExp(
  r'^version: (\d+)\.(\d+)\.(\d+)\+(\d+)',
  multiLine: true,
);

/// The version to release: [wanted], or the next patch. The build number
/// always goes up by one, because that is what phones compare.
String nextVersion(String pubspec, [String? wanted]) {
  final match = _versionLine.firstMatch(pubspec);
  if (match == null) {
    throw const FormatException('pubspec.yaml needs "version: 1.2.3+4".');
  }
  final [major, minor, patch, build] = [
    for (var i = 1; i <= 4; i++) int.parse(match.group(i)!),
  ];
  if (wanted != null && !RegExp(r'^\d+\.\d+\.\d+$').hasMatch(wanted)) {
    throw FormatException('"$wanted" is not a version like 1.2.0.');
  }
  return '${wanted ?? '$major.$minor.${patch + 1}'}+${build + 1}';
}

String withVersion(String pubspec, String version) =>
    pubspec.replaceFirst(_versionLine, 'version: $version');

Future<void> _checkKeystore() async {
  final home =
      Platform.environment['USERPROFILE'] ?? Platform.environment['HOME'] ?? '';
  final file = File('$home/.android/debug.keystore');
  if (!file.existsSync() ||
      sha256.convert(await file.readAsBytes()).toString() != _keystoreSha256) {
    _stop(
      '${file.path} is not the key earlier versions were signed with, so '
      'phones would refuse this update. Restore your backup of it.',
    );
  }
}

Future<void> _run(String command, List<String> args) async {
  stdout.writeln('\n> $command ${args.join(' ')}');
  final process = await Process.start(
    command,
    args,
    mode: ProcessStartMode.inheritStdio,
    // flutter is a .bat file on Windows, which only a shell can start.
    runInShell: command == 'flutter',
  );
  if (await process.exitCode != 0) {
    throw ProcessException(command, args, 'failed, so the release stopped');
  }
}

Future<String> _read(String command, List<String> args) async {
  final result = await Process.run(command, args);
  if (result.exitCode != 0) _stop('$command failed: ${result.stderr}');
  return (result.stdout as String).trim();
}

Never _stop(String message) {
  stderr.writeln(message);
  exit(1);
}
