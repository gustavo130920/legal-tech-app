import 'package:flutter_test/flutter_test.dart';
import 'package:legal_flow/features/office/data/finance_repository.dart';
import 'package:legal_flow/features/office/domain/finance.dart';
import 'package:legal_flow/features/office/domain/office_models.dart';

FinanceEntry financeEntry(
  int id, {
  FinanceCategory category = FinanceCategory.fees,
  int cents = 100000,
  DateTime? date,
  int? processId,
  int? clientId,
  String? description,
}) =>
    FinanceEntry(
      id: id,
      category: category,
      amountCents: cents,
      date: date ?? DateTime(2026, 12, 5),
      description: description ?? 'Lançamento $id',
      processId: processId,
      clientId: clientId,
    );

const maria = Client(id: 1, name: 'Maria Souza');
const joao = Client(id: 2, name: 'João Lima');

final casoMaria = LegalCase(
  id: 10,
  clientId: 1,
  area: 'Trabalhista',
  title: 'Maria x Empresa Alfa',
  startedOn: DateTime(2026, 1, 5),
  caseValueCents: 5000000,
  successFeePercent: 30,
);
final casoJoao = LegalCase(id: 20, clientId: 2, area: 'Cível', title: 'João x Banco', startedOn: DateTime(2026, 3, 1));
final casoSemCliente = LegalCase(id: 30, area: 'Cível', title: 'Inventário', startedOn: DateTime(2026, 2, 1));

