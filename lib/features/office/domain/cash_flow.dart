import 'finance.dart';

/// Uma linha do fluxo de caixa: um dia (no mês) ou um mês (no ano).
class CashFlowRow {
  const CashFlowRow({required this.date, required this.totals, required this.balanceCents});

  /// O dia, ou o primeiro dia do mês quando o período é o ano.
  final DateTime date;
  final FinanceTotals totals;

  /// Saldo acumulado depois desta linha.
  final int balanceCents;
}

/// Entradas, saídas e saldo acumulado de um período.
class CashFlow {
  const CashFlow({required this.openingCents, required this.totals, required this.rows});

  /// Soma de tudo o que veio antes do período.
  final int openingCents;
  final FinanceTotals totals;

  /// Só dias (ou meses) com lançamento, do mais antigo para o mais novo.
  final List<CashFlowRow> rows;

  int get closingCents => openingCents + totals.balanceCents;
}

CashFlow buildCashFlow(Iterable<FinanceEntry> entries, FinancePeriod period) {
  final opening = FinanceTotals.of(entries.where((entry) => entry.date.isBefore(period.start))).balanceCents;

  final byDate = <DateTime, FinanceTotals>{};
  for (final entry in entriesIn(entries, period)) {
    final key = DateTime(entry.date.year, entry.date.month, period.isYear ? 1 : entry.date.day);
    byDate[key] = (byDate[key] ?? FinanceTotals.zero).add(entry);
  }

  var balance = opening;
  final rows = [
    for (final date in byDate.keys.toList()..sort())
      CashFlowRow(date: date, totals: byDate[date]!, balanceCents: balance += byDate[date]!.balanceCents),
  ];
  return CashFlow(openingCents: opening, totals: FinanceTotals.of(entriesIn(entries, period)), rows: rows);
}
