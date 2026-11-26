import 'package:flutter/material.dart';
import 'package:mobi_design_system/theme/mobi_theme_extension.dart';

enum MobiVisualFamily { neutral, payments }

/// sRGB screenshot observations from DESK-001/003–007, 5 September 2026.
/// Sample positions are interpolated adapters, not exported native stops.
class MobiFamilyPalette {
  const MobiFamilyPalette(this.colors);
  final List<Color> colors;
  static const stops = [0.0, .14, .216, .373, .449, .718, .852, 1.0];

  static MobiFamilyPalette resolve(MobiVisualFamily family, Brightness mode) {
    final values = switch (family) {
      MobiVisualFamily.payments => [
        0xFF673CDC,
        0xFF221546,
        0xFF1B123A,
        0xFF17133A,
        0xFF17133A,
        0xFF17123A,
        0xFF16133A,
        0xFF16133A,
      ],
      MobiVisualFamily.neutral => List.filled(8, 0xFF000000),
    };
    final dark = values.map(Color.new).toList(growable: false);
    // Paired light washes are target adaptations; native light is unverified.
    return MobiFamilyPalette(
      mode == Brightness.dark
          ? dark
          : [
              for (var i = 0; i < dark.length; i++)
                Color.lerp(
                  dark[i],
                  Colors.white,
                  .84 + .12 * i / (dark.length - 1),
                )!,
            ],
    );
  }

  ThemeData apply(ThemeData base) {
    final dark = base.brightness == Brightness.dark;
    final canvas = colors.last;
    Color tint(double opacity) => dark
        ? Color.alphaBlend(Colors.white.withValues(alpha: opacity), canvas)
        : Color.lerp(canvas, Colors.white, .86)!;
    final low = tint(.10), high = tint(.17), highest = tint(.24);
    final ext = base.extension<MobiThemeExtension>()!;
    return base.copyWith(
      scaffoldBackgroundColor: canvas,
      colorScheme: base.colorScheme.copyWith(
        surface: canvas,
        onSurfaceVariant: dark
            ? Color.alphaBlend(Colors.white.withValues(alpha: .70), canvas)
            : base.colorScheme.onSurfaceVariant,
        surfaceContainerLowest: canvas,
        surfaceContainerLow: low,
        surfaceContainer: low,
        surfaceContainerHigh: high,
        surfaceContainerHighest: highest,
      ),
      extensions: [
        for (final extension in base.extensions.values)
          if (extension is! MobiThemeExtension) extension,
        ext.copyWith(
          surfaceContainerLowest: canvas,
          surfaceContainerLow: low,
          surfaceContainer: low,
          surfaceContainerHigh: high,
          surfaceContainerHighest: highest,
          backgroundGradientTop: colors.first,
          backgroundGradientMid: colors[3],
          backgroundGradientBottom: canvas,
        ),
      ],
    );
  }
}
