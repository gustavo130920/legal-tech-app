import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:legal_flow/features/office/domain/finance.dart';
import 'package:legal_flow/features/office/domain/office_models.dart';
import 'package:legal_flow/features/office/ui/agenda_view_model.dart';
import 'package:legal_flow/features/office/ui/finance_view_model.dart';
import 'package:legal_flow/features/office/ui/office_view_model.dart';
import 'package:legal_flow/pages/office/office_widget.dart';

import '../features/office/agenda_test.dart' show agendaItem;
import '../features/office/agenda_view_model_test.dart' show FakeAgendaRepository;
import '../features/office/finance_test.dart' show financeEntry;
import '../features/office/finance_view_model_test.dart' show FakeFinanceRepository;
import '../features/office/office_view_model_test.dart' show FakeOfficeRepository;
import 'office_test_helpers.dart';

void main() {
  setUpAll(() => GoogleFonts.config.allowRuntimeFetching = false);

  final today = DateTime(2026, 12, 9);

  final cases = [
    // Trabalhista finalizado em 60 dias: é a base da média da área.
    LegalCase(
        id: 1,
        area: 'Trabalhista',
        title: 'Ana x Loja',
        startedOn: DateTime(2025, 1, 1),
        finishedOn: DateTime(2025, 3, 2)),
    LegalCase(
      id: 2,
      area: 'Trabalhista',
      title: 'Maria x Empresa Alfa',
      startedOn: DateTime(2026, 9, 1),
      caseValueCents: 5000000,
      successFeePercent: 30,
    ),
    LegalCase(id: 3, area: 'Família', title: 'Divórcio Souza', startedOn: DateTime(2026, 2, 1)),
    LegalCase(
      id: 4,
      area: 'Cível',
      title: 'João x Banco',
      startedOn: DateTime(2026, 3, 1),
      caseValueCents: 2000000,
      successFeePercent: 10,
    ),
  ];

  final entries = [
    financeEntry(1, cents: 300000, date: DateTime(2026, 12, 2), processId: 2),
    financeEntry(2, category: FinanceCategory.courtCosts, cents: 50000, date: DateTime(2026, 12, 8), processId: 2),
  ];

  final agendaItems = [
    agendaItem(1, due: DateTime(2026, 12, 7)),
    agendaItem(2, due: DateTime(2026, 12, 9)),
    agendaItem(3, due: DateTime(2026, 12, 11)),
    agendaItem(4, due: DateTime(2026, 12, 14)),
  ];

  Future<void> openDashboard(WidgetTester tester, {Size size = const Size(1200, 2400)}) async {
    tester.view.physicalSize = size;
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.reset);

    final office = OfficeViewModel(
      repository: FakeOfficeRepository()..data = OfficeData(clients: const [], cases: cases),
      currentUserId: () => 'user-1',
      savedAreas: {'Trabalhista', 'Cível', 'Família'},
      today: () => today,
    );
    addTearDown(office.dispose);
    final agenda = AgendaViewModel(
      repository: FakeAgendaRepository()..items = agendaItems,
      currentUserId: () => 'user-1',
      today: () => today,
    );
    addTearDown(agenda.dispose);
    final finance = FinanceViewModel(
      repository: FakeFinanceRepository()..entries = entries,
      currentUserId: () => 'user-1',
      today: () => today,
    );
    addTearDown(finance.dispose);

    await tester.pumpWidget(MaterialApp(
      home: OfficeWidget(viewModel: office, agendaViewModel: agenda, financeViewModel: finance, crmViewModel: emptyCrm(), publicationsViewModel: emptyPublications()),
    ));
    await tester.pumpAndSettle();
  }

  String statValue(WidgetTester tester, String label) {
    final text = find.descendant(of: find.byKey(ValueKey('stat-$label')), matching: find.byType(Text)).last;
    return tester.widget<Text>(text).data!;
  }

  testWidgets('abre no Painel com agenda, previsões, ganho esperado e financeiro', (tester) async {
    await openDashboard(tester);

    // Painel é a primeira aba e não tem botão de cadastro.
    expect(find.byType(FloatingActionButton), findsNothing);

    expect(statValue(tester, 'Atrasados'), '1');
    expect(statValue(tester, 'Hoje'), '1');
    expect(statValue(tester, 'Próximos 7 dias'), '2');

    expect(find.text('Em andamento (3)'), findsOneWidget);
    expect(find.text('Já passou da média há 1 mês e 9 dias (previsão era 31/10/2026)'), findsOneWidget);
    expect(
        find.text(
            'Média da área: 2 meses e 1 dia, com base em 1 processo finalizado. Poucos processos: use só como referência.'),
        findsOneWidget);
    expect(find.text('Sem previsão: ainda não há processo finalizado de Família para comparar.'), findsOneWidget);
    expect(find.text('Sem previsão: ainda não há processo finalizado de Cível para comparar.'), findsOneWidget);
    expect(find.text('Em andamento há 3 meses e 8 dias · início 01/09/2026'), findsOneWidget);
    expect(find.text('Finalizados (1)'), findsOneWidget);
    expect(find.text('Durou 2 meses e 1 dia · 01/01/2025 a 02/03/2025'), findsOneWidget);

    expect(find.text('Trabalhista · 1 processo'), findsOneWidget);
    expect(find.text('Total · 2 processos'), findsOneWidget);
    expect(find.text('R\$ 17.000,00'), findsOneWidget);
    expect(find.text('R\$ 12.000,00'), findsOneWidget); // falta receber do Trabalhista
    expect(find.textContaining('1 processo em andamento ficou de fora'), findsOneWidget);

    expect(statValue(tester, 'Recebido'), 'R\$ 3.000,00');
    expect(statValue(tester, 'Despesas'), 'R\$ 500,00');
    expect(statValue(tester, 'Saldo'), 'R\$ 2.500,00');
    expect(find.text('Últimos 6 meses (jul a dez de 2026).'), findsOneWidget);
    expect(find.text('Custas'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });

  testWidgets('o filtro de área vale para os processos e o ganho esperado', (tester) async {
    await openDashboard(tester);

    await tester.tap(find.widgetWithText(ChoiceChip, 'Cível'));
    await tester.pumpAndSettle();

    expect(find.text('Em andamento (1)'), findsOneWidget);
    expect(find.text('João x Banco'), findsOneWidget);
    expect(find.text('Maria x Empresa Alfa'), findsNothing);
    expect(find.text('Finalizados (0)'), findsOneWidget);
    expect(find.text('Cível · 1 processo'), findsOneWidget);
    expect(find.textContaining('Total ·'), findsNothing);
    // O financeiro e a agenda não mudam com a área.
    expect(statValue(tester, 'Recebido'), 'R\$ 3.000,00');
    expect(statValue(tester, 'Atrasados'), '1');
  });

  testWidgets('tocar na agenda do Painel abre a aba Agenda', (tester) async {
    await openDashboard(tester);
    await tester.tap(find.byKey(const ValueKey('stat-Atrasados')));
    await tester.pumpAndSettle();
    expect(find.text('Novo item'), findsOneWidget);
  });

  testWidgets('no celular (375x812) o Painel cabe e o menu abre', (tester) async {
    await openDashboard(tester, size: const Size(375, 812));
    expect(tester.takeException(), isNull);

    final list = find.descendant(of: find.byType(ListView), matching: find.byType(Scrollable)).first;
    await tester.scrollUntilVisible(find.text('Durou 2 meses e 1 dia · 01/01/2025 a 02/03/2025'), 300.0,
        scrollable: list);
    await tester.scrollUntilVisible(find.text('Total · 2 processos'), 300.0, scrollable: list);
    await tester.scrollUntilVisible(find.text('Mais gasto'), 300.0, scrollable: list);
    expect(tester.takeException(), isNull);

    await openOfficeTab(tester, 'Clientes');
    expect(find.text('Novo cliente'), findsOneWidget);
    await openOfficeTab(tester, 'Painel');
    expect(find.byType(FloatingActionButton), findsNothing);
    expect(tester.takeException(), isNull);
  });

  testWidgets('na largura de 600 px a troca de seção funciona sem erro', (tester) async {
    await openDashboard(tester, size: const Size(600, 900));
    expect(tester.takeException(), isNull);
    await openOfficeTab(tester, 'Financeiro');
    expect(find.text('Novo lançamento'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });

  testWidgets('sem nenhum dado, o Painel explica em vez de mostrar zeros soltos', (tester) async {
    tester.view.physicalSize = const Size(1200, 2000);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.reset);
    final office = OfficeViewModel(
      repository: FakeOfficeRepository()..data = const OfficeData(clients: [], cases: []),
      currentUserId: () => 'user-1',
      today: () => today,
    );
    addTearDown(office.dispose);
    final agenda = AgendaViewModel(repository: FakeAgendaRepository(), currentUserId: () => 'user-1');
    addTearDown(agenda.dispose);
    final finance = FinanceViewModel(repository: FakeFinanceRepository(), currentUserId: () => 'user-1');
    addTearDown(finance.dispose);
    await tester.pumpWidget(MaterialApp(
      home: OfficeWidget(viewModel: office, agendaViewModel: agenda, financeViewModel: finance, crmViewModel: emptyCrm(), publicationsViewModel: emptyPublications()),
    ));
    await tester.pumpAndSettle();

    expect(find.text('Nenhum processo cadastrado ainda. Cadastre na aba Processos.'), findsOneWidget);
    expect(find.text('Nenhum processo em andamento tem valor da causa e % de êxito preenchidos.'), findsOneWidget);
    expect(find.text('Nenhum lançamento nesses meses.'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });
}
