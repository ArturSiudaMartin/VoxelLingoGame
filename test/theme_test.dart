import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:voxel_lingo/theme/app_theme.dart';
import 'package:voxel_lingo/theme/palette.dart';

void main() {
  // A theme text style without a colour paints white, which vanished on the
  // white placement-exam panels. Every style must carry ink explicitly.
  test('every theme text style is ink', () {
    final t = AppTheme.build().textTheme;
    final styles = <String, TextStyle?>{
      'displayLarge': t.displayLarge,
      'displayMedium': t.displayMedium,
      'displaySmall': t.displaySmall,
      'headlineLarge': t.headlineLarge,
      'headlineMedium': t.headlineMedium,
      'headlineSmall': t.headlineSmall,
      'titleLarge': t.titleLarge,
      'titleMedium': t.titleMedium,
      'titleSmall': t.titleSmall,
      'bodyLarge': t.bodyLarge,
      'bodyMedium': t.bodyMedium,
      'bodySmall': t.bodySmall,
      'labelLarge': t.labelLarge,
      'labelMedium': t.labelMedium,
      'labelSmall': t.labelSmall,
    };
    for (final entry in styles.entries) {
      expect(entry.value?.color, Palette.ink, reason: entry.key);
    }
  });
}
