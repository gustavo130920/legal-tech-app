import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:legal_flow/core/theme/app_theme.dart';
import 'package:legal_flow/features/office/data/publications_repository.dart';
import 'package:legal_flow/features/office/domain/office_models.dart';
import 'package:legal_flow/features/office/domain/publications.dart';
import 'package:legal_flow/features/office/ui/agenda_view_model.dart';
import 'package:legal_flow/features/office/ui/finance_view_model.dart';
import 'package:legal_flow/features/office/ui/office_view_model.dart';
import 'package:legal_flow/features/office/ui/publications_view_model.dart';
import 'package:legal_flow/pages/office/office_widget.dart';

import '../features/office/agenda_view_model_test.dart' show FakeAgendaRepository;
import '../features/office/finance_view_model_test.dart' show FakeFinanceRepository;
import '../features/office/office_view_model_test.dart' show FakeOfficeRepository;
import '../features/office/publications_test.dart' show cnjItem;
import '../features/office/publications_view_model_test.dart' show FakeOabStore, FakePublicationsRepository;
import 'office_test_helpers.dart';

void main() {
  setUpAll(() => GoogleFonts.config.allowRuntimeFetching = false);

  late FakePublicationsRepository repository;
  late AgendaViewModel agenda;

  Future<void> open(WidgetTester tester,
      {Size size = const Size(1200, 1600), Brightness brightness = Brightness.dark}) async {
    tester.view.physicalSize = size;
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.reset);
    DateTime today() => DateTime(2026, 12, 15);
    final office = OfficeViewModel(
      repository: FakeOfficeRepository()
        ..data = OfficeData(clients: const [], cases: [
          LegalCase(
              id: 10,
              area: 'Civil',
              title: 'Maria x Banco',
              startedOn: DateTime(2026, 1, 5),
              cnjNumber: '0000001-58.2026.8.26.0100'),
          LegalCase(id: 11, area: 'Civil', title: 'Outro caso', startedOn: DateTime(2026, 1, 5)),
        ]),
      currentUserId: () => 'user-1',
      today: today,
    );
    agenda = AgendaViewModel(repository: FakeAgendaRepository(), currentUserId: () => 'user-1', today: today);
    final finance = FinanceViewModel(repository: FakeFinanceRepository(), currentUserId: () => 'user-1', today: today);
    final publications = PublicationsViewModel(
      repository: repository,
      store: FakeOabStore()..saved['user-1'] = const OabRegistration(number: '123456', state: 'SP'),
      currentUserId: () => 'user-1',
      today: today,
    );
    for (final vm in <ChangeNotifier>[office, agenda, finance, publications]) {
      addTearDown(vm.dispose);
    }
    await tester.pumpWidget(MaterialApp(
      theme: buildAppTheme(brightness),
      supportedLocales: const [Locale('pt', 'BR')],
      localizationsDelegates: GlobalMaterialLocalizations.delegates,
      home: OfficeWidget(
        viewModel: office,
        agendaViewModel: agenda,
        financeViewModel: finance,
        crmViewModel: emptyCrm(),
        publicationsViewModel: publications,
      ),
    ));
    await tester.pumpAndSettle();
    await openOfficeTab(tester, 'Publicações');
  }

  Future<void> search(WidgetTester tester) async {
    await tester.ensureVisible(find.text('Buscar publicações'));
    await tester.tap(find.text('Buscar publicações'));
    await tester.pumpAndSettle();
  }

  setUp(() {
    repository = FakePublicationsRepository()
      ..pages = {
        '123456N': [
          PublicationPage(total: 2, items: [
            publicationFromJson(cnjItem()),
            publicationFromJson(cnjItem(id: 2, changes: {
              'numero_processo': '00000022820268260100',
              'numeroprocessocommascara': '0000002-28.2026.8.26.0100',
              'texto': '<b>Segundo texto</b>',
              'ativo': false,
            })),
          ]),
        ],
      };
  });

  testWidgets('abre com a OAB lembrada, o aviso e a fonte, sem consultar sozinha', (tester) async {
    await open(tester);
    expect(find.text('123456'), findsOneWidget);
    expect(find.text('SP'), findsOneWidget);
    expect(find.textContaining('não substitui a conferência no diário oficial'), findsOneWidget);
    expect(find.text('08/12/2026'), findsOneWidget);
    expect(repository.calls, isEmpty);
    expect(find.byType(FloatingActionButton), findsNothing);
  });

  testWidgets('lista, aponta o processo cadastrado, filtra e abre o texto inteiro', (tester) async {
    await open(tester);
    await search(tester);

    expect(find.text('Todas (2)'), findsOneWidget);
    expect(find.text('Seu processo: Maria x Banco'), findsOneWidget);
    expect(find.text('Cancelada pelo tribunal'), findsOneWidget);
    expect(find.textContaining('<b>'), findsNothing);

    await tester.tap(find.text('Dos meus processos (1)'));
    await tester.pumpAndSettle();
    expect(find.text('Segundo texto'), findsNothing);

    await tester.tap(find.text('Ler tudo'));
    await tester.pumpAndSettle();
    final dialog = find.byType(AlertDialog);
    expect(find.descendant(of: dialog, matching: find.text('Intime-se a parte autora.')), findsOneWidget);
    expect(find.descendant(of: dialog, matching: find.textContaining('OAB 999999N/SP')), findsOneWidget);
    expect(find.text('Abrir no tribunal'), findsOneWidget);
    expect(find.text('Certidão (PDF)'), findsOneWidget);
  });

  testWidgets('cria o prazo no processo certo, com a data em branco e obrigatória', (tester) async {
    await open(tester);
    // Um filtro esquecido na agenda não pode mudar o processo do prazo.
    agenda.setProcessFilter(11);
    await search(tester);

    // Na mesma data, a publicação de número maior vem antes: a 2, sem processo.
    await tester.tap(find.text('Criar prazo').first);
    await tester.pumpAndSettle();
    expect(find.text('Intimação - 0000002-28.2026.8.26.0100'), findsOneWidget);
    expect(find.text('Sem processo'), findsOneWidget);
    await tester.tap(find.text('Cancelar'));
    await tester.pumpAndSettle();

    await tester.tap(find.text('Criar prazo').last);
    await tester.pumpAndSettle();
    expect(find.text('Intimação - 0000001-58.2026.8.26.0100'), findsOneWidget);
    expect(find.text('Maria x Banco'), findsOneWidget);
    final date = find.widgetWithText(TextField, 'Data final *');
    expect(tester.widget<TextField>(date).controller!.text, isEmpty);

    await tester.tap(find.text('Salvar'));
    await tester.pumpAndSettle();
    expect(find.byType(AlertDialog), findsOneWidget);

    await tester.enterText(date, '18/12/2026');
    await tester.tap(find.text('Salvar'));
    await tester.pumpAndSettle();
    expect(find.byType(AlertDialog), findsNothing);
    expect(find.text('Prazo salvo na agenda!'), findsOneWidget);
  });

  testWidgets('mostra carregando, vazio e erro com nova tentativa', (tester) async {
    await open(tester);
    repository
      ..pages = {}
      ..gate = Completer<void>();
    await tester.tap(find.text('Buscar publicações'));
    await tester.pump();
    expect(find.text('Consultando o CNJ...'), findsOneWidget);
    repository.gate!.complete();
    await tester.pumpAndSettle();
    expect(find.text('Nenhuma publicação encontrada'), findsOneWidget);

    repository.error = const PublicationsException('Muitas buscas seguidas.');
    await search(tester);
    expect(find.text('A busca não foi concluída'), findsOneWidget);
    expect(find.text('Muitas buscas seguidas.'), findsOneWidget);
    expect(find.text('Nenhuma publicação encontrada'), findsNothing);

    repository.error = null;
    await tester.tap(find.text('Tentar de novo'));
    await tester.pumpAndSettle();
    expect(find.text('Nenhuma publicação encontrada'), findsOneWidget);
  });

  testWidgets('os atalhos mudam o período e o formulário mostra os erros', (tester) async {
    await open(tester);
    await tester.tap(find.text('Últimos 30 dias'));
    await tester.pumpAndSettle();
    expect(find.text('15/11/2026'), findsOneWidget);

    await tester.enterText(find.widgetWithText(TextField, 'Número da OAB *'), 'abc');
    await tester.enterText(find.widgetWithText(TextField, 'De *'), '20/12/2026');
    await search(tester);
    expect(find.text('Digite só o número da OAB. Ex: 123456'), findsOneWidget);
    expect(find.text('O fim não pode ser antes do início.'), findsOneWidget);
    expect(repository.calls, isEmpty);
  });

  for (final brightness in Brightness.values) {
    testWidgets('cabe no celular, modo ${brightness.name}', (tester) async {
      await open(tester, size: const Size(375, 812), brightness: brightness);
      expect(tester.takeException(), isNull);
      await search(tester);
      await tester.scrollUntilVisible(find.text('Seu processo: Maria x Banco'), 200,
          scrollable: find.byType(Scrollable).first);
      await tester.pumpAndSettle();
      expect(tester.takeException(), isNull);
      await tester.ensureVisible(find.text('Ler tudo').last);
      await tester.pumpAndSettle();
      await tester.tap(find.text('Ler tudo').last);
      await tester.pumpAndSettle();
      expect(find.byType(AlertDialog), findsOneWidget);
      expect(tester.takeException(), isNull);
    });
  }
}
