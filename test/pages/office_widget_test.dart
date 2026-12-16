import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:legal_flow/features/office/domain/office_models.dart';
import 'package:legal_flow/features/office/ui/agenda_view_model.dart';
import 'package:legal_flow/features/office/ui/finance_view_model.dart';
import 'package:legal_flow/features/office/ui/office_view_model.dart';
import 'package:legal_flow/pages/office/office_sections.dart';
import 'package:legal_flow/pages/office/office_widget.dart';

import '../features/office/agenda_view_model_test.dart' show FakeAgendaRepository;
import '../features/office/finance_view_model_test.dart' show FakeFinanceRepository;
import '../features/office/office_view_model_test.dart' show FakeOfficeRepository, maria, joao;
import 'office_test_helpers.dart';

void main() {
  setUpAll(() => GoogleFonts.config.allowRuntimeFetching = false);

  Future<OfficeViewModel> pumpOffice(WidgetTester tester, OfficeData data) async {
    tester.view.physicalSize = const Size(1200, 1600);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.reset);

    final repository = FakeOfficeRepository()..data = data;
    final vm = OfficeViewModel(
      repository: repository,
      currentUserId: () => 'user-1',
      savedAreas: {'Trabalhista'},
      today: () => DateTime(2026, 12, 9),
    );
    addTearDown(vm.dispose);

    final agenda = AgendaViewModel(repository: FakeAgendaRepository(), currentUserId: () => 'user-1');
    addTearDown(agenda.dispose);

    final finance = FinanceViewModel(repository: FakeFinanceRepository(), currentUserId: () => 'user-1');
    addTearDown(finance.dispose);

    await tester.pumpWidget(MaterialApp(home: OfficeWidget(viewModel: vm, agendaViewModel: agenda, financeViewModel: finance, crmViewModel: emptyCrm(), publicationsViewModel: emptyPublications())));
    await tester.pump();
    // O Painel abre primeiro; estes testes são da aba Processos.
    await openOfficeTab(tester, 'Processos');
    return vm;
  }

  testWidgets('mostra os processos com o tempo em andamento e o honorário esperado', (tester) async {
    await pumpOffice(
      tester,
      OfficeData(clients: const [maria], cases: [
        LegalCase(
          id: 1,
          clientId: 1,
          area: 'Trabalhista',
          title: 'Maria x Empresa Alfa',
          startedOn: DateTime(2025, 10, 9),
          caseValueCents: 5000000,
          successFeePercent: 30,
        ),
      ]),
    );

    expect(find.text('Maria x Empresa Alfa'), findsOneWidget);
    expect(find.text('Em andamento há 1 ano e 2 meses'), findsOneWidget);
    expect(find.textContaining('Cliente: Maria Souza'), findsOneWidget);
    expect(find.textContaining('Êxito (30%): R\$ 15.000,00'), findsOneWidget);
    expect(menuCount('Processos', 1), findsOneWidget);
  });

  testWidgets('orienta quando ainda não há processos', (tester) async {
    await pumpOffice(tester, const OfficeData(clients: [], cases: []));
    expect(find.text('Nenhum processo cadastrado'), findsOneWidget);
    expect(find.text('Novo processo'), findsOneWidget);
  });

  testWidgets('a aba de clientes mostra quantos processos cada um tem', (tester) async {
    await pumpOffice(
      tester,
      OfficeData(clients: const [maria, joao], cases: [
        LegalCase(id: 1, clientId: 1, area: 'Trabalhista', title: 'Caso', startedOn: DateTime(2026, 1, 1)),
      ]),
    );

    await openOfficeTab(tester, 'Clientes');
    expect(menuCount('Clientes', 2), findsOneWidget);

    expect(find.text('João Lima'), findsOneWidget);
    expect(find.textContaining('1 processo'), findsOneWidget);
    expect(find.textContaining('Nenhum processo'), findsOneWidget);
    expect(find.text('Novo cliente'), findsOneWidget);
  });

  testWidgets('o formulário de processo aponta os campos obrigatórios', (tester) async {
    await pumpOffice(tester, const OfficeData(clients: [], cases: []));

    await tester.tap(find.text('Novo processo'));
    await tester.pumpAndSettle();
    await tester.enterText(find.widgetWithText(TextField, 'Início *'), '');
    await tester.tap(find.text('Salvar'));
    await tester.pumpAndSettle();

    expect(find.text('Dê um nome para reconhecer o processo.'), findsOneWidget);
    expect(find.text('Use o formato dd/mm/aaaa.'), findsOneWidget);
  });

  testWidgets('no computador o menu lateral fica sempre à vista', (tester) async {
    await pumpOffice(tester, const OfficeData(clients: [], cases: []));
    expect(find.byType(OfficeSideMenu), findsOneWidget);
    expect(find.byTooltip('Abrir menu'), findsNothing);
    for (final section in OfficeSection.values) {
      await openOfficeTab(tester, section.label);
      expect(tester.takeException(), isNull, reason: section.label);
    }
  });

  testWidgets('no celular o menu abre pelo botão, fecha ao escolher e o título muda', (tester) async {
    await pumpOffice(tester, const OfficeData(clients: [], cases: []));
    tester.view.physicalSize = const Size(375, 812);
    await tester.pumpAndSettle();
    expect(find.byType(OfficeSideMenu), findsNothing);

    await openOfficeTab(tester, 'Clientes');

    expect(find.byType(OfficeSideMenu), findsNothing);
    expect(find.descendant(of: find.byType(AppBar), matching: find.text('Clientes')), findsOneWidget);
    expect(find.text('Novo cliente'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });
}
