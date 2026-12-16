import '/core/theme/theme_controller.dart';
import '/flutter_flow/flutter_flow_theme.dart';
import 'package:flutter/material.dart';

/// Botão que troca entre o modo claro e o escuro.
class ThemeToggleButton extends StatelessWidget {
  const ThemeToggleButton({super.key});

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    return IconButton(
      tooltip: isDark ? 'Usar modo claro' : 'Usar modo escuro',
      icon: Icon(
        isDark ? Icons.light_mode_rounded : Icons.dark_mode_rounded,
        color: FlutterFlowTheme.of(context).secondaryText,
        size: 22.0,
      ),
      onPressed: ThemeController.instance.toggle,
    );
  }
}
