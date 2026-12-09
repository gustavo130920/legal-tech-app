import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

/// Abre uma aba da Gestão do escritório. Procura o nome só na barra de abas,
/// porque o Painel também tem títulos como "Agenda" e "Financeiro". No
/// celular as abas rolam, então rola até a aba antes de tocar.
Future<void> openOfficeTab(WidgetTester tester, String label) async {
  final tab = find.descendant(of: find.byType(TabBar), matching: find.textContaining(label)).first;
  await tester.ensureVisible(tab);
  await tester.pumpAndSettle();
  await tester.tap(tab);
  await tester.pumpAndSettle();
}
