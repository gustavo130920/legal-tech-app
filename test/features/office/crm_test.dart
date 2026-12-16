import 'dart:async';

import 'package:flutter_test/flutter_test.dart';
import 'package:legal_flow/features/office/data/crm_repository.dart';
import 'package:legal_flow/features/office/data/office_repository.dart';
import 'package:legal_flow/features/office/domain/contacts.dart';
import 'package:legal_flow/features/office/domain/crm.dart';
import 'package:legal_flow/features/office/domain/office_formats.dart';
import 'package:legal_flow/features/office/domain/office_models.dart';
import 'package:legal_flow/features/office/ui/crm_view_model.dart';
import 'package:legal_flow/features/office/ui/office_view_model.dart';

import 'office_view_model_test.dart' show FakeOfficeRepository;

class FakeCrmRepository implements CrmRepository {
  CrmData data = const CrmData();
  Completer<CrmData>? pendingLoad;
  final calls = <String>[];

  @override
  Future<CrmData> load({required String userId}) async {
    final pending = pendingLoad;
    return pending != null ? await pending.future : data;
  }

  @override
  Future<void> createInteraction({required String userId, required InteractionInput input}) async =>
      calls.add('createInteraction:$userId:${input.clientId}:${input.summary}');

  @override
  Future<void> deleteInteraction(int id) async => calls.add('deleteInteraction:$id');

  @override
  Future<void> createContact({required String userId, required ContactInput input}) async =>
      calls.add('createContact:$userId:${input.name}:${input.role.code}');

  @override
  Future<void> updateContact({required int id, required ContactInput input}) async =>
      calls.add('updateContact:$id:${input.name}');

  @override
  Future<void> deleteContact(int id) async => calls.add('deleteContact:$id');
}

Interaction talk(int id, int clientId, DateTime date) =>
    Interaction(id: id, clientId: clientId, kind: InteractionKind.call, date: date, summary: 'Conversa $id');

