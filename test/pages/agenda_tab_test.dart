import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:legal_flow/features/office/domain/agenda.dart';
import 'package:legal_flow/features/office/domain/office_models.dart';
import 'package:legal_flow/features/office/ui/agenda_view_model.dart';
import 'package:legal_flow/features/office/ui/finance_view_model.dart';
import 'package:legal_flow/features/office/ui/office_view_model.dart';
import 'package:legal_flow/pages/office/office_widget.dart';

import '../features/office/agenda_test.dart' show agendaItem;
import '../features/office/agenda_view_model_test.dart' show FakeAgendaRepository;
import '../features/office/finance_view_model_test.dart' show FakeFinanceRepository;
import '../features/office/office_view_model_test.dart' show FakeOfficeRepository;
import 'office_test_helpers.dart';

void main() {
  setUpAll(() => GoogleFonts.config.allowRuntimeFetching = false);

  late FakeAgendaRepository repository;

  final processo = LegalCase(id: 10, area: 'Trabalhista', title: 'Maria x Empresa Alfa', startedOn: DateTime(2026, 1, 5));

  Future<AgendaViewModel> openAgenda(WidgetTester tester, List<AgendaItem> items, {Size size = const Size(1200, 1600)}) async {
    tester.view.physicalSize = size;
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.reset);

    final office = OfficeViewModel(
      repository: FakeOfficeRepository()..data = OfficeData(clients: const [], cases: [processo]),
      currentUserId: () => 'user-1',
      savedAreas: {'Trabalhista'},
      today: () => DateTime(2026, 12, 9),
    );
    addTearDown(office.dispose);
    repository = FakeAgendaRepository()..items = items;
    final agenda = AgendaViewModel(
      repository: repository,
      currentUserId: () => 'user-1',
      today: () => DateTime(2026, 12, 9),
    );
    addTearDown(agenda.dispose);

    final finance = FinanceViewModel(repository: FakeFinanceRepository(), currentUserId: () => 'user-1');
    addTearDown(finance.dispose);

    await tester.pumpWidget(MaterialApp(home: OfficeWidget(viewModel: office, agendaViewModel: agenda, financeViewModel: finance, crmViewModel: emptyCrm(), publicationsViewModel: emptyPublications())));
    await tester.pump();
    await openOfficeTab(tester, 'Agenda');
    return agenda;
  }

  List<String> writes() => repository.calls.where((call) => !call.startsWith('load')).toList();

  final items = [
    agendaItem(1, title: 'Contestação', due: DateTime(2026, 12, 7), processId: 10),
    agendaItem(2, title: 'Audiência', kind: AgendaKind.appointment, due: DateTime(2026, 12, 9), time: '14:00'),
    agendaItem(3, title: 'Recurso', due: DateTime(2026, 12, 25)),
    agendaItem(4, title: 'Ligar para o cliente', kind: AgendaKind.task),
  ];

  testWidgets('a lista separa atrasados, hoje e o resto, com avisos de feriado', (tester) async {
    await openAgenda(tester, items);

    expect(find.text('Atrasados (1)'), findsOneWidget);
    expect(find.text('Hoje (1)'), findsOneWidget);
    expect(find.text('Venceu há 2 dias'), findsOneWidget);
    expect(find.text('Processo: Maria x Empresa Alfa'), findsOneWidget);
    expect(find.text('Feriado nacional: Natal.'), findsOneWidget);
    expect(find.text('Tarefas sem data (1)'), findsOneWidget);
    // Contador de atrasados na aba.
    expect(find.text('1'), findsWidgets);
    expect(find.text('Novo item'), findsOneWidget);
  });

  testWidgets('marcar como feito some da lista de pendentes', (tester) async {
    await openAgenda(tester, items);

    await tester.tap(find.byType(Checkbox).first);
    await tester.pumpAndSettle();

    expect(writes(), ['setDone:1:true']);
    expect(find.text('Atrasados (1)'), findsNothing);
  });

  testWidgets('o calendário mostra o dia escolhido e seus avisos', (tester) async {
    await openAgenda(tester, items);

    await tester.tap(find.text('Calendário'));
    await tester.pumpAndSettle();
    expect(find.text('Dezembro de 2026'), findsOneWidget);
    expect(find.text('qua, 09/12/2026'), findsOneWidget);
    expect(find.text('Audiência'), findsOneWidget);

    await tester.tap(find.text('25'));
    await tester.pumpAndSettle();
    expect(find.text('sex, 25/12/2026'), findsOneWidget);
    expect(find.text('Recurso'), findsOneWidget);
    expect(find.text('Feriado nacional: Natal.'), findsOneWidget);

    await tester.tap(find.byTooltip('Próximo mês'));
    await tester.pumpAndSettle();
    expect(find.text('Janeiro de 2027'), findsOneWidget);
  });

  testWidgets('o formulário avisa feriado sem mudar a data e salva', (tester) async {
    await openAgenda(tester, const []);
    expect(find.text('Agenda vazia'), findsOneWidget);

    await tester.tap(find.text('Novo item'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Salvar'));
    await tester.pumpAndSettle();
    expect(find.text('Descreva o prazo.'), findsOneWidget);
    expect(find.text('Informe a data.'), findsOneWidget);

    await tester.enterText(find.widgetWithText(TextField, 'Descrição *'), 'Contestação');
    await tester.enterText(find.widgetWithText(TextField, 'Data final *'), '25/12/2026');
    await tester.pump();
    expect(find.text('Feriado nacional: Natal.'), findsOneWidget);
    expect(find.text('É só um aviso: a data digitada não muda.'), findsOneWidget);

    await tester.tap(find.text('Salvar'));
    await tester.pumpAndSettle();
    expect(writes(), ['create:user-1:deadline:Contestação']);
  });

  testWidgets('funciona no celular, em lista e em calendário', (tester) async {
    await openAgenda(tester, items, size: const Size(375, 812));
    expect(tester.takeException(), isNull);
    expect(find.text('Atrasados (1)'), findsOneWidget);

    await tester.tap(find.text('Calendário'));
    await tester.pumpAndSettle();
    expect(tester.takeException(), isNull);
    expect(find.text('Dezembro de 2026'), findsOneWidget);
  });
}
