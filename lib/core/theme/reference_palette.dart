import 'package:flutter/material.dart';

/// Shared brand and nutrition colors. Labels always accompany metric colors.
abstract final class ReferencePalette {
  static const brand = Color(0xFF262626);
  // Retained for existing feature widgets using the original token name.
  static const blue = brand;
  static const ink = Color(0xFF171717);
  static const muted = Color(0xFF606060);
  static const carb = Color(0xFF616161);
  static const protein = Color(0xFF262626);
  static const fat = Color(0xFF929292);
  static const lightMacros = MacroPalette(protein, carb, fat);
  static const darkMacros = MacroPalette(
    Color(0xFFF5F5F5),
    Color(0xFFBDBDBD),
    Color(0xFF858585),
  );

  static MacroPalette macros(BuildContext context) =>
      Theme.of(context).brightness == Brightness.dark
      ? darkMacros
      : lightMacros;
  static const lightGradient = LinearGradient(
    begin: Alignment.topCenter,
    end: Alignment.bottomCenter,
    stops: [0, .27, .58, 1],
    colors: [Colors.white, Colors.white, Colors.white, Colors.white],
  );
  static const darkGradient = LinearGradient(
    begin: Alignment.topCenter,
    end: Alignment.bottomCenter,
    stops: [0, .55, 1],
    colors: [Colors.black, Colors.black, Colors.black],
  );
}

/// Ordered gray tones shared by charts and their legends in each theme.
/// Names, values and icons accompany the tones; color alone conveys no data.
@immutable
class MacroPalette {
  const MacroPalette(this.protein, this.carb, this.fat);
  final Color protein, carb, fat;
  List<Color> get colors => [protein, carb, fat];
}

class AppCanvas extends StatelessWidget {
  const AppCanvas({required this.child, super.key});
  final Widget child;
  @override
  Widget build(BuildContext context) => DecoratedBox(
    decoration: BoxDecoration(
      gradient: Theme.of(context).brightness == Brightness.dark
          ? ReferencePalette.darkGradient
          : ReferencePalette.lightGradient,
    ),
    child: child,
  );
}
