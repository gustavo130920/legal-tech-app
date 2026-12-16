import 'dart:async';

import 'package:flutter_test/flutter_test.dart';
import 'package:legal_flow/features/office/data/publications_repository.dart';
import 'package:legal_flow/features/office/domain/office_models.dart';
import 'package:legal_flow/features/office/domain/publications.dart';
import 'package:legal_flow/features/office/ui/publications_view_model.dart';

class FakePublicationsRepository implements PublicationsRepository {
  /// Resposta por forma da OAB; cada item da lista é uma página.
  Map<String, List<PublicationPage>> pages = {};
  final calls = <(String, int)>[];
  Object? error;
  Completer<void>? gate;

  @override
  Future<PublicationPage> fetch(PublicationSearch search, {required String spelling, required int page}) async {
    calls.add((spelling, page));
    await gate?.future;
    if (error != null) throw error!;
    final available = pages[spelling] ?? const [];
    return page <= available.length ? available[page - 1] : const PublicationPage(items: [], total: 0);
  }
}

class FakeOabStore implements OabStore {
  final saved = <String, OabRegistration>{};

  @override
  Future<OabRegistration?> read(String userId) async => saved[userId];

  @override
  Future<void> write(String userId, OabRegistration oab) async => saved[userId] = oab;
}

Publication publication(int id, {DateTime? on, String number = ''}) =>
    Publication(id: id, kind: 'Intimação', text: 'Texto $id', availableOn: on, processNumber: number);

PublicationPage page(List<Publication> items, {int? total}) =>
    PublicationPage(items: items, total: total ?? items.length);

void main() {
  late FakePublicationsRepository repository;
  late FakeOabStore store;
  late PublicationsViewModel vm;

  PublicationsViewModel create() => PublicationsViewModel(
        repository: repository,
        store: store,
        currentUserId: () => 'user-1',
        today: () => DateTime(2026, 12, 3, 22),
      );

  setUp(() {
    repository = FakePublicationsRepository();
    store = FakeOabStore();
    vm = create();
    addTearDown(vm.dispose);
  });

  void fill([String oab = '123456']) {
    vm.oabText = oab;
    vm.setState('SP');
  }

  test('começa nos últimos 7 dias e não busca sozinho', () {
    expect((vm.fromText, vm.toText), ('26/11/2026', '03/12/2026'));
    expect(vm.isLastDays(7), isTrue);
    vm.setLastDays(0);
    expect(vm.fromText, '03/12/2026');
    expect(repository.calls, isEmpty);
  });

  test('com erro no formulário não consulta o CNJ', () async {
    await vm.submit();
    expect(vm.errors.keys, containsAll(['oab', 'state']));
    expect(repository.calls, isEmpty);
    expect(vm.search, isNull);
  });

  test('junta as quatro formas da OAB, sem repetir e com a mais nova em cima', () async {
    final first = publication(1, on: DateTime(2026, 12, 1));
    repository.pages = {
      '123456': [
        page([first])
      ],
      '123456N': [
        page([first, publication(2, on: DateTime(2026, 12, 2))])
      ],
      '123456-D': [
        page([publication(3)])
      ],
    };
    fill();
    await vm.submit();
    expect(repository.calls, [('123456', 1), ('123456N', 1), ('123456O', 1), ('123456-D', 1)]);
    expect(vm.items.map((item) => item.id), [2, 1, 3]);
    expect(vm.hasMore, isFalse);
    expect(store.saved['user-1'].toString(), '123456/SP');
  });

  test('carregar mais pede só a forma que ainda tem páginas', () async {
    repository.pages = {
      '123456N': [
        page([publication(1)], total: 2),
        page([publication(2)], total: 2),
      ],
    };
    fill();
    await vm.submit();
    expect(vm.hasMore, isTrue);
    repository.calls.clear();
    await vm.loadMore();
    expect(repository.calls, [('123456N', 2)]);
    expect(vm.items, hasLength(2));
    expect(vm.hasMore, isFalse);
  });

  test('falha aparece como falha, e tentar de novo não pula página', () async {
    repository.pages = {
      '123456': [
        page([publication(1)], total: 2),
        page([publication(2)], total: 2),
      ],
    };
    fill();
    repository.error = const PublicationsException('Espere 1 minuto.');
    await vm.submit();
    expect(vm.failure, 'Espere 1 minuto.');
    expect(vm.items, isEmpty);
    expect(store.saved, isEmpty);

    repository.error = null;
    await vm.retry();
    expect(vm.failure, isNull);
    expect(vm.items, hasLength(1));

    repository.error = StateError('x');
    await vm.loadMore();
    expect(vm.failure, 'Não foi possível buscar agora. Tente de novo.');
    expect(vm.items, hasLength(1));
    repository.error = null;
    await vm.retry();
    expect(vm.items, hasLength(2));
  });

  test('resposta de uma busca antiga é descartada', () async {
    repository.pages = {
      '111': [
        page([publication(1)])
      ],
      '222': [
        page([publication(2)])
      ],
    };
    fill('111');
    final slow = repository.gate = Completer<void>();
    final first = vm.submit();
    repository.gate = null;
    fill('222');
    await vm.submit();
    slow.complete();
    await first;
    expect(vm.items.single.id, 2);
    expect(vm.search!.oab.number, '222');
    expect(vm.isLoading, isFalse);
    expect(store.saved['user-1']!.number, '222');
  });

  test('avisa quando o CNJ corta o resultado', () async {
    repository.pages = {
      '123456': [
        page([publication(1)], total: 10000)
      ],
    };
    fill();
    await vm.submit();
    expect(vm.isTruncated, isTrue);
  });

  test('filtra as publicações dos processos cadastrados', () async {
    const number = '0000001-58.2026.8.26.0100';
    repository.pages = {
      '123456': [
        page([publication(1, number: number), publication(2)])
      ],
    };
    fill();
    await vm.submit();
    final cases = [
      LegalCase(id: 9, area: 'Civil', title: 'Caso', startedOn: DateTime(2026), cnjNumber: number),
    ];
    expect(vm.visible(cases), hasLength(2));
    vm.setOnlyMyCases(true);
    expect(vm.visible(cases).single.id, 1);
  });

  test('lembra a OAB só da conta atual e não apaga o que foi digitado', () async {
    store.saved['user-2'] = const OabRegistration(number: '222', state: 'RJ');
    await vm.restoreOab();
    expect(vm.oabText, isEmpty);

    store.saved['user-1'] = const OabRegistration(number: '1234', letter: 'A', state: 'MG');
    final typing = create();
    addTearDown(typing.dispose);
    final restoring = typing.restoreOab();
    typing.oabText = '999';
    await restoring;
    expect(typing.oabText, '999');

    final clean = create();
    addTearDown(clean.dispose);
    await clean.restoreOab();
    expect((clean.oabText, clean.state), ('1234-A', 'MG'));
  });

  test('sair da tela no meio da busca não dá erro', () async {
    final other = create()
      ..oabText = '1'
      ..state = 'SP';
    final gate = repository.gate = Completer<void>();
    final pending = other.submit();
    other.dispose();
    gate.complete();
    await pending;
  });
}
