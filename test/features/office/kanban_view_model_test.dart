import 'package:flutter_test/flutter_test.dart';
import 'package:legal_flow/features/office/domain/office_models.dart';
import 'package:legal_flow/features/office/ui/office_view_model.dart';

import 'kanban_test.dart' show card, aIniciar, andamento, recurso;
import 'office_view_model_test.dart' show FakeOfficeRepository;

void main() {
  late FakeOfficeRepository repository;
  late OfficeViewModel vm;

  setUp(() {
    repository = FakeOfficeRepository();
    vm = OfficeViewModel(repository: repository, currentUserId: () => 'user-1');
  });

  List<String> writes() => repository.calls.where((call) => !call.startsWith('load')).toList();

  test('oferece as colunas sugeridas só para quem não tem nenhuma', () async {
    await vm.load();
    expect(await vm.createSuggestedColumns(), isTrue);
    expect(writes(), ['createColumns:user-1:A iniciar|Em andamento|Aguardando decisão|Recurso|Finalizado@0']);

    repository.data = const OfficeData(clients: [], cases: [], columns: [aIniciar]);
    await vm.load();
    expect(await vm.createSuggestedColumns(), isFalse);
    expect(writes(), hasLength(1));
  });

  test('cria coluna no fim e recusa nome repetido sem ir ao banco', () async {
    repository.data = const OfficeData(clients: [], cases: [], columns: [aIniciar, andamento]);
    await vm.load();

    expect(await vm.addColumn('a iniciar'), 'Já existe uma coluna com esse nome.');
    expect(await vm.addColumn('  Perícia  '), isNull);
    expect(await vm.renameColumn(1, 'Em andamento'), 'Já existe uma coluna com esse nome.');
    expect(await vm.renameColumn(1, 'Novos'), isNull);
    expect(writes(), ['createColumns:user-1:Perícia@2', 'renameColumn:1:Novos']);
  });

  test('reordena colunas', () async {
    repository.data = const OfficeData(clients: [], cases: [], columns: [aIniciar, andamento, recurso]);
    await vm.load();
    await vm.moveColumn(1, 1);
    await vm.moveColumn(1, 0);
    expect(writes(), ['saveColumns:2#0,1#1']);
  });

  test('ao excluir coluna, move os cartões antes de apagar', () async {
    repository.data = OfficeData(clients: const [], cases: [
      card(1, column: 1, position: 0),
      card(2, column: 1, position: 1),
      card(3, column: 2, position: 0),
    ], columns: const [aIniciar, andamento]);
    await vm.load();

    expect(vm.cardCountOf(1), 2);
    await vm.deleteColumn(1, moveCardsTo: 2);
    expect(writes(), ['saveCards:1>2#1,2>2#2', 'deleteColumn:1']);
  });

  test('excluir coluna vazia não mexe em cartões', () async {
    repository.data = const OfficeData(clients: [], cases: [], columns: [aIniciar]);
    await vm.load();
    await vm.deleteColumn(1);
    expect(writes(), ['deleteColumn:1']);
  });

  test('mostra o cartão no lugar novo antes de terminar de gravar', () async {
    repository.data = OfficeData(clients: const [], cases: [card(1)], columns: const [aIniciar]);
    await vm.load();

    final moving = vm.moveCard(1, toColumnId: 1);
    expect(vm.kanbanLanes[1].cases.map((item) => item.id), [1]);
    await moving;
    expect(writes(), ['saveCards:1>1#0']);
  });

  test('volta ao que está salvo quando a gravação falha', () async {
    repository.data = OfficeData(clients: const [], cases: [card(1)], columns: const [aIniciar]);
    await vm.load();

    repository.failNext = true;
    await expectLater(vm.moveCard(1, toColumnId: 1), throwsException);
    expect(vm.kanbanLanes.first.cases.map((item) => item.id), [1]);
  });

  test('o filtro por área vale para o quadro, e subir pula cartões escondidos', () async {
    repository.data = OfficeData(clients: const [], cases: [
      card(1, column: 1, position: 0, area: 'Trabalhista'),
      card(2, column: 1, position: 1, area: 'Civil'),
      card(3, column: 1, position: 2, area: 'Trabalhista'),
    ], columns: const [aIniciar]);
    await vm.load();

    vm.setAreaFilter('Trabalhista');
    expect(vm.kanbanLanes[1].cases.map((item) => item.id), [1, 3]);
    expect(vm.cardCountOf(1), 3);

    await vm.stepCard(3, -1);
    expect(writes(), ['saveCards:3>1#0,1>1#1,2>1#2']);
  });

  test('descer com filtro passa o cartão para depois do vizinho visível', () async {
    repository.data = OfficeData(clients: const [], cases: [
      card(1, column: 1, position: 0, area: 'Trabalhista'),
      card(2, column: 1, position: 1, area: 'Civil'),
      card(3, column: 1, position: 2, area: 'Trabalhista'),
      card(4, column: 1, position: 3, area: 'Civil'),
    ], columns: const [aIniciar]);
    await vm.load();

    vm.setAreaFilter('Trabalhista');
    final stepping = vm.stepCard(1, 1);
    expect(vm.kanbanLanes[1].cases.map((item) => item.id), [3, 1]);
    await stepping;
    expect(writes(), ['saveCards:2>1#0,3>1#1,1>1#2']);

    // O fake não guarda a mudança: o quadro volta a [1, 3] e o 3 já é o último.
    await vm.stepCard(3, 1);
    expect(writes(), hasLength(1));
  });
}
