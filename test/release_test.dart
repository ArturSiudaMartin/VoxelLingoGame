import 'package:flutter_test/flutter_test.dart';

import '../tool/release.dart';

void main() {
  const pubspec = 'name: x\nversion: 1.1.9+12\n\nenvironment:\n';

  test('the next version bumps the patch and the build', () {
    expect(nextVersion(pubspec), '1.1.10+13');
  });

  test('a chosen version still bumps the build', () {
    expect(nextVersion(pubspec, '2.0.0'), '2.0.0+13');
    expect(() => nextVersion(pubspec, '2.0'), throwsFormatException);
  });

  test('only the version line changes', () {
    expect(
      withVersion(pubspec, '2.0.0+13'),
      'name: x\nversion: 2.0.0+13\n\nenvironment:\n',
    );
  });
}