void main() {
  group('tipos e categorias', () {
    test('cada categoria pertence a um tipo', () {
      expect(FinanceCategory.of(FinanceKind.income),
          [FinanceCategory.fees, FinanceCategory.lossFees, FinanceCategory.reimbursement, FinanceCategory.otherIncome]);
      expect(FinanceCategory.of(FinanceKind.expense), hasLength(5));
      expect(FinanceCategory.fromCode('court_costs'), FinanceCategory.courtCosts);
      expect(FinanceCategory.defaultOf(FinanceKind.expense), FinanceCategory.courtCosts);
    });

    test('despesa tem valor com sinal negativo', () {
      expect(financeEntry(1).signedCents, 100000);
      expect(financeEntry(1, category: FinanceCategory.travel).signedCents, -100000);
    });
  });

  group('totais e períodos', () {
    final entries = [
      financeEntry(1, cents: 300000, date: DateTime(2026, 12, 1)),
      financeEntry(2, category: FinanceCategory.courtCosts, cents: 45050, date: DateTime(2026, 12, 31)),
      financeEntry(3, cents: 100000, date: DateTime(2026, 11, 30)),
      financeEntry(4, category: FinanceCategory.office, cents: 20000, date: DateTime(2027, 1, 1)),
    ];

    test('soma recebido, despesas e saldo', () {
      final totals = FinanceTotals.of(entries);
      expect(totals.incomeCents, 400000);
      expect(totals.expenseCents, 65050);
      expect(totals.balanceCents, 334950);
      expect(FinanceTotals.of(const []).isEmpty, isTrue);
    });

    test('o mês inclui o primeiro e o último dia', () {
      const december = FinancePeriod.month(2026, 12);
      expect(entriesIn(entries, december).map((e) => e.id), [1, 2]);
      expect(december.label, 'Dezembro de 2026');
      expect(december.shift(1), const FinancePeriod.month(2027, 1));
      expect(december.shift(-12), const FinancePeriod.month(2025, 12));
    });

    test('o ano junta os doze meses', () {
      const year = FinancePeriod.year(2026);
      expect(entriesIn(entries, year).map((e) => e.id), [1, 2, 3]);
      expect(year.label, 'Ano de 2026');
      expect(year.shift(1), const FinancePeriod.year(2027));
      expect(const FinancePeriod.month(2026, 4).asYear(), year);
      expect(year.asMonth(DateTime(2026, 12, 9)), const FinancePeriod.month(2026, 12));
      expect(const FinancePeriod.year(2025).asMonth(DateTime(2026, 12, 9)), const FinancePeriod.month(2025, 1));
    });

    test('mês a mês para o dashboard, com meses vazios zerados', () {
      final series = monthlyTotals(entries, lastMonth: DateTime(2027, 1, 15), count: 3);
      expect(series.map((m) => m.month), [DateTime(2026, 11), DateTime(2026, 12), DateTime(2027, 1)]);
      expect(series.map((m) => m.totals.balanceCents), [100000, 254950, -20000]);

      final empty = monthlyTotals(const [], lastMonth: DateTime(2026, 3), count: 2);
      expect(empty.every((m) => m.totals.isEmpty), isTrue);
    });

    test('soma por categoria, da maior para a menor', () {
      final byCategory = totalsByCategory(entries);
      expect(byCategory.first.key, FinanceCategory.fees);
      expect(byCategory.first.value, 400000);
      expect(byCategory.map((e) => e.key), contains(FinanceCategory.courtCosts));
    });
  });

  group('por processo e por cliente', () {
    final cases = [casoMaria, casoJoao, casoSemCliente];
    final entries = [
      financeEntry(1, cents: 500000, processId: 10),
      financeEntry(2, category: FinanceCategory.reimbursement, cents: 30000, processId: 10),
      financeEntry(3, category: FinanceCategory.courtCosts, cents: 30000, processId: 10),
      financeEntry(4, category: FinanceCategory.travel, cents: 8000, processId: 20),
      // Recebimento ligado só ao cliente, sem processo.
      financeEntry(5, cents: 70000, clientId: 2),
      financeEntry(6, category: FinanceCategory.office, cents: 99000),
    ];

    test('processo: recebido x gasto x honorário esperado', () {
      final summaries = summarizeByCase(entries, cases);
      expect(summaries.map((s) => s.legalCase.id), [10, 20]);

      final maria = summaries.first;
      expect(maria.receivedCents, 530000);
      expect(maria.spentCents, 30000);
      expect(maria.balanceCents, 500000);
      expect(maria.expectedFeeCents, 1500000);
      // Reembolso não conta como honorário recebido.
      expect(maria.feeRemainingCents, 1000000);

      expect(summaries[1].feeRemainingCents, isNull);
    });

    test('falta receber nunca fica negativo', () {
      final paid = summarizeByCase([financeEntry(1, cents: 2000000, processId: 10)], [casoMaria]);
      expect(paid.single.feeRemainingCents, 0);
    });

    test('processo com honorário esperado aparece mesmo sem lançamento', () {
      expect(summarizeByCase(const [], cases).map((s) => s.legalCase.id), [10]);
    });

    test('cliente soma os lançamentos dos processos dele e os ligados direto', () {
      final summaries = summarizeByClient(entries, cases, const [maria, joao]);
      expect(summaries.map((s) => s.client.id), [1, 2]);
      expect(summaries[0].totals.incomeCents, 530000);
      expect(summaries[0].expectedFeeCents, 1500000);
      expect(summaries[1].totals.incomeCents, 70000);
      expect(summaries[1].totals.expenseCents, 8000);
      expect(summaries[1].expectedFeeCents, isNull);
    });

    test('filtros por tipo, processo e cliente', () {
      final byId = {for (final item in cases) item.id: item};
      List<int> ids(FinanceFilter filter) =>
          entries.where((entry) => filter.matches(entry, byId)).map((entry) => entry.id).toList();

      expect(ids(const FinanceFilter()), [1, 2, 3, 4, 5, 6]);
      expect(ids(const FinanceFilter(kind: FinanceKind.expense)), [3, 4, 6]);
      expect(ids(const FinanceFilter(processId: 10)), [1, 2, 3]);
      expect(ids(const FinanceFilter(clientId: 2)), [4, 5]);
      expect(ids(const FinanceFilter(kind: FinanceKind.income, clientId: 2)), [5]);
    });

    test('ordena do mais recente para o mais antigo', () {
      final sorted = sortFinance([
        financeEntry(1, date: DateTime(2026, 12, 1)),
        financeEntry(2, date: DateTime(2026, 12, 3)),
        financeEntry(3, date: DateTime(2026, 12, 3)),
      ]);
      expect(sorted.map((e) => e.id), [3, 2, 1]);
    });
  });

  group('formulário', () {
    test('lê valor, data e descrição', () {
      final result = parseFinanceForm(
        category: FinanceCategory.fees,
        amount: 'R\$ 1.500,50',
        date: '05/12/2026',
        description: '  Honorários - parcela 1  ',
        processId: 10,
        clientId: 1,
        cases: [casoMaria],
      );
      expect(result.isValid, isTrue);
      expect(result.value!.amountCents, 150050);
      expect(result.value!.date, DateTime(2026, 12, 5));
      expect(result.value!.description, 'Honorários - parcela 1');
      expect(result.value!.kind, FinanceKind.income);
      expect(result.value!.notes, isNull);
    });

    test('aponta os erros de cada campo', () {
      final result = parseFinanceForm(category: FinanceCategory.fees, amount: '', date: '', description: ' ');
      expect(result.errors, {
        'amount': 'Informe o valor.',
        'date': 'Informe a data.',
        'description': 'Descreva o lançamento.',
      });

      final invalid = parseFinanceForm(category: FinanceCategory.fees, amount: 'abc', date: '31/02/2026', description: 'x');
      expect(invalid.errors['amount'], 'Valor inválido. Ex: 1.500,00');
      expect(invalid.errors['date'], 'Use o formato dd/mm/aaaa.');

      expect(parseFinanceForm(category: FinanceCategory.fees, amount: '0,00', date: '01/12/2026', description: 'x')
          .errors['amount'], 'O valor precisa ser maior que zero.');
      expect(parseFinanceForm(category: FinanceCategory.fees, amount: '-10', date: '01/12/2026', description: 'x')
          .errors['amount'], 'Valor inválido. Ex: 1.500,00');
    });

    test('não aceita cliente diferente do cliente do processo', () {
      final result = parseFinanceForm(
        category: FinanceCategory.fees,
        amount: '100',
        date: '01/12/2026',
        description: 'x',
        processId: 10,
        clientId: 2,
        cases: [casoMaria],
      );
      expect(result.errors['client'], 'Esse processo é de outro cliente.');

      // Processo sem cliente aceita qualquer cliente.
      expect(
        parseFinanceForm(
          category: FinanceCategory.fees,
          amount: '100',
          date: '01/12/2026',
          description: 'x',
          processId: 30,
          clientId: 2,
          cases: [casoSemCliente],
        ).isValid,
        isTrue,
      );
    });
  });

  group('conversão com o banco', () {
    test('lê o numeric sem erro de arredondamento', () {
      expect(amountToCents(1500.5), 150050);
      expect(amountToCents('1500.50'), 150050);
      expect(amountToCents(1500), 150000);
      expect(amountToCents(0.1), 10);
      expect(amountToCents(999999999999.99), 99999999999999);
      expect(centsToAmount(150005), '1500.05');
      expect(centsToAmount(7), '0.07');
    });

    test('monta a linha com tipo, categoria e data ISO', () {
      final row = financeEntryToRow(FinanceEntryInput(
        category: FinanceCategory.expert,
        amountCents: 120000,
        date: DateTime(2026, 3, 9),
        description: 'Perito',
        processId: 10,
      ));
      expect(row['kind'], 'expense');
      expect(row['category'], 'expert');
      expect(row['amount'], '1200.00');
      expect(row['occurred_on'], '2026-03-09');
      expect(row['client_id'], isNull);

      final entry = financeEntryFromRow({
        'id': 7,
        'kind': 'expense',
        'category': 'expert',
        'amount': 1200,
        'occurred_on': '2026-03-09',
        'description': 'Perito',
        'process_id': 10,
        'client_id': null,
        'notes': null,
      });
      expect(entry.amountCents, 120000);
      expect(entry.kind, FinanceKind.expense);
      expect(entry.date, DateTime(2026, 3, 9));
    });
  });
}
