import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:legal_flow/core/theme/app_theme.dart';
import 'package:legal_flow/features/office/data/crm_repository.dart';
import 'package:legal_flow/features/office/domain/contacts.dart';
import 'package:legal_flow/features/office/domain/crm.dart';
import 'package:legal_flow/features/office/domain/office_models.dart';
import 'package:legal_flow/features/office/ui/agenda_view_model.dart';
import 'package:legal_flow/features/office/ui/crm_view_model.dart';
import 'package:legal_flow/features/office/ui/finance_view_model.dart';
import 'package:legal_flow/features/office/ui/office_view_model.dart';
import 'package:legal_flow/pages/office/office_widget.dart';

import '../features/office/agenda_view_model_test.dart' show FakeAgendaRepository;
import '../features/office/crm_test.dart' show FakeCrmRepository, talk;
import '../features/office/finance_view_model_test.dart' show FakeFinanceRepository;
import '../features/office/office_view_model_test.dart' show FakeOfficeRepository;
import 'office_test_helpers.dart';

void main() {
  setUpAll(() => GoogleFonts.config.allowRuntimeFetching = false);

  late FakeOfficeRepository office;
  late FakeCrmRepository crm;

  Future<void> open(WidgetTester tester, String section,
      {Size size = const Size(1200, 1600), Brightness brightness = Brightness.dark}) async {
    tester.view.physicalSize = size;
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.reset);
    DateTime today() => DateTime(2026, 12, 15);
    office = FakeOfficeRepository()
      ..data = OfficeData(clients: [
        Client(
            id: 1,
            name: 'Ana Lead',
            phone: '(11) 98888-7777',
            stage: CrmStage.lead,
            nextContactOn: DateTime(2026, 12, 10)),
        const Client(id: 2, name: 'Bruno Cliente'),
      ], cases: [
        LegalCase(id: 10, clientId: 2, area: 'Civil', title: 'Bruno x Banco', startedOn: DateTime(2026, 1, 5)),
      ]);
    crm = FakeCrmRepository()
      ..data = CrmData(interactions: [talk(5, 1, DateTime(2026, 12, 9))], contacts: const [
        Contact(id: 7, name: 'Carlos Perito', role: ContactRole.expert, processId: 10),
      ]);
    final officeVm = OfficeViewModel(repository: office, currentUserId: () => 'user-1', today: today);
    final agendaVm = AgendaViewModel(repository: FakeAgendaRepository(), currentUserId: () => 'user-1', today: today);
    final financeVm =
        FinanceViewModel(repository: FakeFinanceRepository(), currentUserId: () => 'user-1', today: today);
    final crmVm = CrmViewModel(repository: crm, currentUserId: () => 'user-1', today: today);
    for (final vm in <ChangeNotifier>[officeVm, agendaVm, financeVm, crmVm]) {
      addTearDown(vm.dispose);
    }
    await tester.pumpWidget(MaterialApp(
      theme: buildAppTheme(brightness),
      home: OfficeWidget(
          viewModel: officeVm, agendaViewModel: agendaVm, financeViewModel: financeVm, crmViewModel: crmVm, publicationsViewModel: emptyPublications()),
    ));
    await tester.pumpAndSettle();
    await openOfficeTab(tester, section);
  }

  testWidgets('mostra só quem está em negociação e avisa o contato atrasado', (tester) async {
    await open(tester, 'CRM');
    expect(find.text('Em negociação (1)'), findsOneWidget);
    expect(find.text('Ana Lead'), findsOneWidget);
    expect(find.text('Bruno Cliente'), findsNothing);
    expect(find.text('Contato atrasado: 10/12/2026'), findsOneWidget);
    expect(menuCount('CRM', 1), findsOneWidget);
    expect(menuCount('Clientes', 1), findsOneWidget);
  });

  testWidgets('muda a etapa pelo cartão', (tester) async {
    await open(tester, 'CRM');
    await tester.tap(find.byTooltip('Mudar a etapa de Ana Lead'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Proposta').last);
    await tester.pumpAndSettle();
    expect(office.calls, contains('updateClient:1:Ana Lead'));
  });

  testWidgets('registra conversa e confirma antes de excluir', (tester) async {
    await open(tester, 'CRM');
    await tester.tap(find.text('Conversas (1)'));
    await tester.pumpAndSettle();
    expect(find.text('Conversa 5'), findsOneWidget);

    await tester.tap(find.text('Registrar conversa'));
    await tester.pumpAndSettle();
    expect(crm.calls, isEmpty);
    await tester.enterText(find.widgetWithText(TextField, 'O que foi conversado *'), 'Pediu proposta');
    await tester.tap(find.text('Registrar conversa'));
    await tester.pumpAndSettle();
    expect(crm.calls, ['createInteraction:user-1:1:Pediu proposta']);

    await tester.tap(find.byTooltip('Excluir conversa'));
    await tester.pumpAndSettle();
    expect(crm.calls, hasLength(1));
    await tester.tap(find.text('Excluir'));
    await tester.pumpAndSettle();
    expect(crm.calls.last, 'deleteInteraction:5');
  });

  testWidgets('excluir avisa que as conversas vão junto', (tester) async {
    await open(tester, 'CRM');
    await tester.tap(find.byTooltip('Excluir Ana Lead'));
    await tester.pumpAndSettle();
    expect(find.textContaining('A conversa registrada com essa pessoa também será apagada.'), findsOneWidget);
  });

  testWidgets('contatos junta clientes e outros, e cria um novo', (tester) async {
    await open(tester, 'Contatos');
    expect(find.text('Ana Lead'), findsOneWidget);
    expect(find.text('Bruno Cliente'), findsOneWidget);
    expect(find.textContaining('Processo: Bruno x Banco'), findsOneWidget);

    await tester.tap(find.text('Perito(a)'));
    await tester.pumpAndSettle();
    expect(find.text('Bruno Cliente'), findsNothing);

    await tester.tap(find.text('Novo contato'));
    await tester.pumpAndSettle();
    await tester.enterText(find.widgetWithText(TextField, 'Nome *'), 'Dra. Elisa');
    await tester.tap(find.text('Salvar'));
    await tester.pumpAndSettle();
    expect(crm.calls, ['createContact:user-1:Dra. Elisa:lawyer']);
  });

  for (final brightness in Brightness.values) {
    testWidgets('cabe no celular (${brightness.name})', (tester) async {
      await open(tester, 'CRM', size: const Size(375, 812), brightness: brightness);
      expect(tester.takeException(), isNull);
      await tester.tap(find.text('Conversas (1)'));
      await tester.pumpAndSettle();
      expect(tester.takeException(), isNull);
      await tester.tap(find.text('Fechar'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Novo atendimento'));
      await tester.pumpAndSettle();
      expect(tester.takeException(), isNull);
      await tester.tap(find.text('Cancelar'));
      await tester.pumpAndSettle();
      await openOfficeTab(tester, 'Contatos');
      expect(tester.takeException(), isNull);
      await tester.tap(find.text('Novo contato'));
      await tester.pumpAndSettle();
      expect(tester.takeException(), isNull);
    });
  }
}
