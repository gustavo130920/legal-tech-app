import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:legal_flow/features/office/ui/crm_view_model.dart';
import 'package:legal_flow/features/office/ui/publications_view_model.dart';
import 'package:legal_flow/pages/office/office_sections.dart';

import '../features/office/crm_test.dart' show FakeCrmRepository;
import '../features/office/publications_view_model_test.dart' show FakeOabStore, FakePublicationsRepository;

/// CRM sem dados, para as telas que não dependem dele.
CrmViewModel emptyCrm() {
  final vm = CrmViewModel(repository: FakeCrmRepository(), currentUserId: () => 'user-1');
  addTearDown(vm.dispose);
  return vm;
}

/// Publicações sem internet, para as telas que não dependem delas.
PublicationsViewModel emptyPublications() {
  final vm = PublicationsViewModel(
      repository: FakePublicationsRepository(), store: FakeOabStore(), currentUserId: () => 'user-1');
  addTearDown(vm.dispose);
  return vm;
}

/// Abre uma seção da Gestão do escritório pelo menu lateral. No celular o menu
/// fica escondido, então abre antes pelo botão.
Future<void> openOfficeTab(WidgetTester tester, String label) async {
  final menuButton = find.byTooltip('Abrir menu');
  if (menuButton.evaluate().isNotEmpty) {
    await tester.tap(menuButton);
    await tester.pumpAndSettle();
  }
  await tester.tap(find.descendant(of: find.byType(OfficeSideMenu), matching: find.text(label)));
  await tester.pumpAndSettle();
}

/// Número que aparece ao lado do nome da seção no menu.
Finder menuCount(String label, int count) => find.descendant(
      of: find.ancestor(
        of: find.descendant(of: find.byType(OfficeSideMenu), matching: find.text(label)),
        matching: find.byType(InkWell),
      ),
      matching: find.text('$count'),
    );
