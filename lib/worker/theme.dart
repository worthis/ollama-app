import 'package:flutter/material.dart';

import '../main.dart';

ColorScheme? colorSchemeLight;
ColorScheme? colorSchemeDark;

ThemeData themeModifier(ThemeData theme) {
  return theme.copyWith(
    // https://docs.flutter.dev/platform-integration/android/predictive-back#set-up-your-app
    pageTransitionsTheme: const PageTransitionsTheme(
      builders: <TargetPlatform, PageTransitionsBuilder>{
        TargetPlatform.android: PredictiveBackPageTransitionsBuilder(),
      },
    ),
    sliderTheme: theme.sliderTheme.copyWith(year2023: false),
  );
}

ThemeData themeCurrent(BuildContext context) {
  if (themeMode() == ThemeMode.system) {
    if (MediaQuery.of(context).platformBrightness == Brightness.light) {
      return themeLight();
    } else {
      return themeDark();
    }
  } else {
    if (themeMode() == ThemeMode.light) {
      return themeLight();
    } else {
      return themeDark();
    }
  }
}

const ColorScheme _defaultLight = ColorScheme(
  brightness: Brightness.light,
  primary: Colors.black,
  onPrimary: Colors.white,
  secondary: Colors.white,
  onSecondary: Colors.black,
  error: Colors.red,
  onError: Colors.white,
  surface: Colors.white,
  onSurface: Colors.black,
);

const ColorScheme _defaultDark = ColorScheme(
  brightness: Brightness.dark,
  primary: Colors.white,
  onPrimary: Colors.black,
  secondary: Colors.black,
  onSecondary: Colors.white,
  error: Colors.red,
  onError: Colors.black,
  surface: Colors.black,
  onSurface: Colors.white,
);

ThemeData? _lightTheme;
ColorScheme? _lightScheme;
ThemeData? _darkTheme;
ColorScheme? _darkScheme;

ThemeData themeLight() {
  final scheme =
      ((prefs?.getBool("useDeviceTheme") ?? false) && colorSchemeLight != null)
          ? colorSchemeLight!
          : _defaultLight;
  if (_lightTheme == null || _lightScheme != scheme) {
    _lightTheme = themeModifier(ThemeData.from(colorScheme: scheme));
    _lightScheme = scheme;
  }
  return _lightTheme!;
}

ThemeData themeDark() {
  final scheme =
      ((prefs?.getBool("useDeviceTheme") ?? false) && colorSchemeDark != null)
          ? colorSchemeDark!
          : _defaultDark;
  if (_darkTheme == null || _darkScheme != scheme) {
    _darkTheme = themeModifier(ThemeData.from(colorScheme: scheme));
    _darkScheme = scheme;
  }
  return _darkTheme!;
}

ThemeMode themeMode() {
  return ((prefs?.getString("brightness") ?? "system") == "system")
      ? ThemeMode.system
      : ((prefs!.getString("brightness") == "dark")
          ? ThemeMode.dark
          : ThemeMode.light);
}
