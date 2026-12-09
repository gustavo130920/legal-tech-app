import 'dart:async';

import 'package:flutter_test/flutter_test.dart';
import 'package:legal_flow/features/office/data/finance_repository.dart';
import 'package:legal_flow/features/office/domain/finance.dart';
import 'package:legal_flow/features/office/ui/finance_view_model.dart';

import 'finance_test.dart' show financeEntry, casoMaria, casoJoao, maria, joao;

class FakeFinanceRepository implements FinanceRepository {
  List<FinanceEntry> entries = const [];
  Completer<List<FinanceEntry>>? pendingLoad;
  final calls = <String>[];
  bool failNext = false;

  void _maybeFail() {
    if (failNext) {
      failNext = false;
      throw Exception('falha');
    }
  }

  @override
  Future<List<FinanceEntry>> load({required String userId}) async {
    calls.add('load:$userId');
    _maybeFail();
    final pending = pendingLoad;
    if (pending != null) return pending.future;
    return entries;
  }

  @override
  Future<void> create({required String userId, required FinanceEntryInput input}) async {
    _maybeFail();
    calls.add('create:$userId:${input.category.code}:${input.amountCents}:${input.description}');
  }

  @override
  Future<void> update({required int id, required FinanceEntryInput input}) async {
    _maybeFail();
    calls.add('update:$id:${input.amountCents}');
  }

  @override
  Future<void> delete(int id) async {
    _maybeFail();
    calls.add('delete:$id');
  }
}

void main() {
  late FakeFinanceRepository repository;
  String? userId;
  late FinanceViewModel vm;
  final cases = [casoMaria, casoJoao];

  setUp(() {
    repository = FakeFinanceRepository()
      ..entries = [
        financeEntry(1, cents: 300000, date: DateTime(2026, 12, 2), processId: 10),
        financeEntry(2, category: FinanceCategory.courtCosts, cents: 50000, date: DateTime(2026, 12, 8), processId: 10),
        financeEntry(3, cents: 70000, date: DateTime(2026, 11, 20), clientId: 2),
        financeEntry(4, category: FinanceCategory.office, cents: 15000, date: DateTime(2026, 12, 9)),
      ];
    userId = 'user-1';
    vm = FinanceViewModel(
      repository: repository,
      currentUserId: () => userId,
      today: () => DateTime(2026, 12, 9, 15, 30),
    );
  });

  List<String> writes() => repository.calls.where((call) => !call.startsWith('load')).toList();

  test('começa no mês atual e resume recebido, despesas e saldo', () async {
    await vm.load();

    expect(vm.period, const FinancePeriod.month(2026, 12));
    expect(vm.isCurrentPeriod, isTrue);
    expect(vm.visibleEntries(cases).map((e) => e.id), [4, 2, 1]);
    final totals = vm.periodTotals(cases);
    expect(totals.incomeCents, 300000);
    expect(totals.expenseCents, 65000);
    expect(totals.balanceCents, 235000);
  });

  test('troca de mês, vê o ano todo e volta ao mês atual', () async {
    await vm.load();

    vm.shiftPeriod(-1);
    expect(vm.period.label, 'Novembro de 2026');
    expect(vm.isCurrentPeriod, isFalse);
    expect(vm.periodTotals(cases).incomeCents, 70000);

    vm.setYearly(true);
    expect(vm.period, const FinancePeriod.year(2026));
    expect(vm.periodTotals(cases).incomeCents, 370000);

    vm.setPeriod(const FinancePeriod.month(2025, 6));
    expect(vm.visibleEntries(cases), isEmpty);

    vm.goToCurrentMonth();
    expect(vm.period, const FinancePeriod.month(2026, 12));
  });

  test('filtros por tipo, processo e cliente mudam lista e totais', () async {
    await vm.load();

    vm.setKindFilter(FinanceKind.expense);
    expect(vm.visibleEntries(cases).map((e) => e.id), [4, 2]);
    expect(vm.periodTotals(cases).incomeCents, 0);

    vm.setProcessFilter(10);
    expect(vm.visibleEntries(cases).map((e) => e.id), [2]);
    expect(vm.filter.kind, FinanceKind.expense);

    vm.clearFilters();
    vm.setClientFilter(1);
    // Cliente 1 é dono do processo 10.
    expect(vm.visibleEntries(cases).map((e) => e.id), [2, 1]);
    expect(vm.caseSummaries(cases).map((s) => s.legalCase.id), [10]);
    expect(vm.clientSummaries(cases, const [maria, joao]).map((s) => s.client.id), [1]);
  });

  test('resumos por processo e por cliente valem para todo o período', () async {
    await vm.load();
    vm.setPeriod(const FinancePeriod.month(2025, 1));

    final byCase = vm.caseSummaries(cases);
    expect(byCase.single.legalCase.id, 10);
    expect(byCase.single.feeRemainingCents, 1200000);

    final byClient = vm.clientSummaries(cases, const [maria, joao]);
    expect(byClient.map((s) => s.totals.incomeCents), [300000, 70000]);
  });

  test('últimos meses para o dashboard', () async {
    await vm.load();
    final months = vm.lastMonths(count: 2);
    expect(months.map((m) => m.month), [DateTime(2026, 11), DateTime(2026, 12)]);
    expect(months.map((m) => m.totals.balanceCents), [70000, 235000]);
  });

  test('salvar, editar e excluir gravam e recarregam', () async {
    await vm.load();
    final input = FinanceEntryInput(
      category: FinanceCategory.fees,
      amountCents: 150000,
      date: DateTime(2026, 12, 9),
      description: 'Parcela 2',
    );

    await vm.save(input);
    await vm.save(input, id: 1);
    await vm.delete(4);

    expect(writes(), ['create:user-1:fees:150000:Parcela 2', 'update:1:150000', 'delete:4']);
    expect(repository.calls.where((call) => call.startsWith('load')).length, 4);
    expect(vm.isSaving, isFalse);
  });

  test('erro ao salvar chega à tela e libera o botão', () async {
    repository.failNext = true;
    await expectLater(
      vm.save(FinanceEntryInput(
        category: FinanceCategory.fees,
        amountCents: 100,
        date: DateTime(2026, 12, 9),
        description: 'x',
      )),
      throwsException,
    );
    expect(vm.isSaving, isFalse);
  });

  test('sem sessão não carrega nem grava', () async {
    userId = null;
    expect(await vm.load(), isFalse);
    await expectLater(vm.delete(1), throwsStateError);
    expect(repository.calls, isEmpty);
  });

  test('descarta a resposta de uma conta que já saiu', () async {
    final pending = Completer<List<FinanceEntry>>();
    repository.pendingLoad = pending;
    final loading = vm.load();
    userId = 'user-2';
    pending.complete([financeEntry(99)]);

    expect(await loading, isFalse);
    expect(vm.entries, isEmpty);
  });
}
