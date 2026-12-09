import 'dart:async';

import 'package:flutter_test/flutter_test.dart';
import 'package:legal_flow/features/office/data/office_repository.dart';
import 'package:legal_flow/features/office/domain/kanban.dart';
import 'package:legal_flow/features/office/domain/office_models.dart';
import 'package:legal_flow/features/office/ui/office_view_model.dart';

class FakeOfficeRepository implements OfficeRepository {
  OfficeData data = const OfficeData(clients: [], cases: []);
  Completer<OfficeData>? pendingLoad;
  final calls = <String>[];
  bool failNext = false;

  void _maybeFail() {
    if (failNext) {
      failNext = false;
      throw Exception('falha');
    }
  }

  @override
  Future<OfficeData> load({required String userId}) async {
    calls.add('load:$userId');
    _maybeFail();
    final pending = pendingLoad;
    if (pending != null) return pending.future;
    return data;
  }

  @override
  Future<void> createClient({required String userId, required ClientInput input}) async {
    _maybeFail();
    calls.add('createClient:$userId:${input.name}');
  }

  @override
  Future<void> updateClient({required int id, required ClientInput input}) async {
    _maybeFail();
    calls.add('updateClient:$id:${input.name}');
  }

  @override
  Future<void> deleteClient(int id) async {
    _maybeFail();
    calls.add('deleteClient:$id');
  }

  @override
  Future<void> createCase({required String userId, required LegalCaseInput input}) async {
    _maybeFail();
    calls.add('createCase:$userId:${input.title}');
  }

  @override
  Future<void> updateCase({required int id, required LegalCaseInput input}) async {
    _maybeFail();
    calls.add('updateCase:$id:${input.title}');
  }

  @override
  Future<void> deleteCase(int id) async {
    _maybeFail();
    calls.add('deleteCase:$id');
  }

  @override
  Future<void> createColumns({required String userId, required List<String> names, required int firstPosition}) async {
    _maybeFail();
    calls.add('createColumns:$userId:${names.join('|')}@$firstPosition');
  }

  @override
  Future<void> renameColumn({required int id, required String name}) async {
    _maybeFail();
    calls.add('renameColumn:$id:$name');
  }

