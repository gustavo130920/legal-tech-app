import 'agenda.dart';
import 'finance.dart';
import 'office_formats.dart';
import 'office_models.dart';

// Cálculos do Painel. Funções puras: recebem os dados e a data de hoje e
// devolvem o resultado pronto para a tela mostrar.

/// Abaixo disso a média de duração é mostrada com aviso de pouca base.
const int minReliableSamples = 3;

/// Processos da área escolhida (nula = todas).
List<LegalCase> casesOfArea(Iterable<LegalCase> cases, String? area) =>
    cases.where((item) => area == null || item.area == area).toList();

/// Duração em dias como texto: "1 ano e 2 meses", "20 dias".
String describeDays(int days) {
  final start = DateTime(2001);
  return describeElapsed(start, DateTime(start.year, start.month, start.day + days));
}

// ---------------------------------------------------------------- Tempo dos processos

/// Quanto tempo um processo está correndo (ou durou, se finalizado).
class CaseTime {
  const CaseTime({required this.legalCase, required this.days, required this.label});

  final LegalCase legalCase;
  final int days;

  /// "1 ano e 2 meses".
  final String label;
}

class CaseTimes {
  const CaseTimes({required this.active, required this.finished});

  /// Em andamento, do mais antigo para o mais novo.
  final List<CaseTime> active;

  /// Finalizados, do que terminou por último para o mais antigo.
  final List<CaseTime> finished;
}

CaseTimes caseTimes(Iterable<LegalCase> cases, DateTime today, {String? area}) {
  CaseTime timeOf(LegalCase item) => CaseTime(
        legalCase: item,
        days: item.elapsedDays(today),
        label: describeElapsed(item.startedOn, item.finishedOn ?? today),
      );
  final scoped = casesOfArea(cases, area);
  final active = [
    for (final item in scoped)
      if (!item.isFinished) timeOf(item)
  ]..sort((a, b) => b.days.compareTo(a.days));
  final finished = [
    for (final item in scoped)
      if (item.isFinished) timeOf(item)
  ]..sort((a, b) => b.legalCase.finishedOn!.compareTo(a.legalCase.finishedOn!));
  return CaseTimes(active: active, finished: finished);
}

// ---------------------------------------------------------------- Estimativa de fim

/// Duração média dos processos finalizados de uma área.
class AreaAverage {
  const AreaAverage({required this.area, required this.averageDays, required this.sampleSize});

  final String area;
  final int averageDays;

  /// Quantos processos finalizados entraram na média.
  final int sampleSize;

  bool get isFewSamples => sampleSize < minReliableSamples;
}

/// Média de duração por área, só com processos finalizados.
/// Áreas sem processo finalizado não aparecem.
Map<String, AreaAverage> averageDurationByArea(Iterable<LegalCase> cases) {
  final sums = <String, int>{};
  final counts = <String, int>{};
  for (final item in cases) {
    final end = item.finishedOn;
    if (end == null) continue;
    sums[item.area] = (sums[item.area] ?? 0) + daysBetween(item.startedOn, end);
    counts[item.area] = (counts[item.area] ?? 0) + 1;
  }
  return {
    for (final area in sums.keys)
      area: AreaAverage(area: area, averageDays: (sums[area]! / counts[area]!).round(), sampleSize: counts[area]!),
  };
}

/// Previsão de fim de um processo em andamento.
class CaseEstimate {
  const CaseEstimate({required this.legalCase, required this.today, this.average});

  final LegalCase legalCase;
  final DateTime today;

  /// Nula quando a área ainda não tem processo finalizado.
  final AreaAverage? average;

  bool get hasHistory => average != null;

  /// Início + média da área.
  DateTime? get expectedEnd {
    final avg = average;
    if (avg == null) return null;
    final start = legalCase.startedOn;
    return DateTime(start.year, start.month, start.day + avg.averageDays);
  }

  /// Dias até a previsão: negativo quando já passou.
  int? get daysLeft {
    final end = expectedEnd;
    return end == null ? null : daysBetween(today, end);
  }

