import 'dart:async';
import 'dart:convert';
import 'dart:io';

import 'package:crypto/crypto.dart';
import 'package:flutter/services.dart';

/// The build that is running now, as Android reports it.
class InstalledApp {
  const InstalledApp({required this.version, required this.build});

  /// The human version, e.g. `1.1.0`.
  final String version;

  /// The pubspec build number (the `+N`), as release tags carry it.
  final int build;

  /// Per-ABI APKs (`--split-per-abi`) report `abi * 1000 + build` to Android,
  /// e.g. 2003 for arm64 build 3. Strip the ABI part so the number compares
  /// with the `+N` in a release tag.
  static int buildFromVersionCode(int versionCode) => versionCode % 1000;
}

/// A newer build the feed offers.
class AvailableUpdate {
  const AvailableUpdate({
    required this.version,
    required this.build,
    required this.apkUrl,
    required this.sizeBytes,
    required this.pageUrl,
    this.sha256,
    this.notes = '',
  });

  final String version;
  final int build;
  final Uri apkUrl;
  final int sizeBytes;

  /// Where a person can fetch it by hand when it is too big to fetch here.
  final Uri pageUrl;

  /// Lower-case hex. Without one the download can't be checked, so it isn't
  /// installed from inside the app.
  final String? sha256;
  final String notes;

  /// "Not huge": small enough to fetch over a phone connection without
  /// asking twice. Anything bigger is left to the release page.
  static const maxInAppBytes = 60 * 1024 * 1024;

  bool get fitsInApp =>
      sizeBytes > 0 && sizeBytes <= maxInAppBytes && sha256 != null;

  String get sizeLabel {
    final mb = sizeBytes / (1024 * 1024);
    return '${mb < 10 ? mb.toStringAsFixed(1) : mb.round()} MB';
  }
}

/// What a check found.
sealed class UpdateCheck {
  const UpdateCheck();
}

class UpToDate extends UpdateCheck {
  const UpToDate(this.installed);
  final InstalledApp installed;
}

class UpdateFound extends UpdateCheck {
  const UpdateFound(this.installed, this.update);
  final InstalledApp installed;
  final AvailableUpdate update;
}

class CheckFailed extends UpdateCheck {
  const CheckFailed(this.message);
  final String message;
}

/// Where new builds are announced.
abstract class UpdateFeed {
  /// The newest published build, or null when nothing is published yet.
  Future<AvailableUpdate?> latest();
}

/// Fetches a URL as text. Swappable so tests never touch the network.
typedef FetchText = Future<String> Function(Uri url);

/// Reads the latest GitHub release of a public repository.
///
/// A release is tagged `v<version>+<build>` (e.g. `v1.1.0+2`) and carries the
/// arm64 APK as an asset. GitHub publishes a sha256 digest for every asset,
/// which is what the download is checked against.
class GithubReleaseFeed implements UpdateFeed {
  GithubReleaseFeed(this.repo, {FetchText? fetch}) : _fetch = fetch ?? _httpGet;

  /// `owner/name` of a public repository that holds only releases.
  final String repo;
  final FetchText _fetch;

  @override
  Future<AvailableUpdate?> latest() async {
    final String body;
    try {
      body = await _fetch(
        Uri.https('api.github.com', '/repos/$repo/releases/latest'),
      );
    } on HttpException catch (e) {
      // 404: the repository has no release yet.
      if (e.message.contains('404')) return null;
      rethrow;
    }
    return parse(jsonDecode(body) as Map<String, dynamic>);
  }

  /// Turns one release from the GitHub API into an update, or null when the
  /// release isn't one this app can use.
  static AvailableUpdate? parse(Map<String, dynamic> release) {
    if (release['draft'] == true || release['prerelease'] == true) return null;
    final tag = (release['tag_name'] as String? ?? '').trim();
    final match = RegExp(r'^v?(\d+\.\d+\.\d+)\+(\d+)$').firstMatch(tag);
    if (match == null) return null;

    final assets = (release['assets'] as List? ?? const [])
        .cast<Map<String, dynamic>>();
    final apks = assets
        .where((a) => (a['name'] as String? ?? '').endsWith('.apk'))
        .toList();
    if (apks.isEmpty) return null;
    // Nearly every phone in use is 64-bit ARM; prefer that build.
    final apk = apks.firstWhere(
      (a) => (a['name'] as String).contains('arm64'),
      orElse: () => apks.first,
    );

    final url = Uri.tryParse(apk['browser_download_url'] as String? ?? '');
    final page = Uri.tryParse(release['html_url'] as String? ?? '');
    if (url == null || url.scheme != 'https' || page == null) return null;

    final digest = apk['digest'] as String?;
    final sha = digest != null && digest.startsWith('sha256:')
        ? digest.substring(7).toLowerCase()
        : null;

    return AvailableUpdate(
      version: match.group(1)!,
      build: int.parse(match.group(2)!),
      apkUrl: url,
      sizeBytes: (apk['size'] as num?)?.toInt() ?? 0,
      pageUrl: page,
      sha256: sha,
      notes: (release['body'] as String? ?? '').trim(),
    );
  }

