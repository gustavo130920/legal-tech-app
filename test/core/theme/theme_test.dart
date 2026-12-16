import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:legal_flow/components/theme_toggle_button.dart';
import 'package:legal_flow/core/theme/app_theme.dart';
import 'package:legal_flow/core/theme/status_colors.dart';
import 'package:legal_flow/core/theme/theme_controller.dart';
import 'package:legal_flow/flutter_flow/flutter_flow_theme.dart';
import 'package:shared_preferences/shared_preferences.dart';

double contrast(Color a, Color b) {
  final la = a.computeLuminance();
  final lb = b.computeLuminance();
  return ((la > lb ? la : lb) + 0.05) / ((la > lb ? lb : la) + 0.05);
}

void main() {
  final controller = ThemeController.instance;

  Future<void> startWith(Map<String, Object> saved) async {
    SharedPreferences.setMockInitialValues(saved);
    await FlutterFlowTheme.initialize();
    controller.restore();
  }

  test('quem nunca escolheu continua no modo escuro', () async {
    await startWith({});
    expect(controller.value, ThemeMode.dark);
  });

  test('a escolha fica guardada', () async {
    await startWith({});
    controller.toggle();
    expect(controller.value, ThemeMode.light);

    controller.restore();
    expect(controller.value, ThemeMode.light);

    controller.toggle();
    controller.restore();
    expect(controller.value, ThemeMode.dark);
  });

  testWidgets('o botão troca o modo da tela', (tester) async {
    await startWith({});
    await tester.pumpWidget(ValueListenableBuilder<ThemeMode>(
      valueListenable: controller,
      builder: (_, mode, __) => MaterialApp(
        theme: buildAppTheme(Brightness.light),
        darkTheme: buildAppTheme(Brightness.dark),
        themeMode: mode,
        home: const Scaffold(body: ThemeToggleButton()),
      ),
    ));

    await tester.tap(find.byTooltip('Usar modo claro'));
    await tester.pumpAndSettle();

    expect(find.byTooltip('Usar modo escuro'), findsOneWidget);
    expect(Theme.of(tester.element(find.byType(ThemeToggleButton))).brightness, Brightness.light);
  });

  test('as cores de situação são legíveis no fundo de cada modo', () {
    for (final (name, colors, background) in [
      ('claro', StatusColors.light, LightModeTheme().secondaryBackground),
      ('escuro', StatusColors.dark, DarkModeTheme().secondaryBackground),
    ]) {
      for (final color in [
        colors.overdue,
        colors.today,
        colors.soon,
        colors.done,
        colors.warning,
        colors.income,
        colors.expense,
      ]) {
        expect(contrast(color, background), greaterThanOrEqualTo(4.5), reason: '$name: $color');
      }
    }
  });
}
