import '/flutter_flow/flutter_flow_theme.dart';
import 'package:flutter/material.dart';

/// Guarda o modo claro ou escuro escolhido. A escolha fica no navegador e
/// vale para todas as contas usadas nele.
class ThemeController extends ValueNotifier<ThemeMode> {
  ThemeController._() : super(ThemeMode.dark);

  static final ThemeController instance = ThemeController._();

  /// Lê a escolha salva. Quem nunca escolheu continua no modo escuro.
  void restore() {
    value = FlutterFlowTheme.themeMode == ThemeMode.light ? ThemeMode.light : ThemeMode.dark;
  }

  void toggle() {
    value = value == ThemeMode.dark ? ThemeMode.light : ThemeMode.dark;
    FlutterFlowTheme.saveThemeMode(value);
  }
}
