import 'agenda.dart' show monthNames;
import 'office_formats.dart';
import 'office_models.dart';

/// Dinheiro que entrou (recebimento) ou saiu (despesa).
enum FinanceKind {
  income('income', 'Recebimento'),
  expense('expense', 'Despesa');

  const FinanceKind(this.code, this.label);

  /// Valor gravado no banco.
  final String code;

  /// Nome mostrado na tela.
  final String label;

  static FinanceKind fromCode(String code) =>
      values.firstWhere((kind) => kind.code == code, orElse: () => FinanceKind.expense);
}

/// Categoria simples do lançamento. Cada uma pertence a um tipo.
enum FinanceCategory {
  fees('fees', 'Honorários', FinanceKind.income),
  /// Pagos pela parte perdedora, não pelo cliente.
  lossFees('loss_fees', 'Honorários sucumbenciais', FinanceKind.income),
  reimbursement('reimbursement', 'Reembolso de despesas', FinanceKind.income),
  otherIncome('other_income', 'Outro recebimento', FinanceKind.income),
  courtCosts('court_costs', 'Custas', FinanceKind.expense),
  expert('expert', 'Perícia', FinanceKind.expense),
  travel('travel', 'Deslocamento', FinanceKind.expense),
  office('office', 'Despesa do escritório', FinanceKind.expense),
  otherExpense('other_expense', 'Outra despesa', FinanceKind.expense);

  const FinanceCategory(this.code, this.label, this.kind);

  final String code;
  final String label;
  final FinanceKind kind;

  static FinanceCategory fromCode(String code) =>
      values.firstWhere((category) => category.code == code, orElse: () => FinanceCategory.otherExpense);

  /// Categorias de um tipo, na ordem em que aparecem no formulário.
  static List<FinanceCategory> of(FinanceKind kind) => values.where((category) => category.kind == kind).toList();

  /// Categoria sugerida ao escolher o tipo.
  static FinanceCategory defaultOf(FinanceKind kind) =>
      kind == FinanceKind.income ? FinanceCategory.fees : FinanceCategory.courtCosts;
}

/// Lançamento do financeiro. O valor é sempre positivo, em centavos.
class FinanceEntry {
  const FinanceEntry({
    required this.id,
    required this.category,
    required this.amountCents,
    required this.date,
    required this.description,
    this.processId,
    this.clientId,
    this.notes,
  });

  final int id;
  final FinanceCategory category;
  final int amountCents;
  final DateTime date;
  final String description;
  final int? processId;
  final int? clientId;
  final String? notes;

  FinanceKind get kind => category.kind;
  bool get isIncome => kind == FinanceKind.income;

  /// Valor com sinal: positivo quando entra, negativo quando sai.
  int get signedCents => isIncome ? amountCents : -amountCents;
}

/// Dados de um lançamento antes de salvar (sem id).
class FinanceEntryInput {
  const FinanceEntryInput({
    required this.category,
    required this.amountCents,
    required this.date,
    required this.description,
    this.processId,
    this.clientId,
    this.notes,
  });

  final FinanceCategory category;
  final int amountCents;
  final DateTime date;
  final String description;
  final int? processId;
  final int? clientId;
  final String? notes;

  FinanceKind get kind => category.kind;
}

// ---------------------------------------------------------------- Totais

/// Quanto entrou, quanto saiu e o saldo.
class FinanceTotals {
  const FinanceTotals({this.incomeCents = 0, this.expenseCents = 0});

  static const zero = FinanceTotals();

  final int incomeCents;
  final int expenseCents;

  int get balanceCents => incomeCents - expenseCents;
  bool get isEmpty => incomeCents == 0 && expenseCents == 0;

  FinanceTotals add(FinanceEntry entry) => entry.isIncome
      ? FinanceTotals(incomeCents: incomeCents + entry.amountCents, expenseCents: expenseCents)
      : FinanceTotals(incomeCents: incomeCents, expenseCents: expenseCents + entry.amountCents);

  static FinanceTotals of(Iterable<FinanceEntry> entries) => entries.fold(zero, (total, entry) => total.add(entry));
}

/// Período do resumo: um mês ou um ano inteiro.
class FinancePeriod {
  const FinancePeriod.month(this.year, int this.month);
  const FinancePeriod.year(this.year) : month = null;

  final int year;

  /// Nulo quando o período é o ano todo.
  final int? month;

  bool get isYear => month == null;

  /// Primeiro dia do período.
  DateTime get start => DateTime(year, month ?? 1);

  /// Primeiro dia depois do período.
  DateTime get end => isYear ? DateTime(year + 1) : DateTime(year, month! + 1);

  bool contains(DateTime day) {
    final value = dateOnly(day);
    return !value.isBefore(start) && value.isBefore(end);
  }