  static Future<String> _httpGet(Uri url) async {
    final client = HttpClient()
      ..connectionTimeout = const Duration(seconds: 12);
    try {
      final request = await client.getUrl(url);
      request.headers.set(
        HttpHeaders.acceptHeader,
        'application/vnd.github+json',
      );
      request.headers.set(HttpHeaders.userAgentHeader, 'voxel-lingo-app');
      final response = await request.close().timeout(
        const Duration(seconds: 20),
      );
      final body = await response.transform(utf8.decoder).join();
      if (response.statusCode != 200) {
        throw HttpException('HTTP ${response.statusCode}', uri: url);
      }
      return body;
    } finally {
      client.close();
    }
  }
}

/// The phone side: which build is running, and handing an APK to Android's
/// installer. Implemented natively in `MainActivity.kt`.
abstract class UpdatePlatform {
  Future<InstalledApp> installed();

  /// The private folder downloads go to — the only one the installer may
  /// read from.
  Future<Directory> updatesDir();

  Future<void> install(String apkPath);
}

class AndroidUpdatePlatform implements UpdatePlatform {
  static const _channel = MethodChannel('voxel_lingo/updates');

  @override
  Future<InstalledApp> installed() async {
    final info = await _channel.invokeMapMethod<String, Object?>(
      'installedVersion',
    );
    return InstalledApp(
      version: info?['version'] as String? ?? '0.0.0',
      build: InstalledApp.buildFromVersionCode(
        (info?['build'] as num?)?.toInt() ?? 0,
      ),
    );
  }

  @override
  Future<Directory> updatesDir() async =>
      Directory((await _channel.invokeMethod<String>('updatesDir'))!);

  @override
  Future<void> install(String apkPath) =>
      _channel.invokeMethod<void>('installApk', {'path': apkPath});
}

/// Checks the feed, downloads a small update, verifies it and hands it to
/// Android's installer. Android itself then asks the person to confirm, and
/// refuses anything not signed with the same key as the app on the phone.
class AppUpdater {
  AppUpdater({required this.feed, required this.platform});

  final UpdateFeed feed;
  final UpdatePlatform platform;

  /// The last answer, so reopening Settings doesn't ask GitHub again.
  UpdateCheck? lastCheck;

  Future<UpdateCheck> check() async {
    try {
      final installed = await platform.installed();
      final latest = await feed.latest().timeout(const Duration(seconds: 25));
      final result = latest != null && latest.build > installed.build
          ? UpdateFound(installed, latest)
          : UpToDate(installed);
      return lastCheck = result;
    } catch (_) {
      return lastCheck = const CheckFailed(
        "Couldn't reach the update server. Check your connection.",
      );
    }
  }

  /// Downloads [update], reporting progress from 0 to 1, then checks its size
  /// and digest. Returns the path of the verified APK.
  Future<String> download(
    AvailableUpdate update, {
    void Function(double progress)? onProgress,
  }) async {
    if (!update.fitsInApp) {
      throw StateError('This update is too big to fetch inside the app.');
    }
    final dir = await platform.updatesDir();
    await dir.create(recursive: true);
    // Only one APK is kept around at a time.
    for (final old in dir.listSync().whereType<File>()) {
      old.deleteSync();
    }
    final file = File('${dir.path}/voxel_lingo-${update.build}.apk');

    final client = HttpClient()
      ..connectionTimeout = const Duration(seconds: 15);
    try {
      final request = await client.getUrl(update.apkUrl);
      request.headers.set(HttpHeaders.userAgentHeader, 'voxel-lingo-app');
      final response = await request.close();
      if (response.statusCode != 200) {
        throw HttpException('HTTP ${response.statusCode}', uri: update.apkUrl);
      }

      final digestSink = _DigestSink();
      final hasher = sha256.startChunkedConversion(digestSink);
      final out = file.openWrite();
      var received = 0;
      try {
        await for (final chunk in response) {
          received += chunk.length;
          if (received > update.sizeBytes) {
            throw const FormatException(
              'The download is bigger than announced.',
            );
          }
          hasher.add(chunk);
          out.add(chunk);
          onProgress?.call(received / update.sizeBytes);
        }
      } finally {
        await out.close();
        hasher.close();
      }

      if (received != update.sizeBytes ||
          digestSink.value.toString() != update.sha256) {
        throw const FormatException(
          "The download didn't match what was published.",
        );
      }
      return file.path;
    } catch (_) {
      if (file.existsSync()) file.deleteSync();
      rethrow;
    } finally {
      client.close();
    }
  }

  Future<void> install(String apkPath) => platform.install(apkPath);
}

class _DigestSink implements Sink<Digest> {
  late Digest value;

  @override
  void add(Digest data) => value = data;

  @override
  void close() {}
}