  bool get isPastAverage => (daysLeft ?? 0) < 0;

  /// Frase principal: a previsão ou o motivo de não ter previsão.
  String get headline {
    final end = expectedEnd;
    if (end == null) return 'Sem previsão: ainda não há processo finalizado de ${legalCase.area} para comparar.';
    final left = daysLeft!;
    if (left > 0) return 'Previsão de fim: ${formatDate(end)} (faltam ${describeElapsed(today, end)})';
    if (left == 0) return 'Previsão de fim: hoje (${formatDate(end)})';
    return 'Já passou da média há ${describeElapsed(end, today)} (previsão era ${formatDate(end)})';
  }

  /// De onde veio a previsão: a média e em quantos processos ela se baseia.
  String? get basis {
    final avg = average;
    if (avg == null) return null;
    final count = avg.sampleSize == 1 ? '1 processo finalizado' : '${avg.sampleSize} processos finalizados';
    final text = 'Média da área: ${describeDays(avg.averageDays)}, com base em $count.';
    return avg.isFewSamples ? '$text Poucos processos: use só como referência.' : text;
  }
}

/// Previsões dos processos em andamento: primeiro os que já passaram da
/// média (o mais atrasado no topo), depois os de fim mais próximo e, por
/// último, os que não têm previsão.
List<CaseEstimate> estimateEndDates(Iterable<LegalCase> cases, DateTime today, {String? area}) {
  final averages = averageDurationByArea(cases);
  final day = dateOnly(today);
  final result = [
    for (final item in casesOfArea(cases, area))
      if (!item.isFinished) CaseEstimate(legalCase: item, today: day, average: averages[item.area]),
  ];
  result.sort((a, b) {
    final left = a.daysLeft;
    final right = b.daysLeft;
    if (left == null && right == null) return a.legalCase.title.compareTo(b.legalCase.title);
    if (left == null) return 1;
    if (right == null) return -1;
    return left.compareTo(right);
  });
  return result;
}

// ---------------------------------------------------------------- Ganho esperado

/// Honorário esperado x recebido de um grupo de processos.
class GainTotals {
  const GainTotals({
    required this.label,
    required this.caseCount,
    required this.expectedCents,
    required this.receivedCents,
    required this.remainingCents,
  });

  /// Nome da área ou "Total".
  final String label;
  final int caseCount;
  final int expectedCents;

  /// Honorários já recebidos desses processos.
  final int receivedCents;

  /// Quanto ainda falta receber (nunca negativo em cada processo).
  final int remainingCents;
}

class ExpectedGain {
  const ExpectedGain({required this.byArea, required this.total, required this.casesWithoutFee});

  /// Uma linha por área, da que espera mais para a que espera menos.
  final List<GainTotals> byArea;
  final GainTotals total;

  /// Processos em andamento sem valor da causa ou sem % de êxito.
  final int casesWithoutFee;

  bool get isEmpty => total.caseCount == 0;
}

/// Ganho esperado dos processos **em andamento**: valor da causa x % de
/// êxito, somado por área e no total, com o honorário já recebido de cada um.
ExpectedGain summarizeExpectedGain(Iterable<LegalCase> cases, Iterable<FinanceEntry> entries, {String? area}) {
  final active = [
    for (final item in casesOfArea(cases, area))
      if (!item.isFinished) item
  ];
  final withFee = summarizeByCase(entries, active).where((item) => item.expectedFeeCents != null).toList();

  GainTotals sum(String label, Iterable<CaseFinance> items) {
    var expected = 0, received = 0, remaining = 0, count = 0;
    for (final item in items) {
      count++;
      expected += item.expectedFeeCents!;
      received += item.feesReceivedCents;
      remaining += item.feeRemainingCents!;
    }
    return GainTotals(
      label: label,
      caseCount: count,
      expectedCents: expected,
      receivedCents: received,
      remainingCents: remaining,
    );
  }

  final areas = {for (final item in withFee) item.legalCase.area}.toList();
  final byArea = [
    for (final name in areas) sum(name, withFee.where((item) => item.legalCase.area == name)),
  ]..sort((a, b) {
      final byValue = b.expectedCents.compareTo(a.expectedCents);
      return byValue != 0 ? byValue : a.label.compareTo(b.label);
    });

  return ExpectedGain(
    byArea: byArea,
    total: sum('Total', withFee),
    casesWithoutFee: active.length - withFee.length,
  );
}

