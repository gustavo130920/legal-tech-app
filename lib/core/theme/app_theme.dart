import '/flutter_flow/flutter_flow_theme.dart';
import 'package:flutter/material.dart';

/// Tema do Material em cada modo, com as mesmas cores do [FlutterFlowTheme].
/// Vale para o que não tem cor definida na tela: calendário, botões de texto,
/// chaves de liga e desliga.
ThemeData buildAppTheme(Brightness brightness) {
  final isDark = brightness == Brightness.dark;
  final colors = isDark ? DarkModeTheme() : LightModeTheme();
  final base = isDark ? const ColorScheme.dark() : const ColorScheme.light();
  return ThemeData(
    brightness: brightness,
    useMaterial3: false,
    scaffoldBackgroundColor: colors.primaryBackground,
    canvasColor: colors.secondaryBackground,
    colorScheme: base.copyWith(
      primary: colors.primary,
      onPrimary: colors.onPrimary,
      secondary: colors.primary,
      onSecondary: colors.onPrimary,
      secondaryContainer: colors.primary,
      onSecondaryContainer: colors.onPrimary,
      outline: colors.alternate,
      surface: colors.secondaryBackground,
      onSurface: colors.primaryText,
      error: colors.error,
      onError: colors.onError,
    ),
  );
}
