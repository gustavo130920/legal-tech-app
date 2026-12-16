import 'package:flutter/gestures.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:legal_flow/features/office/domain/office_models.dart';
import 'package:legal_flow/features/office/ui/agenda_view_model.dart';
import 'package:legal_flow/features/office/ui/finance_view_model.dart';
import 'package:legal_flow/features/office/ui/office_view_model.dart';
import 'package:legal_flow/pages/office/office_widget.dart';

import '../features/office/kanban_test.dart' show aIniciar, andamento;
import '../features/office/agenda_view_model_test.dart' show FakeAgendaRepository;
import '../features/office/finance_view_model_test.dart' show FakeFinanceRepository;
import '../features/office/office_view_model_test.dart' show FakeOfficeRepository, maria;
import 'office_test_helpers.dart';

void main() {
  setUpAll(() => GoogleFonts.config.allowRuntimeFetching = false);

  late FakeOfficeRepository repository;

  Future<void> openKanban(WidgetTester tester, OfficeData data) async {
    tester.view.physicalSize = const Size(1400, 1000);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.reset);

    repository = FakeOfficeRepository()..data = data;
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
    await openOfficeTab(tester, 'Kanban');
  }

  List<String> writes() => repository.calls.where((call) => !call.startsWith('load')).toList();

  final mariaCase = LegalCase(
    id: 1,
    clientId: 1,
    area: 'Trabalhista',
    title: 'Maria x Empresa Alfa',
    startedOn: DateTime(2025, 10, 9),
    kanbanColumnId: 1,
  );

  testWidgets('mostra as colunas e o cartão com cliente, área e tempo em andamento', (tester) async {
    await openKanban(tester, OfficeData(clients: const [maria], cases: [mariaCase], columns: const [aIniciar, andamento]));

    expect(find.text('Sem coluna'), findsOneWidget);
    expect(find.text('A iniciar'), findsOneWidget);
    expect(find.text('Em andamento'), findsWidgets);
    expect(find.text('Maria x Empresa Alfa'), findsOneWidget);
    expect(find.text('Maria Souza'), findsOneWidget);
    expect(find.text('Em andamento há 1 ano e 2 meses'), findsOneWidget);
    expect(find.text('Nova coluna'), findsOneWidget);
    expect(find.text('Monte seu quadro'), findsNothing);
  });

  testWidgets('sem colunas, oferece as sugeridas e só cria depois do clique', (tester) async {
    await openKanban(tester, OfficeData(clients: const [], cases: [mariaCase]));

    expect(find.text('Monte seu quadro'), findsOneWidget);
    expect(writes(), isEmpty);

    await tester.tap(find.text('Usar colunas sugeridas'));
    await tester.pumpAndSettle();
    expect(writes(), ['createColumns:user-1:A iniciar|Em andamento|Aguardando decisão|Recurso|Finalizado@0']);
  });

  testWidgets('move o cartão pelo menu "Mover para…"', (tester) async {
    await openKanban(tester, OfficeData(clients: const [], cases: [mariaCase], columns: const [aIniciar, andamento]));

    await tester.tap(find.byTooltip('Mover para…'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Mover para Em andamento'));
    await tester.pumpAndSettle();

    expect(writes(), ['saveCards:1>2#0']);
  });

  testWidgets('arrasta o cartão para outra coluna', (tester) async {
    await openKanban(tester, OfficeData(clients: const [], cases: [mariaCase], columns: const [aIniciar, andamento]));

    final from = tester.getCenter(find.text('Maria x Empresa Alfa'));
    final to = tester.getCenter(find.text('Arraste processos para cá.'));
    final gesture = await tester.startGesture(from);
    // Nos testes a plataforma é Android: o arraste começa com toque longo.
    await tester.pump(kLongPressTimeout + const Duration(milliseconds: 100));
    await gesture.moveTo(from + const Offset(20, 20));
    await tester.pump();
    await gesture.moveTo(to);
    await tester.pump();
    await gesture.up();
    await tester.pumpAndSettle();

    expect(writes(), ['saveCards:1>2#0']);
  });

  testWidgets('ao excluir coluna com cartões, pergunta para onde levá-los', (tester) async {
    await openKanban(tester, OfficeData(clients: const [], cases: [mariaCase], columns: const [aIniciar, andamento]));

    await tester.tap(find.byTooltip('Opções da coluna A iniciar'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Excluir coluna'));
    await tester.pumpAndSettle();

    expect(find.textContaining('tem 1 processo. Para onde'), findsOneWidget);
    await tester.tap(find.byType(DropdownButtonFormField<int?>));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Em andamento').last);
    await tester.pumpAndSettle();
    await tester.tap(find.widgetWithText(ElevatedButton, 'Excluir coluna'));
    await tester.pumpAndSettle();

    expect(writes(), ['saveCards:1>2#0', 'deleteColumn:1']);
  });

  testWidgets('cria e renomeia coluna, avisando nome repetido', (tester) async {
    await openKanban(tester, const OfficeData(clients: [], cases: [], columns: [aIniciar]));

    await tester.tap(find.text('Nova coluna'));
    await tester.pumpAndSettle();
    await tester.enterText(find.byType(TextField), 'a iniciar');
    await tester.tap(find.text('Salvar'));
    await tester.pumpAndSettle();
    expect(find.text('Já existe uma coluna com esse nome.'), findsOneWidget);

    await tester.enterText(find.byType(TextField), 'Perícia');
    await tester.tap(find.text('Salvar'));
    await tester.pumpAndSettle();

    await tester.tap(find.byTooltip('Opções da coluna A iniciar'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Renomear'));
    await tester.pumpAndSettle();
    await tester.enterText(find.byType(TextField), 'Novos');
    await tester.tap(find.text('Salvar'));
    await tester.pumpAndSettle();

    expect(writes(), ['createColumns:user-1:Perícia@1', 'renameColumn:1:Novos']);
  });
}
