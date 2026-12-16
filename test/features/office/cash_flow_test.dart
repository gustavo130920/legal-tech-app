import 'package:flutter_test/flutter_test.dart';
import 'package:legal_flow/features/office/domain/cash_flow.dart';
import 'package:legal_flow/features/office/domain/finance.dart';

import 'finance_test.dart' show financeEntry;

void main() {
  final entries = [
    financeEntry(1, cents: 100000, date: DateTime(2025, 12, 31)),
    financeEntry(2, cents: 300000, date: DateTime(2026, 12, 2)),
    financeEntry(3, category: FinanceCategory.travel, cents: 50000, date: DateTime(2026, 12, 2)),
    financeEntry(4, category: FinanceCategory.office, cents: 400000, date: DateTime(2026, 12, 1)),
    financeEntry(5, cents: 70000, date: DateTime(2026, 11, 20)),
    financeEntry(6, cents: 999, date: DateTime(2027, 1, 1)),
  ];

  test('no mês, começa no saldo anterior e acumula dia a dia', () {
    final flow = buildCashFlow(entries, const FinancePeriod.month(2026, 12));
    expect(flow.openingCents, 170000);
    expect(flow.rows.map((row) => row.date), [DateTime(2026, 12, 1), DateTime(2026, 12, 2)]);
    expect(flow.rows.map((row) => row.balanceCents), [-230000, 20000]);
    expect(flow.rows.last.totals.incomeCents, 300000);
    expect(flow.rows.last.totals.expenseCents, 50000);
    expect(flow.closingCents, 20000);
  });

  test('no ano, junta por mês', () {
    final flow = buildCashFlow(entries, const FinancePeriod.year(2026));
    expect(flow.openingCents, 100000);
    expect(flow.rows.map((row) => row.date), [DateTime(2026, 11), DateTime(2026, 12)]);
    expect(flow.rows.map((row) => row.balanceCents), [170000, 20000]);
  });

  test('o saldo final de um mês é o saldo anterior do seguinte', () {
    const december = FinancePeriod.month(2026, 12);
    expect(buildCashFlow(entries, december).closingCents, buildCashFlow(entries, december.shift(1)).openingCents);
  });

  test('período sem lançamento mantém o saldo', () {
    final flow = buildCashFlow(entries, const FinancePeriod.month(2026, 5));
    expect(flow.rows, isEmpty);
    expect(flow.openingCents, 100000);
    expect(flow.closingCents, 100000);
  });
}
