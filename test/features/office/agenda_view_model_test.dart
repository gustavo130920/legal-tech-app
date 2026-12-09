import 'dart:async';

import 'package:flutter_test/flutter_test.dart';
import 'package:legal_flow/features/office/data/agenda_repository.dart';
import 'package:legal_flow/features/office/domain/agenda.dart';
import 'package:legal_flow/features/office/ui/agenda_view_model.dart';

import 'agenda_test.dart' show agendaItem;

class FakeAgendaRepository implements AgendaRepository {
  List<AgendaItem> items = const [];
  Completer<List<AgendaItem>>? pendingLoad;
  final calls = <String>[];
  bool failNext = false;

  void _maybeFail() {
    if (failNext) {
      failNext = false;
      throw Exception('falha');
    }
  }

  @override
  Future<List<AgendaItem>> load({required String userId}) async {
    calls.add('load:$userId');
    _maybeFail();
    final pending = pendingLoad;
    if (pending != null) return pending.future;
    return items;
  }

  @override
  Future<void> create({required String userId, required AgendaItemInput input}) async {
    _maybeFail();
    calls.add('create:$userId:${input.kind.code}:${input.title}');
  }

  @override
  Future<void> update({required int id, required AgendaItemInput input}) async {
    _maybeFail();
    calls.add('update:$id:${input.title}');
  }

  @override
  Future<void> setDone({required int id, required bool done}) async {
    _maybeFail();
    calls.add('setDone:$id:$done');
  }

  @override
  Future<void> delete(int id) async {
    _maybeFail();
    calls.add('delete:$id');
  }
}

void main() {
  late FakeAgendaRepository repository;
  String? userId;
  late AgendaViewModel vm;

  setUp(() {
    repository = FakeAgendaRepository()
      ..items = [
        agendaItem(1, due: DateTime(2026, 12, 7), processId: 10),
        agendaItem(2, due: DateTime(2026, 12, 9), kind: AgendaKind.appointment, time: '14:00'),
        agendaItem(3, due: DateTime(2026, 12, 12), processId: 10),
        agendaItem(4, kind: AgendaKind.task),
        agendaItem(5, due: DateTime(2026, 12, 9), done: true),
      ];
    userId = 'user-1';
    vm = AgendaViewModel(
      repository: repository,
      currentUserId: () => userId,
      today: () => DateTime(2026, 12, 9, 15, 30),
    );
  });

  List<String> writes() => repository.calls.where((call) => !call.startsWith('load')).toList();

  test('carrega e conta atrasados, hoje e próximos dias', () async {
    expect(await vm.load(), isTrue);
    expect(vm.overdueCount, 1);
    expect(vm.todayCount, 1);
    expect(vm.soonCount, 1);
    expect(vm.sections.map((s) => s.title), ['Atrasados', 'Hoje', 'Próximos 7 dias', 'Tarefas sem data']);
  });

  test('não carrega sem sessão e descarta resposta de outra conta', () async {
    userId = null;
    expect(await vm.load(), isFalse);
    expect(repository.calls, isEmpty);

    userId = 'user-1';
    repository.pendingLoad = Completer();
    final loading = vm.load();
    userId = 'user-2';
    repository.pendingLoad!.complete(repository.items);
    expect(await loading, isFalse);
    expect(vm.items, isEmpty);
  });

  test('filtra por processo', () async {
    await vm.load();
    vm.setProcessFilter(10);
    expect(vm.sections.expand((s) => s.items).map((i) => i.id), [1, 3]);
    expect(vm.todayCount, 0);
  });

  test('o calendário mostra os itens do dia e a pior situação', () async {
    await vm.load();
    expect(vm.selectedDay, DateTime(2026, 12, 9));
    expect(vm.itemsOn(DateTime(2026, 12, 9)).map((i) => i.id), [2]);
    vm.setShowDone(true);
    expect(vm.itemsOn(DateTime(2026, 12, 9)).map((i) => i.id), [5, 2]);
    expect(vm.statusOn(DateTime(2026, 12, 7)), DueStatus.overdue);
    expect(vm.statusOn(DateTime(2026, 12, 8)), isNull);
  });

  test('troca de mês e volta para hoje', () {
    vm.changeMonth(1);
    expect(vm.month, DateTime(2027, 1));
    vm.selectDay(DateTime(2027, 2, 3));
    expect(vm.month, DateTime(2027, 2));
    vm.goToToday();
    expect(vm.selectedDay, DateTime(2026, 12, 9));
    expect(vm.month, DateTime(2026, 12));
  });

  test('cria, edita e exclui gravando no repositório', () async {
    await vm.load();
    await vm.save(const AgendaItemInput(kind: AgendaKind.task, title: 'Ligar'));
    await vm.save(const AgendaItemInput(kind: AgendaKind.deadline, title: 'Recurso'), id: 3);
    await vm.delete(4);
    expect(writes(), ['create:user-1:task:Ligar', 'update:3:Recurso', 'delete:4']);
    expect(vm.isSaving, isFalse);
  });

  test('marcar como feito muda a tela na hora', () async {
    await vm.load();
    final toggling = vm.toggleDone(1);
    expect(vm.overdueCount, 0);
    await toggling;
    expect(writes(), ['setDone:1:true']);
  });

  test('volta ao que está salvo quando marcar como feito falha', () async {
    await vm.load();
    repository.failNext = true;
    await expectLater(vm.toggleDone(1), throwsException);
    expect(vm.overdueCount, 1);
  });

  test('sem sessão não grava', () async {
    userId = null;
    await expectLater(vm.save(const AgendaItemInput(kind: AgendaKind.task, title: 'X')), throwsStateError);
  });
}