  /// Período anterior (-1) ou seguinte (+1), do mesmo tamanho.
  FinancePeriod shift(int step) {
    if (isYear) return FinancePeriod.year(year + step);
    final moved = DateTime(year, month! + step);
    return FinancePeriod.month(moved.year, moved.month);
  }

  /// Mesmo ponto no tempo, como mês ou como ano.
  FinancePeriod asYear() => FinancePeriod.year(year);
  FinancePeriod asMonth(DateTime today) =>
      today.year == year ? FinancePeriod.month(year, today.month) : FinancePeriod.month(year, month ?? 1);

  /// "Dezembro de 2026" ou "Ano de 2026".
  String get label {
    if (isYear) return 'Ano de $year';
    final name = monthNames[month! - 1];
    return '${name[0].toUpperCase()}${name.substring(1)} de $year';
  }

  @override
  bool operator ==(Object other) => other is FinancePeriod && other.year == year && other.month == month;

  @override
  int get hashCode => Object.hash(year, month);
}

List<FinanceEntry> entriesIn(Iterable<FinanceEntry> entries, FinancePeriod period) =>
    entries.where((entry) => period.contains(entry.date)).toList();

/// Totais de um mês, para gráficos mês a mês (dashboard).
class MonthTotals {
  const MonthTotals(this.month, this.totals);

  /// Primeiro dia do mês.
  final DateTime month;
  final FinanceTotals totals;
}

/// Totais de [count] meses seguidos terminando em [lastMonth] (inclusive),
/// do mais antigo para o mais novo. Meses sem lançamento vêm zerados.
List<MonthTotals> monthlyTotals(Iterable<FinanceEntry> entries, {required DateTime lastMonth, int count = 12}) {
  final months = [for (var i = count - 1; i >= 0; i--) DateTime(lastMonth.year, lastMonth.month - i)];
  final byMonth = {for (final month in months) month: FinanceTotals.zero};
  for (final entry in entries) {
    final key = DateTime(entry.date.year, entry.date.month);
    final current = byMonth[key];
    if (current != null) byMonth[key] = current.add(entry);
  }
  return [for (final month in months) MonthTotals(month, byMonth[month]!)];
}

/// Soma por categoria, da maior para a menor. Só categorias com valor.
List<MapEntry<FinanceCategory, int>> totalsByCategory(Iterable<FinanceEntry> entries) {
  final sums = <FinanceCategory, int>{};
  for (final entry in entries) {
    sums[entry.category] = (sums[entry.category] ?? 0) + entry.amountCents;
  }
  return sums.entries.toList()..sort((a, b) => b.value.compareTo(a.value));
}

// ---------------------------------------------------------------- Por processo e por cliente

/// Cliente do lançamento: o informado ou, se não houver, o do processo.
int? clientIdOf(FinanceEntry entry, Map<int, LegalCase> casesById) =>
    entry.clientId ?? casesById[entry.processId]?.clientId;

/// Resumo de um processo: recebido x gasto x honorário esperado.
class CaseFinance {
  const CaseFinance({required this.legalCase, required this.totals, required this.feesReceivedCents});

  final LegalCase legalCase;
  final FinanceTotals totals;

  /// Só o que entrou como honorário do contrato (sem reembolsos nem sucumbência).
  final int feesReceivedCents;

  int get receivedCents => totals.incomeCents;
  int get spentCents => totals.expenseCents;
  int get balanceCents => totals.balanceCents;
  int? get expectedFeeCents => legalCase.expectedFeeCents;

  /// Quanto ainda falta receber de honorário. Nulo sem honorário esperado;
  /// zero quando já recebeu tudo (ou mais).
  int? get feeRemainingCents {
    final expected = expectedFeeCents;
    if (expected == null) return null;
    final rest = expected - feesReceivedCents;
    return rest < 0 ? 0 : rest;
  }
}

/// Resumo de todos os processos com lançamento ou honorário esperado,
/// dos que movimentaram mais dinheiro para os que movimentaram menos.
List<CaseFinance> summarizeByCase(Iterable<FinanceEntry> entries, List<LegalCase> cases) {
  final totals = <int, FinanceTotals>{};
  final fees = <int, int>{};
  for (final entry in entries) {
    final id = entry.processId;
    if (id == null) continue;
    totals[id] = (totals[id] ?? FinanceTotals.zero).add(entry);
    if (entry.category == FinanceCategory.fees) fees[id] = (fees[id] ?? 0) + entry.amountCents;
  }
  final result = [
    for (final legalCase in cases)
      if (totals.containsKey(legalCase.id) || legalCase.expectedFeeCents != null)
        CaseFinance(
          legalCase: legalCase,
          totals: totals[legalCase.id] ?? FinanceTotals.zero,
          feesReceivedCents: fees[legalCase.id] ?? 0,
        ),
  ];
  int volume(CaseFinance item) => item.receivedCents + item.spentCents;
  result.sort((a, b) {
    final byVolume = volume(b).compareTo(volume(a));
    return byVolume != 0 ? byVolume : a.legalCase.title.compareTo(b.legalCase.title);
  });
  return result;
}

