import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:legal_flow/core/theme/app_theme.dart';
import 'package:legal_flow/features/office/domain/agenda.dart';
import 'package:legal_flow/features/office/domain/client_search.dart';
import 'package:legal_flow/features/office/domain/office_models.dart';
import 'package:legal_flow/features/office/ui/agenda_view_model.dart';
import 'package:legal_flow/features/office/ui/finance_view_model.dart';
import 'package:legal_flow/features/office/ui/office_view_model.dart';
import 'package:legal_flow/pages/office/agenda_form_dialog.dart';
import 'package:legal_flow/pages/office/case_form_dialog.dart';
import 'package:legal_flow/pages/office/office_widget.dart';

import '../features/office/agenda_test.dart' show agendaItem;
import '../features/office/agenda_view_model_test.dart' show FakeAgendaRepository;
import '../features/office/finance_view_model_test.dart' show FakeFinanceRepository;
import '../features/office/office_view_model_test.dart' show FakeOfficeRepository;
import 'office_test_helpers.dart';

const clients = [
  Client(id: 1, name: 'Maria Souza', document: '111.222.333-44'),
  Client(id: 2, name: 'João Lima', email: 'joao@exemplo.com'),
  Client(id: 3, name: 'João Lima Filho'),
];

void main() {
  setUpAll(() => GoogleFonts.config.allowRuntimeFetching = false);

  group('searchClients', () {
    List<int> ids(String text) => searchClients(clients, text).map((client) => client.id).toList();

    test('acha sem acento, por CPF e por e-mail', () {
      expect(ids('joao'), [2, 3]);
      expect(ids('222333'), [1]);
      expect(ids('exemplo.com'), [2]);
      expect(ids(''), [1, 2, 3]);
      expect(ids('zzz'), isEmpty);
    });

    test('nome exato só vale se for de um cliente', () {
      expect(exactClient(clients, 'joao lima')?.id, 2);
      expect(exactClient(clients, 'João'), isNull);
      expect(exactClient([...clients, const Client(id: 4, name: 'Maria Souza')], 'Maria Souza'), isNull);
    });
  });

  group('cliente no formulário do processo', () {
    LegalCaseInput? saved;

    Future<void> openForm(WidgetTester tester, {int? clientId}) async {
      saved = null;
      tester.view.physicalSize = const Size(1200, 1600);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(tester.view.reset);
      await tester.pumpWidget(MaterialApp(
        home: Scaffold(
          body: CaseFormDialog(
            legalCase: LegalCase(
                id: 1, clientId: clientId, area: 'Civil', title: 'Caso', startedOn: DateTime(2026, 1, 5)),
            areas: const ['Civil'],
            clients: clients,
            onSave: (input) async => saved = input,
          ),
        ),
      ));
      await tester.pumpAndSettle();
    }

    final field = find.widgetWithText(TextField, 'Cliente');

    testWidgets('digitar parte do nome mostra só quem combina e escolher vincula', (tester) async {
      await openForm(tester);
      await tester.enterText(field, 'joao');
      await tester.pumpAndSettle();
      expect(find.text('Maria Souza'), findsNothing);
      await tester.tap(find.text('João Lima Filho'));
      await tester.pumpAndSettle();
      expect(find.textContaining('Cliente vinculado'), findsOneWidget);
      await tester.tap(find.text('Salvar'));
      await tester.pumpAndSettle();
      expect(saved?.clientId, 3);
    });

    testWidgets('texto que não é um cliente impede salvar', (tester) async {
      await openForm(tester, clientId: 1);
      await tester.enterText(field, 'Fulano');
      await tester.pumpAndSettle();
      await tester.tap(find.text('Salvar'));
      await tester.pumpAndSettle();
      expect(find.text('Escolha um cliente da lista ou apague o texto.'), findsOneWidget);
      expect(saved, isNull);
    });

    testWidgets('sucumbência fora de 5% a 15% impede salvar', (tester) async {
      await openForm(tester);
      await tester.enterText(find.widgetWithText(TextField, 'Valor usado na conta (R\$)'), '20.000,00');
      await tester.enterText(find.widgetWithText(TextField, '% de sucumbência'), '20');
      await tester.tap(find.text('Salvar'));
      await tester.pumpAndSettle();
      expect(find.text('Use uma porcentagem de 5% a 15%.'), findsOneWidget);
      expect(saved, isNull);

      await tester.enterText(find.widgetWithText(TextField, '% de sucumbência'), '15');
      await tester.pumpAndSettle();
      expect(find.text('Honorário sucumbencial esperado: R\$ 3.000,00'), findsOneWidget);
      await tester.tap(find.text('Salvar'));
      await tester.pumpAndSettle();
      expect((saved?.lossFeeBaseCents, saved?.lossFeePercent), (2000000, 15.0));
    });

    testWidgets('dá para tirar o cliente do processo', (tester) async {
      await openForm(tester, clientId: 1);
      await tester.tap(find.byTooltip('Tirar o cliente'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Salvar'));
      await tester.pumpAndSettle();
      expect(saved, isNotNull);
      expect(saved!.clientId, isNull);
    });
  });

  group('prazos no cartão do processo', () {
    Future<void> openCases(WidgetTester tester, List<AgendaItem> items,
        {Size size = const Size(1200, 1600), Brightness brightness = Brightness.dark}) async {
      tester.view.physicalSize = size;
      tester.view.devicePixelRatio = 1.0;
      addTearDown(tester.view.reset);
      DateTime today() => DateTime(2026, 12, 9);
      final office = OfficeViewModel(
        repository: FakeOfficeRepository()
          ..data = OfficeData(clients: clients, cases: [
            LegalCase(id: 10, area: 'Civil', title: 'Maria x Alfa', startedOn: DateTime(2026, 1, 5)),
          ]),
        currentUserId: () => 'user-1',
        savedAreas: {'Civil'},
        today: today,
      );
      final agenda = AgendaViewModel(
          repository: FakeAgendaRepository()..items = items, currentUserId: () => 'user-1', today: today);
      final finance = FinanceViewModel(repository: FakeFinanceRepository(), currentUserId: () => 'user-1');
      addTearDown(office.dispose);
      addTearDown(agenda.dispose);
      addTearDown(finance.dispose);
      await tester.pumpWidget(MaterialApp(
        theme: buildAppTheme(brightness),
        home: OfficeWidget(viewModel: office, agendaViewModel: agenda, financeViewModel: finance, crmViewModel: emptyCrm(), publicationsViewModel: emptyPublications()),
      ));
      await tester.pump();
      await openOfficeTab(tester, 'Processos');
    }

    final items = [
      agendaItem(1, title: 'Contestação', due: DateTime(2026, 12, 7), processId: 10),
      agendaItem(2, title: 'Audiência', kind: AgendaKind.appointment, due: DateTime(2026, 12, 9), processId: 10),
      agendaItem(3, title: 'Recurso', due: DateTime(2026, 12, 25), processId: 10),
      agendaItem(4, title: 'Memoriais', due: DateTime(2027, 2, 1), processId: 10),
      agendaItem(5, title: 'Réplica', due: DateTime(2026, 11, 3), processId: 10).withDone(true),
      agendaItem(6, title: 'De outro lugar', due: DateTime(2026, 12, 10)),
    ];

    testWidgets('mostra os 3 mais urgentes e o resto em "Ver todos"', (tester) async {
      await openCases(tester, items);
      expect(find.text('Prazos e agenda (4)'), findsOneWidget);
      expect(find.textContaining('Venceu há 2 dias'), findsOneWidget);
      expect(find.text('Recurso'), findsOneWidget);
      expect(find.text('Memoriais'), findsNothing);
      expect(find.text('Réplica'), findsNothing);
      expect(find.text('De outro lugar'), findsNothing);

      await tester.tap(find.text('Ver todos (5)'));
      await tester.pumpAndSettle();
      expect(find.text('Memoriais'), findsOneWidget);
      expect(find.text('Réplica'), findsOneWidget);
    });

    testWidgets('tocar no prazo abre o prazo, e não o processo', (tester) async {
      await openCases(tester, items);
      await tester.tap(find.text('Contestação'));
      await tester.pumpAndSettle();
      expect(find.byType(AgendaFormDialog), findsOneWidget);
      expect(find.byType(CaseFormDialog), findsNothing);
    });

    testWidgets('"Novo prazo" já vem com o processo escolhido', (tester) async {
      await openCases(tester, const []);
      expect(find.text('Nenhum prazo vinculado.'), findsOneWidget);
      await tester.tap(find.text('Novo prazo'));
      await tester.pumpAndSettle();
      expect(tester.widget<AgendaFormDialog>(find.byType(AgendaFormDialog)).initialProcessId, 10);
    });

    for (final brightness in Brightness.values) {
      testWidgets('cabe no celular no modo ${brightness.name}', (tester) async {
        await openCases(tester, items, size: const Size(375, 812), brightness: brightness);
        expect(tester.takeException(), isNull);
      });
    }
  });
}
