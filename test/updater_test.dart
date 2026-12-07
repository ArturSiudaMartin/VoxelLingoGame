import 'dart:convert';
import 'dart:io';

import 'package:crypto/crypto.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:voxel_lingo/features/settings/update_panel.dart';
import 'package:voxel_lingo/services/update/app_updater.dart';

/// A GitHub "latest release" reply, trimmed to the fields the app reads.
Map<String, dynamic> release({
  String tag = 'v1.1.0+2',
  int size = 19 * 1024 * 1024,
  String? digest = 'sha256:ABC123',
  bool prerelease = false,
  List<String> names = const [
    'app-armeabi-v7a-release.apk',
    'app-arm64-v8a-release.apk',
  ],
}) => {
  'tag_name': tag,
  'html_url': 'https://github.com/example/releases/releases/tag/$tag',
  'body': 'Swedish is here.\nStockholm, Göteborg and Malmö.',
  'draft': false,
  'prerelease': prerelease,
  'assets': [
    for (final name in names)
      {
        'name': name,
        'size': size,
        'browser_download_url':
            'https://github.com/example/releases/releases/download/$tag/$name',
        'digest': name.contains('arm64') ? digest : 'sha256:other',
      },
  ],
};

class FakePlatform implements UpdatePlatform {
  FakePlatform(this.build, this.dir);
  final int build;
  final Directory dir;
  String? installedPath;

  @override
  Future<InstalledApp> installed() async =>
      InstalledApp(version: '1.0.0', build: build);

  @override
  Future<Directory> updatesDir() async => dir;

  @override
  Future<void> install(String apkPath) async => installedPath = apkPath;
}

/// Widget tests replace HttpClient with one that always answers 400; the
/// download tests talk to a real server on this machine instead.
class _RealHttp extends HttpOverrides {}

Future<T> realHttp<T>(Future<T> Function() body) =>
    HttpOverrides.runWithHttpOverrides(body, _RealHttp());

class FixedFeed implements UpdateFeed {
  FixedFeed(this.update);
  final AvailableUpdate? update;
  @override
  Future<AvailableUpdate?> latest() async => update;
}

class FailingFeed implements UpdateFeed {
  @override
  Future<AvailableUpdate?> latest() async =>
      throw const SocketException('offline');
}

