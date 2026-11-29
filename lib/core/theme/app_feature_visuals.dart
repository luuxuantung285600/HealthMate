import 'package:flutter/material.dart';

import 'app_icons.dart';

/// Distinct semantic feature icons and accessible colors shared across all app flows.
enum AppFeatureVisual {
  nutrition(AppIcons.nutrition, Color(0xFFC2410C), Color(0xFFFB923C)),
  water(AppIcons.water, Color(0xFF0369A1), Color(0xFF38BDF8)),
  workout(AppIcons.workout, Color(0xFFBE123C), Color(0xFFFB7185)),
  activity(AppIcons.activity, Color(0xFFB45309), Color(0xFFFBBF24)),
  chatbot(AppIcons.chatbot, Color(0xFF6D28D9), Color(0xFFA78BFA)),
  scanner(AppIcons.scanner, Color(0xFF0E7490), Color(0xFF22D3EE)),
  weight(AppIcons.weight, Color(0xFFBE185D), Color(0xFFF472B6)),
  goals(AppIcons.goals, Color(0xFF4338CA), Color(0xFF818CF8)),
  quest(AppIcons.quest, Color(0xFFA16207), Color(0xFFFACC15)),
  profile(AppIcons.profile, Color(0xFF1D4ED8), Color(0xFF60A5FA)),
  report(AppIcons.report, Color(0xFF0F766E), Color(0xFF2DD4BF)),
  premium(AppIcons.premium, Color(0xFF047857), Color(0xFF34D399)),
  support(AppIcons.support, Color(0xFF0369A1), Color(0xFF38BDF8)),
  wellness(AppIcons.wellness, Color(0xFFBE185D), Color(0xFFF472B6)),
  sleep(AppIcons.sleep, Color(0xFF6D28D9), Color(0xFFC4B5FD)),
  steps(AppIcons.steps, Color(0xFFB45309), Color(0xFFFBBF24)),
  reminder(AppIcons.sun, Color(0xFFC2410C), Color(0xFFFB923C));

  const AppFeatureVisual(this.icon, this._lightColor, this._darkColor);

  final IconData icon;
  final Color _lightColor;
  final Color _darkColor;

  Color foreground(Brightness brightness) =>
      brightness == Brightness.dark ? _darkColor : _lightColor;

  Color background(Brightness brightness) =>
      foreground(brightness).withValues(alpha: brightness == Brightness.dark ? .14 : .10);

  static AppFeatureVisual fromArtwork(String name) => switch (name) {
    'steps' => steps,
    'moon' => sleep,
    'water' => water,
    'activity' => workout,
    'sun' => reminder,
    'food' => nutrition,
    'heart' => wellness,
    'weight' => weight,
    'flag' => goals,
    _ => wellness,
  };
}