void main() {
  final today = DateTime(2026, 12, 15);
  final clients = [
    const Client(id: 1, name: 'Zélia', stage: CrmStage.lead),
    Client(id: 2, name: 'Bruno', stage: CrmStage.proposal, nextContactOn: DateTime(2026, 12, 20)),
    Client(id: 3, name: 'Ana', stage: CrmStage.meeting, nextContactOn: DateTime(2026, 12, 14)),
    const Client(id: 4, name: 'Carla', phone: '(11) 98888-7777'),
    Client(id: 5, name: 'Davi', stage: CrmStage.lost, nextContactOn: DateTime(2026, 1, 1)),
  ];

  group('etapas', () {
    test('em negociação mostra o contato mais antigo primeiro', () {
      expect(clientsInStage(clients, null).map((client) => client.id), [3, 2, 1]);
      expect(clientsInStage(clients, CrmStage.client).single.id, 4);
    });

    test('atraso só conta depois do dia e não cobra quem não fechou', () {
      expect(countOverdueContacts(clients, today), 1);
      expect(countOverdueContacts(clients, DateTime(2026, 12, 14)), 0);
    });

    test('mudar a etapa mantém o resto do cadastro', () {
      final input = clients[1].toInput(stage: CrmStage.client);
      expect(input.name, 'Bruno');
      expect(input.stage, CrmStage.client);
      expect(input.nextContactOn, DateTime(2026, 12, 20));
    });

    test('etapa e data vão e voltam do banco', () {
      final row = clientToRow(clients[1].toInput());
      expect(row['crm_stage'], 'proposal');
      expect(row['next_contact_on'], '2026-12-20');
      final client = clientFromRow({...row, 'id': 2});
      expect(client.stage, CrmStage.proposal);
      expect(client.nextContactOn, DateTime(2026, 12, 20));
      expect(clientFromRow({'id': 1, 'name': 'Ana'}).stage, CrmStage.client);
    });

    test('data inválida é recusada no cadastro', () {
      expect(parseClientForm(name: 'Ana', nextContactOn: '31/02/2026').errors.keys, ['nextContactOn']);
      expect(parseClientForm(name: 'Ana').value!.stage, CrmStage.client);
    });

    test('"Clientes" mostra quem fechou ou tem processo', () async {
      final vm = OfficeViewModel(
        repository: FakeOfficeRepository()
          ..data = OfficeData(clients: clients, cases: [
            LegalCase(id: 9, clientId: 1, area: 'Civil', title: 'Caso', startedOn: DateTime(2026, 1, 1)),
          ]),
        currentUserId: () => 'user-1',
      );
      addTearDown(vm.dispose);
      await vm.load();
      expect(vm.registeredClients.map((client) => client.id), [1, 4]);
      expect(vm.clients, hasLength(5));
    });
  });

  group('conversas', () {
    test('valida data e texto', () {
      FormResult<InteractionInput> parse(String date, String summary) => parseInteractionForm(
          clientId: 1, kind: InteractionKind.call, date: date, summary: summary, today: today);
      expect(parse('15/12/2026', ' Pediu proposta ').value!.summary, 'Pediu proposta');
      expect(parse('16/12/2026', 'x').errors.keys, ['date']);
      expect(parse('abc', ' ').errors.keys, ['date', 'summary']);
      expect(parse('15/12/2026', 'a' * 1001).errors.keys, ['summary']);
    });

    test('mais novas primeiro e só do cliente', () {
      final list = [talk(1, 1, DateTime(2026, 1, 1)), talk(2, 1, DateTime(2026, 2, 1)), talk(3, 2, today)];
      expect(interactionsOf(list, 1).map((item) => item.id), [2, 1]);
    });

    test('vai e volta do banco', () {
      final row = interactionToRow(
          InteractionInput(clientId: 7, kind: InteractionKind.meeting, date: DateTime(2026, 3, 5), summary: 'Oi'));
      expect(row['happened_on'], '2026-03-05');
      final item = interactionFromRow({...row, 'id': 1});
      expect((item.clientId, item.kind, item.date), (7, InteractionKind.meeting, DateTime(2026, 3, 5)));
    });
  });

  group('contatos', () {
    const perito = Contact(id: 1, name: 'Álvaro', role: ContactRole.expert, organization: 'Perícias SP');
    const vara = Contact(id: 2, name: 'Vara do Trabalho', role: ContactRole.court, phone: '(11) 3333-4444');

    List<String> names({DirectoryFilter filter = DirectoryFilter.all, ContactRole? role, String query = ''}) =>
        buildDirectory(clients: clients, contacts: const [perito, vara], filter: filter, role: role, query: query)
            .map((entry) => entry.name)
            .toList();

    test('junta clientes e contatos em ordem alfabética', () {
      expect(names(), ['Álvaro', 'Ana', 'Bruno', 'Carla', 'Davi', 'Vara do Trabalho', 'Zélia']);
    });

    test('filtra por tipo e busca por empresa e telefone', () {
      expect(names(filter: DirectoryFilter.clients), hasLength(5));
      expect(names(filter: DirectoryFilter.others, role: ContactRole.court), ['Vara do Trabalho']);
      expect(names(query: 'pericias'), ['Álvaro']);
      expect(names(query: '988887777'), ['Carla']);
    });

    test('valida o formulário', () {
      expect(parseContactForm(name: ' ', role: ContactRole.other, email: 'x').errors.keys, ['name', 'email']);
      expect(parseContactForm(name: 'A', role: ContactRole.other, phone: '1' * 41).errors.keys, ['phone']);
      final ok = parseContactForm(name: ' Ana ', role: ContactRole.witness, processId: 3).value!;
      expect((ok.name, ok.phone, ok.processId), ('Ana', null, 3));
      expect(contactToRow(ok)['role'], 'witness');
    });

    test('cada tipo do app existe no banco', () {
      expect(ContactRole.values.map((role) => role.code),
          ['lawyer', 'opposing_party', 'expert', 'witness', 'court', 'partner', 'other']);
      expect(CrmStage.values.map((stage) => stage.code), ['lead', 'meeting', 'proposal', 'client', 'lost']);
      expect(InteractionKind.values.map((kind) => kind.code), ['call', 'message', 'email', 'meeting', 'other']);
    });
  });

  test('excluir o último contato de um tipo limpa o filtro', () async {
    final repository = FakeCrmRepository()
      ..data = const CrmData(contacts: [Contact(id: 1, name: 'X', role: ContactRole.expert)]);
    final vm = CrmViewModel(repository: repository, currentUserId: () => 'user-1');
    addTearDown(vm.dispose);
    await vm.load();
    vm.setFilter(DirectoryFilter.others, role: ContactRole.expert);
    repository.data = const CrmData();
    await vm.deleteContact(1);
    expect(vm.filter, DirectoryFilter.all);
    expect(vm.role, isNull);
  });

  test('resposta de uma conta anterior é descartada', () async {
    String? user = 'user-1';
    final repository = FakeCrmRepository()..pendingLoad = Completer();
    final vm = CrmViewModel(repository: repository, currentUserId: () => user);
    addTearDown(vm.dispose);
    final loading = vm.load();
    user = 'user-2';
    repository.pendingLoad!.complete(const CrmData(contacts: [Contact(id: 1, name: 'X', role: ContactRole.other)]));
    expect(await loading, isFalse);
    expect(vm.contacts, isEmpty);
  });
}