void main() {
  group('reading a release', () {
    test('takes the version, build, arm64 APK, size and digest', () {
      final u = GithubReleaseFeed.parse(release())!;
      expect(u.version, '1.1.0');
      expect(u.build, 2);
      expect(u.apkUrl.path, endsWith('app-arm64-v8a-release.apk'));
      expect(u.sha256, 'abc123');
      expect(u.sizeLabel, '19 MB');
      expect(u.fitsInApp, isTrue);
      expect(u.notes, contains('Swedish'));
    });

    test('ignores tags, prereleases and releases it cannot use', () {
      expect(GithubReleaseFeed.parse(release(tag: 'latest')), isNull);
      expect(GithubReleaseFeed.parse(release(prerelease: true)), isNull);
      expect(GithubReleaseFeed.parse(release(names: ['notes.txt'])), isNull);
    });

    test('a huge or unverifiable update is not fetched in the app', () {
      expect(
        GithubReleaseFeed.parse(release(size: 200 * 1024 * 1024))!.fitsInApp,
        isFalse,
      );
      expect(
        GithubReleaseFeed.parse(release(digest: null))!.fitsInApp,
        isFalse,
      );
    });

    test(
      'reads the GitHub API, and treats no release as nothing new',
      () async {
        final asked = <Uri>[];
        final feed = GithubReleaseFeed(
          'example/releases',
          fetch: (url) async {
            asked.add(url);
            return jsonEncode(release());
          },
        );
        expect((await feed.latest())!.build, 2);
        expect(
          asked.single.toString(),
          'https://api.github.com/repos/example/releases/releases/latest',
        );

        final empty = GithubReleaseFeed(
          'example/releases',
          fetch: (url) async => throw HttpException('HTTP 404', uri: url),
        );
        expect(await empty.latest(), isNull);
      },
    );

    test('a per-ABI version code compares as its plain build number', () {
      // arm64 build 3 installs as 2003, armeabi-v7a as 1003, x86_64 as 4003.
      expect(InstalledApp.buildFromVersionCode(2003), 3);
      expect(InstalledApp.buildFromVersionCode(1003), 3);
      expect(InstalledApp.buildFromVersionCode(4003), 3);
      expect(InstalledApp.buildFromVersionCode(3), 3);
      expect(InstalledApp.buildFromVersionCode(2003) < 4, isTrue);
    });
  });

  group('checking', () {
    late Directory dir;
    setUp(() => dir = Directory.systemTemp.createTempSync('updates'));
    tearDown(() => dir.deleteSync(recursive: true));

    test('a newer build is offered, the same build is not', () async {
      final update = GithubReleaseFeed.parse(release())!;
      final newer = await AppUpdater(
        feed: FixedFeed(update),
        platform: FakePlatform(1, dir),
      ).check();
      expect(newer, isA<UpdateFound>());
      final same = await AppUpdater(
        feed: FixedFeed(update),
        platform: FakePlatform(2, dir),
      ).check();
      expect(same, isA<UpToDate>());
      final none = await AppUpdater(
        feed: FixedFeed(null),
        platform: FakePlatform(2, dir),
      ).check();
      expect(none, isA<UpToDate>());
    });

    test('being offline is reported, not thrown', () async {
      final updater = AppUpdater(
        feed: FailingFeed(),
        platform: FakePlatform(1, dir),
      );
      expect(await updater.check(), isA<CheckFailed>());
      expect(updater.lastCheck, isA<CheckFailed>());
    });
  });

  group('downloading', () {
    late Directory dir;
    late HttpServer server;
    final apk = List<int>.generate(300000, (i) => i * 7 % 256);
    setUp(() async {
      dir = Directory.systemTemp.createTempSync('updates');
      server = await HttpServer.bind(InternetAddress.loopbackIPv4, 0);
      server.listen((request) async {
        request.response.add(apk);
        await request.response.close();
      });
    });
    tearDown(() async {
      await server.close(force: true);
      dir.deleteSync(recursive: true);
    });

    AvailableUpdate served({String? sha, int? size}) => AvailableUpdate(
      version: '1.1.0',
      build: 2,
      apkUrl: Uri.parse('http://127.0.0.1:${server.port}/app.apk'),
      sizeBytes: size ?? apk.length,
      pageUrl: Uri.parse('https://example.com'),
      sha256: sha ?? sha256.convert(apk).toString(),
    );

    test('a matching download is saved and handed to the installer', () async {
      final platform = FakePlatform(1, dir);
      final updater = AppUpdater(feed: FixedFeed(null), platform: platform);
      final seen = <double>[];
      final path = await realHttp(
        () => updater.download(served(), onProgress: seen.add),
      );
      expect(File(path).readAsBytesSync(), apk);
      expect(seen.last, 1.0);
      await updater.install(path);
      expect(platform.installedPath, path);
    });

    test('a download that does not match is thrown away', () async {
      final updater = AppUpdater(
        feed: FixedFeed(null),
        platform: FakePlatform(1, dir),
      );
      await expectLater(
        realHttp(() => updater.download(served(sha: 'f' * 64))),
        throwsFormatException,
      );
      await expectLater(
        realHttp(() => updater.download(served(size: apk.length - 1))),
        throwsFormatException,
      );
      expect(dir.listSync().whereType<File>(), isEmpty);
    });
  });

  group('the Settings card', () {
    Future<void> show(WidgetTester tester, AppUpdater updater) async {
      await tester.pumpWidget(
        MaterialApp(
          home: Scaffold(body: UpdatePanel(updater: updater)),
        ),
      );
      await tester.runAsync(
        () => Future<void>.delayed(const Duration(milliseconds: 50)),
      );
      await tester.pump();
    }

    testWidgets('offers a small update', (tester) async {
      final dir = Directory.systemTemp.createTempSync('updates');
      addTearDown(() => dir.deleteSync(recursive: true));
      final update = GithubReleaseFeed.parse(release())!;
      await show(
        tester,
        AppUpdater(feed: FixedFeed(update), platform: FakePlatform(1, dir)),
      );
      expect(find.text('Version 1.1.0 is ready'), findsOneWidget);
      expect(find.text('Update now'), findsOneWidget);
    });

    testWidgets('sends a huge update to the release page', (tester) async {
      final dir = Directory.systemTemp.createTempSync('updates');
      addTearDown(() => dir.deleteSync(recursive: true));
      final update = GithubReleaseFeed.parse(release(size: 200 * 1024 * 1024))!;
      await show(
        tester,
        AppUpdater(feed: FixedFeed(update), platform: FakePlatform(1, dir)),
      );
      expect(find.text('Update now'), findsNothing);
      expect(find.text('Copy the download link'), findsOneWidget);
    });

    testWidgets('fits a 320 px phone', (tester) async {
      tester.view.physicalSize = const Size(320, 568);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.reset);
      final dir = Directory.systemTemp.createTempSync('updates');
      addTearDown(() => dir.deleteSync(recursive: true));
      for (final size in [19, 200]) {
        final update = GithubReleaseFeed.parse(
          release(size: size * 1024 * 1024),
        )!;
        await show(
          tester,
          AppUpdater(feed: FixedFeed(update), platform: FakePlatform(1, dir)),
        );
        expect(tester.takeException(), isNull);
      }
    });

    testWidgets('says when it is up to date', (tester) async {
      final dir = Directory.systemTemp.createTempSync('updates');
      addTearDown(() => dir.deleteSync(recursive: true));
      await show(
        tester,
        AppUpdater(feed: FixedFeed(null), platform: FakePlatform(2, dir)),
      );
      expect(find.text("You're up to date"), findsOneWidget);
    });
  });
}
