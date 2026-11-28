import 'package:flutter/services.dart';

/// Load the bundled Phosphor icon fonts so widget captures exercise real glyphs.
Future<void> loadIconFont() async {
  const fonts = [
    (family: 'PhosphorRegular', asset: 'assets/fonts/phosphor/Phosphor.ttf'),
    (family: 'PhosphorBold', asset: 'assets/fonts/phosphor/Phosphor-Bold.ttf'),
    (family: 'PhosphorFill', asset: 'assets/fonts/phosphor/Phosphor-Fill.ttf'),
  ];
  for (final font in fonts) {
    final loader = FontLoader(font.family)
      ..addFont(rootBundle.load(font.asset));
    await loader.load();
  }
}
