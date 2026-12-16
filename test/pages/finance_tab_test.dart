import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:legal_flow/features/office/domain/finance.dart';
import 'package:legal_flow/features/office/domain/office_models.dart';
import 'package:legal_flow/features/office/ui/agenda_view_model.dart';
import 'package:legal_flow/features/office/ui/finance_view_model.dart';
import 'package:legal_flow/features/office/ui/office_view_model.dart';
import 'package:legal_flow/pages/office/office_widget.dart';

import '../features/office/agenda_view_model_test.dart' show FakeAgendaRepository;
import '../features/office/finance_test.dart' show financeEntry, casoMaria, casoJoao, maria, joao;
import '../features/office/finance_view_model_test.dart' show FakeFinanceRepository;
import '../features/office/office_view_model_test.dart' show FakeOfficeRepository;
import 'office_test_helpers.dart';

void main() {
  setUpAll(() => GoogleFonts.config.allowRuntimeFetching = false);

  late FakeFinanceRepository repository;

  Future<FinanceViewModel> openFinance(WidgetTester tester, List<FinanceEntry> entries,
      {Size size = const Size(1200, 1600)}) async {
    tester.view.physicalSize = size;
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.reset);

    final office = OfficeViewModel(
      repository: FakeOfficeRepository()..data = OfficeData(clients: const [maria, joao], cases: [casoMaria, casoJoao]),
      currentUserId: () => 'user-1',
      savedAreas: {'Trabalhista', 'Cível'},
      today: () => DateTime(2026, 12, 9),
    );
    addTearDown(office.dispose);
    final agenda = AgendaViewModel(repository: FakeAgendaRepository(), currentUserId: () => 'user-1');
    addTearDown(agenda.dispose);
    repository = FakeFinanceRepository()..entries = entries;
    final finance = FinanceViewModel(
      repository: repository,
      currentUserId: () => 'user-1',
      today: () => DateTime(2026, 12, 9),
    );
    addTearDown(finance.dispose);

    await tester.pumpWidget(MaterialApp(
      home: OfficeWidget(viewModel: office, agendaViewModel: agenda, financeViewModel: finance, crmViewModel: emptyCrm(), publicationsViewModel: emptyPublications()),
    ));
    await tester.pump();
    await openOfficeTab(tester, 'Financeiro');
    return finance;
  }

  List<String> writes() => repository.calls.where((call) => !call.startsWith('load')).toList();

  final entries = [
    financeEntry(1, cents: 300000, date: DateTime(2026, 12, 2), processId: 10, description: 'Honorários parcela 1'),
    financeEntry(2,
        category: FinanceCategory.courtCosts, cents: 50000, date: DateTime(2026, 12, 8), processId: 10,
        description: 'Custas iniciais'),
    financeEntry(3, cents: 70000, date: DateTime(2026, 11, 20), clientId: 2, description: 'Consulta'),
  ];

  testWidgets('mostra o resumo do mês e os lançamentos', (tester) async {
    await openFinance(tester, entries);

    expect(find.text('Dezembro de 2026'), findsOneWidget);
    expect(find.text('R\$ 3.000,00'), findsOneWidget);
    expect(find.text('R\$ 500,00'), findsOneWidget);
    expect(find.text('R\$ 2.500,00'), findsOneWidget);
    expect(find.text('Honorários parcela 1'), findsOneWidget);
    expect(find.text('+ R\$ 3.000,00'), findsOneWidget);
    expect(find.text('- R\$ 500,00'), findsOneWidget);
    expect(find.textContaining('Processo: Maria x Empresa Alfa'), findsNWidgets(2));
    expect(find.textContaining('Cliente: Maria Souza'), findsNWidgets(2));
    // Lançamento de novembro fica de fora.
    expect(find.text('Consulta'), findsNothing);
    expect(find.text('Novo lançamento'), findsOneWidget);
  });

  testWidgets('troca de mês, ano e filtro', (tester) async {
    await openFinance(tester, entries);

    await tester.tap(find.byTooltip('Mês anterior'));
    await tester.pumpAndSettle();
    expect(find.text('Novembro de 2026'), findsOneWidget);
    expect(find.text('Consulta'), findsOneWidget);
    expect(find.textContaining('Cliente: João Lima'), findsOneWidget);

    await tester.tap(find.text('Ano'));
    await tester.pumpAndSettle();
    expect(find.text('Ano de 2026'), findsOneWidget);
    expect(find.text('R\$ 3.700,00'), findsOneWidget);

    await tester.tap(find.widgetWithText(ChoiceChip, 'Despesas'));
    await tester.pumpAndSettle();
    expect(find.text('Custas iniciais'), findsOneWidget);
    expect(find.text('Consulta'), findsNothing);
    expect(find.text('Totais com os filtros aplicados.'), findsOneWidget);

    await tester.tap(find.text('Mês atual'));
    await tester.pumpAndSettle();
    expect(find.text('Dezembro de 2026'), findsOneWidget);
  });

  testWidgets('escolhe mês e ano no seletor', (tester) async {
    await openFinance(tester, entries);

    await tester.tap(find.text('Dezembro de 2026'));
    await tester.pumpAndSettle();
    await tester.tap(find.byTooltip('Ano anterior').last);
    await tester.pumpAndSettle();
    await tester.tap(find.text('mar'));
    await tester.pumpAndSettle();
    expect(find.text('Março de 2025'), findsOneWidget);
    expect(find.text('Nada neste período'), findsOneWidget);
  });

  testWidgets('resumo por processo e por cliente', (tester) async {
    await openFinance(tester, entries);

    await tester.tap(find.text('Por processo'));
    await tester.pumpAndSettle();
    expect(find.text('Maria x Empresa Alfa'), findsOneWidget);
    expect(find.textContaining('Honorário esperado: R\$ 15.000,00', findRichText: true), findsOneWidget);
    expect(find.textContaining('Falta receber: R\$ 12.000,00', findRichText: true), findsOneWidget);

    await tester.tap(find.text('Por cliente'));
    await tester.pumpAndSettle();
    expect(find.text('Maria Souza'), findsOneWidget);
    expect(find.text('João Lima'), findsOneWidget);
    expect(find.textContaining('Recebido: R\$ 700,00', findRichText: true), findsOneWidget);
  });

  testWidgets('o formulário valida, preenche o cliente pelo processo e salva', (tester) async {
    await openFinance(tester, const []);
    expect(find.text('Nenhum lançamento'), findsOneWidget);

    await tester.tap(find.text('Novo lançamento'));
    await tester.pumpAndSettle();
    expect(find.text('Novo recebimento'), findsOneWidget);
    // A data já vem com hoje.
    expect(find.text('09/12/2026'), findsOneWidget);

    await tester.tap(find.text('Salvar'));
    await tester.pumpAndSettle();
    expect(find.text('Informe o valor.'), findsOneWidget);
    expect(find.text('Descreva o lançamento.'), findsOneWidget);

    await tester.enterText(find.widgetWithText(TextField, 'Valor (R\$) *'), '1.500,00');
    await tester.enterText(find.widgetWithText(TextField, 'Descrição *'), 'Parcela 1');
    await tester.tap(find.text('Sem processo'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Maria x Empresa Alfa').last);
    await tester.pumpAndSettle();
    expect(find.text('Maria Souza'), findsOneWidget);

    await tester.tap(find.text('Salvar'));
    await tester.pumpAndSettle();
    expect(writes(), ['create:user-1:fees:150000:Parcela 1']);
    expect(find.text('Lançamento salvo com sucesso!'), findsOneWidget);
  });

  testWidgets('despesa troca as categorias e excluir pede confirmação', (tester) async {
    await openFinance(tester, entries);

    await tester.tap(find.text('Novo lançamento'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Despesa'));
    await tester.pumpAndSettle();
    expect(find.text('Nova despesa'), findsOneWidget);
    expect(find.text('Custas'), findsOneWidget);
    await tester.tap(find.text('Cancelar'));
    await tester.pumpAndSettle();

    await tester.tap(find.byTooltip('Excluir lançamento').first);
    await tester.pumpAndSettle();
    expect(find.textContaining('Custas iniciais'), findsWidgets);
    await tester.tap(find.text('Excluir'));
    await tester.pumpAndSettle();
    expect(writes(), ['delete:2']);
  });

  testWidgets('funciona no celular (375x812), com o menu lateral', (tester) async {
    await openFinance(tester, entries, size: const Size(375, 812));
    expect(tester.takeException(), isNull);
    expect(find.text('Dezembro de 2026'), findsOneWidget);
    final list = find.descendant(of: find.byType(ListView), matching: find.byType(Scrollable)).first;
    await tester.scrollUntilVisible(find.text('Honorários parcela 1'), 200.0, scrollable: list);
    expect(tester.takeException(), isNull);

    await tester.ensureVisible(find.text('Por processo'));
    await tester.tap(find.text('Por processo'));
    await tester.pumpAndSettle();
    expect(tester.takeException(), isNull);

    await tester.tap(find.text('Novo lançamento'));
    await tester.pumpAndSettle();
    expect(tester.takeException(), isNull);
    expect(find.text('Novo recebimento'), findsOneWidget);
    await tester.tap(find.text('Cancelar'));
    await tester.pumpAndSettle();

    await openOfficeTab(tester, 'Clientes');
    expect(find.text('Novo cliente'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });

  for (final size in const [Size(1200, 1600), Size(375, 812)]) {
    testWidgets('fluxo de caixa mostra saldos e ignora o filtro de tipo (${size.width.toInt()} px)', (tester) async {
      final finance = await openFinance(tester, entries, size: size);
      finance.setKindFilter(FinanceKind.income);
      await tester.pump();
      // No meio da tela, longe do botão flutuante.
      await Scrollable.ensureVisible(tester.element(find.text('Fluxo de caixa')), alignment: 0.5);
      await tester.pumpAndSettle();
      await tester.tap(find.text('Fluxo de caixa'));
      await tester.pumpAndSettle();

      expect(finance.filter.kind, isNull);
      expect(find.text('Recebimentos'), findsNothing);
      final list = find.descendant(of: find.byType(ListView), matching: find.byType(Scrollable)).first;
      await tester.scrollUntilVisible(find.text('Saldo final'), 200.0, scrollable: list);
      expect(find.text('Saldo anterior'), findsOneWidget);
      expect(find.text('R\$ 700,00'), findsOneWidget);
      expect(find.text('02/12/2026'), findsOneWidget);
      expect(find.text('R\$ 3.200,00'), findsNWidgets(2)); // saldo do último dia e saldo final
      expect(tester.takeException(), isNull);
    });
  }

  testWidgets('sucumbenciais mostra esperado, recebido e o que falta', (tester) async {
    final finance = await openFinance(tester, [
      financeEntry(1, category: FinanceCategory.lossFees, cents: 40000),
    ]);
    await tester.tap(find.text('Sucumbenciais'));
    await tester.pumpAndSettle();
    expect(finance.view, FinanceView.lossFees);
    expect(find.text('Sem processo vinculado'), findsOneWidget);
    expect(find.textContaining('Recebido: R\$ 400,00', findRichText: true), findsNWidgets(2));
    expect(tester.takeException(), isNull);
  });
}