// ---------------------------------------------------------------- Financeiro

/// Recebido x despesas dos últimos meses, com as categorias que mais pesaram.
class FinanceOverview {
  const FinanceOverview({
    required this.months,
    required this.totals,
    required this.topIncome,
    required this.topExpenses,
  });

  /// Do mês mais antigo para o atual.
  final List<MonthTotals> months;

  /// Soma dos meses mostrados.
  final FinanceTotals totals;
  final List<MapEntry<FinanceCategory, int>> topIncome;
  final List<MapEntry<FinanceCategory, int>> topExpenses;

  /// Maior barra do gráfico (recebido ou despesa de um mês).
  int get maxMonthCents => months.fold(0, (max, month) {
        final biggest =
            month.totals.incomeCents > month.totals.expenseCents ? month.totals.incomeCents : month.totals.expenseCents;
        return biggest > max ? biggest : max;
      });

  /// "dez", "jan"... para o eixo do gráfico.
  static String shortMonth(DateTime month) => monthNames[month.month - 1].substring(0, 3);

  /// "jul a dez de 2026" ou "nov de 2025 a abr de 2026".
  String get rangeLabel {
    if (months.isEmpty) return '';
    final first = months.first.month;
    final last = months.last.month;
    if (first.year == last.year) return '${shortMonth(first)} a ${shortMonth(last)} de ${last.year}';
    return '${shortMonth(first)} de ${first.year} a ${shortMonth(last)} de ${last.year}';
  }
}

/// Resumo dos [count] meses que terminam no mês de [today].
/// [months] vem de [monthlyTotals] (ou de FinanceViewModel.lastMonths).
FinanceOverview financeOverview(Iterable<FinanceEntry> entries, List<MonthTotals> months, {int topCount = 3}) {
  if (months.isEmpty) {
    return const FinanceOverview(months: [], totals: FinanceTotals.zero, topIncome: [], topExpenses: []);
  }
  final start = months.first.month;
  final end = DateTime(months.last.month.year, months.last.month.month + 1);
  final inRange = entries.where((entry) {
    final day = dateOnly(entry.date);
    return !day.isBefore(start) && day.isBefore(end);
  }).toList();

  final totals = months.fold(
    FinanceTotals.zero,
    (sum, month) => FinanceTotals(
      incomeCents: sum.incomeCents + month.totals.incomeCents,
      expenseCents: sum.expenseCents + month.totals.expenseCents,
    ),
  );
  return FinanceOverview(
    months: months,
    totals: totals,
    topIncome: totalsByCategory(inRange.where((entry) => entry.isIncome)).take(topCount).toList(),
    topExpenses: totalsByCategory(inRange.where((entry) => !entry.isIncome)).take(topCount).toList(),
  );
}

// ---------------------------------------------------------------- Agenda

class AgendaCounts {
  const AgendaCounts({required this.overdue, required this.today, required this.soon});

  final int overdue;
  final int today;

  /// Próximos [soonDays] dias, sem contar hoje.
  final int soon;
}

/// Contagem da agenda inteira (sem o filtro de processo da aba Agenda).
AgendaCounts countAgenda(Iterable<AgendaItem> items, DateTime today) {
  var overdue = 0, onToday = 0, soon = 0;
  for (final item in items) {
    switch (dueStatusOf(item, today)) {
      case DueStatus.overdue:
        overdue++;
      case DueStatus.today:
        onToday++;
      case DueStatus.soon:
        soon++;
      default:
        break;
    }
  }
  return AgendaCounts(overdue: overdue, today: onToday, soon: soon);
}