  @override
  Future<void> saveColumnPlacements(List<ColumnPlacement> placements) async {
    _maybeFail();
    calls.add('saveColumns:${placements.map((p) => '${p.columnId}#${p.position}').join(',')}');
  }

  @override
  Future<void> deleteColumn(int id) async {
    _maybeFail();
    calls.add('deleteColumn:$id');
  }

  @override
  Future<void> saveCardPlacements(List<CardPlacement> placements) async {
    _maybeFail();
    calls.add('saveCards:${placements.map((p) => '${p.caseId}>${p.columnId}#${p.position}').join(',')}');
  }
}

const maria = Client(id: 1, name: 'Maria Souza', document: '123.456.789-09', email: 'maria@exemplo.com');
const joao = Client(id: 2, name: 'João Lima');

final trabalhista = LegalCase(
  id: 10,
  clientId: 1,
  area: 'Trabalhista',
  title: 'Maria x Empresa Alfa',
  cnjNumber: '0001234-55.2024.5.02.0001',
  startedOn: DateTime(2024, 3, 1),
);

final civilFinalizado = LegalCase(
  id: 11,
  area: 'Civil',
  title: 'Cobrança Beta',
  opposingParty: 'Construtora Ômega',
  startedOn: DateTime(2023, 1, 1),
  finishedOn: DateTime(2024, 1, 1),
);

void main() {
  late FakeOfficeRepository repository;
  String? userId;
  late OfficeViewModel vm;

  setUp(() {
    repository = FakeOfficeRepository()
      ..data = OfficeData(clients: const [maria, joao], cases: [trabalhista, civilFinalizado]);
    userId = 'user-1';
    vm = OfficeViewModel(
      repository: repository,
      currentUserId: () => userId,
      savedAreas: {'Trabalhista', 'Previdenciário'},
      today: () => DateTime(2026, 12, 9, 15, 30),
    );
  });

  test('carrega clientes e processos da conta atual', () async {
    expect(await vm.load(), isTrue);
    expect(vm.clients, hasLength(2));
    expect(vm.cases, hasLength(2));
    expect(vm.isLoading, isFalse);
    expect(repository.calls, ['load:user-1']);
    expect(vm.today, DateTime(2026, 12, 9));
  });

  test('não carrega nada sem sessão', () async {
    userId = null;
    expect(await vm.load(), isFalse);
    expect(repository.calls, isEmpty);
  });

  test('descarta resposta que chega depois de trocar de conta', () async {
    repository.pendingLoad = Completer<OfficeData>();
    final loading = vm.load();
    userId = 'outra-conta';
    repository.pendingLoad!.complete(repository.data);
    expect(await loading, isFalse);
    expect(vm.cases, isEmpty);
    expect(vm.isLoading, isFalse);
  });

  test('lista as áreas escolhidas e as que já têm processos', () async {
    await vm.load();
    expect(vm.availableAreas, ['Civil', 'Previdenciário', 'Trabalhista']);
  });

  test('filtra por área e por situação', () async {
    await vm.load();
    vm.setAreaFilter('Civil');
    expect(vm.visibleCases.map((item) => item.id), [11]);

    vm.setAreaFilter(null);
    vm.setStatusFilter(CaseStatusFilter.active);
    expect(vm.visibleCases.map((item) => item.id), [10]);

    vm.setStatusFilter(CaseStatusFilter.finished);
    expect(vm.visibleCases.map((item) => item.id), [11]);
  });

  test('busca pelo cliente, pela parte contrária e pelo número sem pontuação', () async {
    await vm.load();
    vm.setCaseQuery('maria');
    expect(vm.visibleCases.map((item) => item.id), [10]);

    vm.setCaseQuery('omega');
    expect(vm.visibleCases.map((item) => item.id), [11]);

    vm.setCaseQuery('00012345520245020001');
    expect(vm.visibleCases.map((item) => item.id), [10]);
  });

  test('busca clientes por nome, e-mail ou documento', () async {
    await vm.load();
    vm.setClientQuery('joao');
    expect(vm.visibleClients.map((client) => client.id), [2]);

    vm.setClientQuery('12345678909');
    expect(vm.visibleClients.map((client) => client.id), [1]);

    vm.setClientQuery('exemplo.com');
    expect(vm.visibleClients.map((client) => client.id), [1]);
  });

  test('conta os processos de cada cliente e acha o cliente pelo id', () async {
    await vm.load();
    expect(vm.caseCountOf(1), 1);
    expect(vm.caseCountOf(2), 0);
    expect(vm.clientById(1)?.name, 'Maria Souza');
    expect(vm.clientById(null), isNull);
    expect(vm.clientById(99), isNull);
  });

  test('não exclui cliente que ainda tem processos', () async {
    await vm.load();
    expect(await vm.deleteClient(1), isFalse);
    expect(repository.calls, isNot(contains('deleteClient:1')));
  });

  test('exclui cliente sem processos e recarrega a lista', () async {
    await vm.load();
    expect(await vm.deleteClient(2), isTrue);
    expect(repository.calls, ['load:user-1', 'deleteClient:2', 'load:user-1']);
  });

  test('cria ou atualiza conforme o id e recarrega', () async {
    await vm.load();
    await vm.saveClient(const ClientInput(name: 'Ana'));
    await vm.saveClient(const ClientInput(name: 'Ana Paula'), id: 3);
    final input = LegalCaseInput(area: 'Civil', title: 'Novo', startedOn: DateTime(2026, 1, 1));
    await vm.saveCase(input);
    await vm.saveCase(input, id: 10);
    await vm.deleteCase(11);

    expect(repository.calls.where((call) => !call.startsWith('load')), [
      'createClient:user-1:Ana',
      'updateClient:3:Ana Paula',
      'createCase:user-1:Novo',
      'updateCase:10:Novo',
      'deleteCase:11',
    ]);
    expect(vm.isSaving, isFalse);
  });

  test('libera a tela quando a gravação falha', () async {
    await vm.load();
    repository.failNext = true;
    await expectLater(vm.saveClient(const ClientInput(name: 'Ana')), throwsException);
    expect(vm.isSaving, isFalse);
  });

  test('não grava sem sessão', () async {
    userId = null;
    await expectLater(vm.saveClient(const ClientInput(name: 'Ana')), throwsStateError);
    expect(repository.calls, isEmpty);
  });

  test('avisa a tela quando algo muda', () async {
    var notifications = 0;
    vm.addListener(() => notifications++);
    vm.setCaseQuery('x');
    vm.setCaseQuery('x');
    vm.setStatusFilter(CaseStatusFilter.active);
    expect(notifications, 2);
  });

  group('conversão das linhas do banco', () {
    test('lê valores numéricos e datas do processo', () {
      final item = caseFromRow({
        'id': 5,
        'client_id': null,
        'area_name': 'Civil',
        'title': 'Caso',
        'cnj_number': null,
        'opposing_party': 'Beta',
        'court': '1ª Vara Cível',
        'case_value': 15000.5,
        'success_fee_percent': 30,
        'started_on': '2025-02-10',
        'finished_on': '2026-02-10',
        'notes': null,
        'kanban_column_id': 7,
        'kanban_position': 2,
      });
      expect(item.kanbanColumnId, 7);
      expect(item.kanbanPosition, 2);
      expect(item.caseValueCents, 1500050);
      expect(item.successFeePercent, 30.0);
      expect(item.startedOn, DateTime(2025, 2, 10));
      expect(item.finishedOn, DateTime(2026, 2, 10));
      expect(item.isFinished, isTrue);
    });

    test('grava datas no formato do banco e valor em reais', () {
      final row = caseToRow(LegalCaseInput(
        area: 'Civil',
        title: 'Caso',
        clientId: 3,
        caseValueCents: 1500050,
        successFeePercent: 12.5,
        startedOn: DateTime(2025, 2, 1),
      ));
      expect(row['started_on'], '2025-02-01');
      expect(row['finished_on'], isNull);
      expect(row['case_value'], 15000.5);
      expect(row['client_id'], 3);
      expect(row.containsKey('user_id'), isFalse);
    });

    test('lê e grava cliente', () {
      final client = clientFromRow({
        'id': 1,
        'name': 'Maria',
        'document': null,
        'email': 'm@x.com',
        'phone': null,
        'notes': null,
      });
      expect(client.email, 'm@x.com');
      expect(clientToRow(const ClientInput(name: 'Maria'))['name'], 'Maria');
    });
  });
}