/// Resumo de um cliente: o que entrou nos processos dele e o que se gastou.
class ClientFinance {
  const ClientFinance({required this.client, required this.totals, required this.expectedFeeCents});

  final Client client;
  final FinanceTotals totals;

  /// Soma dos honorários esperados dos processos do cliente (nulo se nenhum tem).
  final int? expectedFeeCents;
}

List<ClientFinance> summarizeByClient(Iterable<FinanceEntry> entries, List<LegalCase> cases, List<Client> clients) {
  final casesById = {for (final item in cases) item.id: item};
  final totals = <int, FinanceTotals>{};
  for (final entry in entries) {
    final id = clientIdOf(entry, casesById);
    if (id == null) continue;
    totals[id] = (totals[id] ?? FinanceTotals.zero).add(entry);
  }
  final expected = <int, int>{};
  for (final item in cases) {
    final fee = item.expectedFeeCents;
    final id = item.clientId;
    if (fee != null && id != null) expected[id] = (expected[id] ?? 0) + fee;
  }
  final result = [
    for (final client in clients)
      if (totals.containsKey(client.id) || expected.containsKey(client.id))
        ClientFinance(
          client: client,
          totals: totals[client.id] ?? FinanceTotals.zero,
          expectedFeeCents: expected[client.id],
        ),
  ];
  result.sort((a, b) {
    final byIncome = b.totals.incomeCents.compareTo(a.totals.incomeCents);
    return byIncome != 0 ? byIncome : a.client.name.compareTo(b.client.name);
  });
  return result;
}

// ---------------------------------------------------------------- Filtros

/// Filtros da lista: nulo em cada campo quer dizer "todos".
class FinanceFilter {
  const FinanceFilter({this.kind, this.processId, this.clientId});

  final FinanceKind? kind;
  final int? processId;
  final int? clientId;

  bool get isEmpty => kind == null && processId == null && clientId == null;

  bool matches(FinanceEntry entry, Map<int, LegalCase> casesById) =>
      (kind == null || entry.kind == kind) &&
      (processId == null || entry.processId == processId) &&
      (clientId == null || clientIdOf(entry, casesById) == clientId);
}

/// Mais recentes primeiro; no mesmo dia, o de id maior (lançado por último).
List<FinanceEntry> sortFinance(Iterable<FinanceEntry> entries) => [...entries]..sort((a, b) {
    final byDate = b.date.compareTo(a.date);
    return byDate != 0 ? byDate : b.id.compareTo(a.id);
  });

// ---------------------------------------------------------------- Formulário

FormResult<FinanceEntryInput> parseFinanceForm({
  required FinanceCategory category,
  required String amount,
  required String date,
  required String description,
  int? processId,
  int? clientId,
  String notes = '',
  List<LegalCase> cases = const [],
}) {
  final errors = <String, String>{};

  final cents = amount.trim().isEmpty ? null : parseMoneyToCents(amount);
  if (amount.trim().isEmpty) {
    errors['amount'] = 'Informe o valor.';
  } else if (cents == null) {
    errors['amount'] = 'Valor inválido. Ex: 1.500,00';
  } else if (cents == 0) {
    errors['amount'] = 'O valor precisa ser maior que zero.';
  } else if (cents > 99999999999999) {
    errors['amount'] = 'Valor alto demais.';
  }

  final day = parseDate(date);
  if (date.trim().isEmpty) {
    errors['date'] = 'Informe a data.';
  } else if (day == null) {
    errors['date'] = 'Use o formato dd/mm/aaaa.';
  }

  final cleanDescription = description.trim();
  if (cleanDescription.isEmpty) {
    errors['description'] = 'Descreva o lançamento.';
  } else if (cleanDescription.length > 200) {
    errors['description'] = 'Use no máximo 200 caracteres.';
  }

  // O cliente escolhido tem que ser o mesmo do processo, quando o processo tem cliente.
  if (processId != null && clientId != null) {
    final processClient = cases.where((item) => item.id == processId).firstOrNull?.clientId;
    if (processClient != null && processClient != clientId) {
      errors['client'] = 'Esse processo é de outro cliente.';
    }
  }

  if (errors.isNotEmpty) return FormResult.invalid(errors);
  final cleanNotes = notes.trim();
  return FormResult.ok(FinanceEntryInput(
    category: category,
    amountCents: cents!,
    date: day!,
    description: cleanDescription,
    processId: processId,
    clientId: clientId,
    notes: cleanNotes.isEmpty ? null : cleanNotes,
  ));
}
