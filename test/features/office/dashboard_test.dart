import 'package:flutter_test/flutter_test.dart';
import 'package:legal_flow/features/office/domain/agenda.dart';
import 'package:legal_flow/features/office/domain/dashboard.dart';
import 'package:legal_flow/features/office/domain/finance.dart';
import 'package:legal_flow/features/office/domain/office_models.dart';

import 'agenda_test.dart' show agendaItem;
import 'finance_test.dart' show financeEntry;

final today = DateTime(2026, 12, 9);

LegalCase legalCase(
  int id, {
  String area = 'Trabalhista',
  required DateTime start,
  DateTime? end,
  int? value,
  double? percent,
}) =>
    LegalCase(
      id: id,
      area: area,
      title: 'Processo $id',
      startedOn: start,
      finishedOn: end,
      caseValueCents: value,
      successFeePercent: percent,
    );

void main() {
  group('tempo dos processos', () {
    final cases = [
      legalCase(1, start: DateTime(2026, 6, 9)),
      legalCase(2, start: DateTime(2025, 10, 9)),
      legalCase(3, start: DateTime(2025, 1, 1), end: DateTime(2025, 7, 1)),
      legalCase(4, area: 'Cível', start: DateTime(2024, 1, 10), end: DateTime(2026, 1, 10)),
    ];

    test('separa em andamento (mais antigo primeiro) e finalizados (mais recente primeiro)', () {
      final times = caseTimes(cases, today);
      expect(times.active.map((item) => item.legalCase.id), [2, 1]);
      expect(times.active.first.label, '1 ano e 2 meses');
      expect(times.active.last.label, '6 meses');
      expect(times.finished.map((item) => item.legalCase.id), [4, 3]);
      expect(times.finished.first.label, '2 anos');
      expect(times.finished.last.days, 181);
    });

    test('filtra por área', () {
      final times = caseTimes(cases, today, area: 'Cível');
      expect(times.active, isEmpty);
      expect(times.finished.single.legalCase.id, 4);
    });
  });

  group('estimativa de fim', () {
    test('média por área usa só finalizados e diz em quantos se baseou', () {
      final averages = averageDurationByArea([
        legalCase(1, start: DateTime(2025, 1, 1), end: DateTime(2025, 1, 11)),
        legalCase(2, start: DateTime(2025, 1, 1), end: DateTime(2025, 1, 21)),
        legalCase(3, start: DateTime(2025, 1, 1)),
        legalCase(4, area: 'Cível', start: DateTime(2025, 1, 1)),
      ]);
      expect(averages.keys, ['Trabalhista']);
      expect(averages['Trabalhista']!.averageDays, 15);
      expect(averages['Trabalhista']!.sampleSize, 2);
      expect(averages['Trabalhista']!.isFewSamples, isTrue);
    });

    test('previsão é início + média da área, com aviso de pouca base', () {
      final estimates = estimateEndDates([
        legalCase(1, start: DateTime(2024, 1, 1), end: DateTime(2025, 1, 1)), // 366 dias
        legalCase(2, start: DateTime(2026, 6, 1)),
      ], today);

      final estimate = estimates.single;
      expect(estimate.legalCase.id, 2);
      expect(estimate.expectedEnd, DateTime(2027, 6, 2));
      expect(estimate.isPastAverage, isFalse);
      expect(estimate.headline, 'Previsão de fim: 02/06/2027 (faltam 5 meses e 24 dias)');
      expect(estimate.basis, contains('com base em 1 processo finalizado'));
      expect(estimate.basis, contains('Poucos processos'));
    });

    test('sem aviso de pouca base a partir de 3 finalizados', () {
      final estimate = estimateEndDates([
        for (var i = 1; i <= 3; i++) legalCase(i, start: DateTime(2025, 1, 1), end: DateTime(2025, 1, 31)),
        legalCase(9, start: DateTime(2026, 12, 1)),
      ], today)
          .single;
      expect(estimate.basis, 'Média da área: 30 dias, com base em 3 processos finalizados.');
    });

    test('mostra quando o processo já passou da média', () {
      final estimate = estimateEndDates([
        legalCase(1, start: DateTime(2025, 1, 1), end: DateTime(2025, 3, 2)), // 60 dias
        legalCase(2, start: DateTime(2026, 9, 1)),
      ], today)
          .single;
      expect(estimate.expectedEnd, DateTime(2026, 10, 31));
      expect(estimate.isPastAverage, isTrue);
      expect(estimate.daysLeft, -39);
      expect(estimate.headline, 'Já passou da média há 1 mês e 9 dias (previsão era 31/10/2026)');
    });

    test('previsão para hoje', () {
      final estimate = estimateEndDates([
        legalCase(1, start: DateTime(2025, 1, 1), end: DateTime(2025, 1, 11)),
        legalCase(2, start: DateTime(2026, 11, 29)),
      ], today)
          .single;
      expect(estimate.headline, 'Previsão de fim: hoje (09/12/2026)');
    });

    test('área sem finalizado não inventa número', () {
      final estimate = estimateEndDates([legalCase(1, area: 'Família', start: DateTime(2026, 1, 1))], today).single;
      expect(estimate.hasHistory, isFalse);
      expect(estimate.expectedEnd, isNull);
      expect(estimate.basis, isNull);
      expect(estimate.headline, 'Sem previsão: ainda não há processo finalizado de Família para comparar.');
    });

    test('ordena: passou da média, fim mais próximo, sem previsão', () {
      final estimates = estimateEndDates([
        legalCase(1, start: DateTime(2025, 1, 1), end: DateTime(2025, 3, 2)), // média 60 dias
        legalCase(2, area: 'Família', start: DateTime(2026, 1, 1)),
        legalCase(3, start: DateTime(2026, 12, 1)),
        legalCase(4, start: DateTime(2026, 9, 1)),
        legalCase(5, start: DateTime(2026, 11, 1)),
      ], today);
      expect(estimates.map((item) => item.legalCase.id), [4, 5, 3, 2]);
    });

    test('filtro de área continua usando a média da própria área', () {
      final estimates = estimateEndDates([
        legalCase(1, start: DateTime(2025, 1, 1), end: DateTime(2025, 1, 31)),
        legalCase(2, start: DateTime(2026, 12, 1)),
        legalCase(3, area: 'Cível', start: DateTime(2026, 12, 1)),
      ], today, area: 'Trabalhista');
      expect(estimates.single.legalCase.id, 2);
      expect(estimates.single.hasHistory, isTrue);
    });
  });

  group('ganho esperado', () {
    final cases = [
      legalCase(1, start: DateTime(2026, 1, 1), value: 5000000, percent: 30), // 15.000
      legalCase(2, start: DateTime(2026, 1, 1), value: 1000000, percent: 20), // 2.000
      legalCase(3, area: 'Cível', start: DateTime(2026, 1, 1), value: 2000000, percent: 10), // 2.000
      legalCase(4, area: 'Cível', start: DateTime(2026, 1, 1)), // sem valor
      legalCase(5, start: DateTime(2025, 1, 1), end: DateTime(2025, 6, 1), value: 9000000, percent: 30), // finalizado
    ];
    final entries = [
      financeEntry(1, cents: 500000, processId: 1),
      financeEntry(2, cents: 300000, processId: 2), // recebeu mais que o esperado
      financeEntry(3, category: FinanceCategory.reimbursement, cents: 99999, processId: 1), // não é honorário
      financeEntry(4, cents: 1000000, processId: 5),
    ];

    test('soma por área e no total, só processos em andamento', () {
      final gain = summarizeExpectedGain(cases, entries);
      expect(gain.byArea.map((item) => item.label), ['Trabalhista', 'Cível']);

      final trabalhista = gain.byArea.first;
      expect(trabalhista.caseCount, 2);
      expect(trabalhista.expectedCents, 1700000);
      expect(trabalhista.receivedCents, 800000);
      expect(trabalhista.remainingCents, 1000000); // 10.000 + 0 (o 2 já recebeu tudo)

      expect(gain.total.expectedCents, 1900000);
      expect(gain.total.receivedCents, 800000);
      expect(gain.total.remainingCents, 1200000);
      expect(gain.total.caseCount, 3);
      expect(gain.casesWithoutFee, 1);
    });

    test('filtra por área', () {
      final gain = summarizeExpectedGain(cases, entries, area: 'Cível');
      expect(gain.byArea.single.label, 'Cível');
      expect(gain.total.expectedCents, 200000);
      expect(gain.casesWithoutFee, 1);
    });

    test('vazio quando nenhum processo tem valor e êxito', () {
      final gain = summarizeExpectedGain([cases[3]], entries);
      expect(gain.isEmpty, isTrue);
      expect(gain.byArea, isEmpty);
    });
  });

  group('financeiro', () {
    final entries = [
      financeEntry(1, cents: 300000, date: DateTime(2026, 12, 2)),
      financeEntry(2, category: FinanceCategory.courtCosts, cents: 50000, date: DateTime(2026, 12, 8)),
      financeEntry(3, category: FinanceCategory.travel, cents: 80000, date: DateTime(2026, 10, 3)),
      financeEntry(4, category: FinanceCategory.reimbursement, cents: 20000, date: DateTime(2026, 7, 1)),
      financeEntry(5, cents: 999900, date: DateTime(2026, 6, 30)), // fora dos 6 meses
    ];

    test('soma os meses e mostra as categorias que mais pesaram', () {
      final months = monthlyTotals(entries, lastMonth: today, count: 6);
      final overview = financeOverview(entries, months);

      expect(overview.months, hasLength(6));
      expect(overview.rangeLabel, 'jul a dez de 2026');
      expect(overview.totals.incomeCents, 320000);
      expect(overview.totals.expenseCents, 130000);
      expect(overview.totals.balanceCents, 190000);
      expect(overview.maxMonthCents, 300000);
      expect(overview.topIncome.map((item) => item.key), [FinanceCategory.fees, FinanceCategory.reimbursement]);
      expect(overview.topExpenses.first.key, FinanceCategory.travel);
    });

    test('meses que viram o ano', () {
      final months = monthlyTotals(const [], lastMonth: DateTime(2026, 2, 1), count: 6);
      final overview = financeOverview(const [], months);
      expect(overview.rangeLabel, 'set de 2025 a fev de 2026');
      expect(overview.maxMonthCents, 0);
      expect(overview.totals.isEmpty, isTrue);
    });
  });

  test('agenda conta atrasados, hoje e próximos 7 dias, sem concluídos', () {
    final counts = countAgenda([
      agendaItem(1, due: DateTime(2026, 12, 7)),
      agendaItem(2, due: DateTime(2026, 12, 1), done: true),
      agendaItem(3, due: DateTime(2026, 12, 9)),
      agendaItem(4, due: DateTime(2026, 12, 16)),
      agendaItem(5, due: DateTime(2026, 12, 17)),
      agendaItem(6, kind: AgendaKind.task),
    ], today);
    expect(counts.overdue, 1);
    expect(counts.today, 1);
    expect(counts.soon, 1);
  });

  test('describeDays', () {
    expect(describeDays(30), '30 dias');
    expect(describeDays(366), '1 ano');
  });
}
