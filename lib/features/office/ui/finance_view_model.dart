import 'package:flutter/foundation.dart';

import '/features/office/data/finance_repository.dart';
import '/features/office/domain/cash_flow.dart';
import '/features/office/domain/finance.dart';
import '/features/office/domain/loss_fees.dart';
import '/features/office/domain/office_models.dart';

/// O que a aba Financeiro mostra embaixo do resumo do período.
enum FinanceView { entries, cashFlow, byCase, byClient, lossFees }

/// Regras da aba Financeiro (recebimentos e despesas), sem depender de widgets.
/// Processos e clientes vêm do [OfficeViewModel] e são passados a cada cálculo.
class FinanceViewModel extends ChangeNotifier {
  FinanceViewModel({
    required FinanceRepository repository,
    required String? Function() currentUserId,
    DateTime Function()? today,
  })  : _repository = repository,
        _currentUserId = currentUserId,
        _today = today ?? DateTime.now {
    final now = this.today;
    _period = FinancePeriod.month(now.year, now.month);
  }

  final FinanceRepository _repository;
  final String? Function() _currentUserId;
  final DateTime Function() _today;

  List<FinanceEntry> _entries = const [];
  late FinancePeriod _period;
  FinanceFilter _filter = const FinanceFilter();
  FinanceView _view = FinanceView.entries;
  bool _isLoading = false;
  bool _isSaving = false;
  bool _disposed = false;

  List<FinanceEntry> get entries => _entries;
  FinancePeriod get period => _period;
  FinanceFilter get filter => _filter;
  FinanceView get view => _view;
  bool get isLoading => _isLoading;
  bool get isSaving => _isSaving;
  DateTime get today => dateOnly(_today());

  /// O período mostrado inclui hoje (mês atual ou ano atual).
  bool get isCurrentPeriod => _period.contains(today);

  /// Lançamentos do período que passam nos filtros, mais recentes primeiro.
  List<FinanceEntry> visibleEntries(List<LegalCase> cases) {
    final casesById = {for (final item in cases) item.id: item};
    return sortFinance(entriesIn(_entries, _period).where((entry) => _filter.matches(entry, casesById)));
  }

  /// Recebido, despesas e saldo do período, respeitando os filtros.
  FinanceTotals periodTotals(List<LegalCase> cases) => FinanceTotals.of(visibleEntries(cases));

  /// Resumo por processo, desde o primeiro lançamento (o honorário esperado
  /// vale para o processo todo, não para um mês). Com filtro de cliente, só
  /// os processos dele.
  List<CaseFinance> caseSummaries(List<LegalCase> cases) {
    final clientId = _filter.clientId;
    final scoped = clientId == null ? cases : cases.where((item) => item.clientId == clientId).toList();
    final processId = _filter.processId;
    return summarizeByCase(_entries, scoped)
        .where((summary) => processId == null || summary.legalCase.id == processId)
        .toList();
  }

  /// Resumo por cliente, desde o primeiro lançamento.
  List<ClientFinance> clientSummaries(List<LegalCase> cases, List<Client> clients) {
    final clientId = _filter.clientId;
    return summarizeByClient(_entries, cases, clients)
        .where((summary) => clientId == null || summary.client.id == clientId)
        .toList();
  }

  /// Fluxo de caixa do período, com os filtros de processo e de cliente. O
  /// filtro de tipo não entra: sem as saídas (ou entradas) o saldo mentiria.
  CashFlow cashFlow(List<LegalCase> cases) {
    final casesById = {for (final item in cases) item.id: item};
    final filter = FinanceFilter(processId: _filter.processId, clientId: _filter.clientId);
    return buildCashFlow(_entries.where((entry) => filter.matches(entry, casesById)), _period);
  }

  /// Honorários sucumbenciais, desde o primeiro lançamento.
  LossFeeSummary lossFees(List<LegalCase> cases) {
    final casesById = {for (final item in cases) item.id: item};
    final filter = FinanceFilter(processId: _filter.processId, clientId: _filter.clientId);
    return summarizeLossFees(
      _entries.where((entry) => filter.matches(entry, casesById)),
      cases.where((item) =>
          (filter.processId == null || item.id == filter.processId) &&
          (filter.clientId == null || item.clientId == filter.clientId)),
    );
  }

  /// Totais dos últimos meses (para o dashboard).
  List<MonthTotals> lastMonths({int count = 12}) => monthlyTotals(_entries, lastMonth: today, count: count);

  /// O filtro de tipo só existe nas telas que mostram entradas ou saídas em separado.
  bool get hasKindFilter => _view != FinanceView.cashFlow && _view != FinanceView.lossFees;

  void setView(FinanceView view) {
    _view = view;
    if (!hasKindFilter) _filter = FinanceFilter(processId: _filter.processId, clientId: _filter.clientId);
    _notify();
  }

  /// Avança (+1) ou volta (-1) um mês, ou um ano quando o período é o ano.
  void shiftPeriod(int step) {
    _period = _period.shift(step);
    _notify();
  }

  void setPeriod(FinancePeriod period) {
    _period = period;
    _notify();
  }

  /// Alterna entre ver o mês e ver o ano todo.
  void setYearly(bool yearly) {
    _period = yearly ? _period.asYear() : _period.asMonth(today);
    _notify();
  }

  void goToCurrentMonth() => setPeriod(FinancePeriod.month(today.year, today.month));

  void setKindFilter(FinanceKind? kind) {
    _filter = FinanceFilter(kind: kind, processId: _filter.processId, clientId: _filter.clientId);
    _notify();
  }

  void setProcessFilter(int? processId) {
    _filter = FinanceFilter(kind: _filter.kind, processId: processId, clientId: _filter.clientId);
    _notify();
  }

  void setClientFilter(int? clientId) {
    _filter = FinanceFilter(kind: _filter.kind, processId: _filter.processId, clientId: clientId);
    _notify();
  }

  void clearFilters() {
    _filter = const FinanceFilter();
    _notify();
  }

  /// Carrega o financeiro. Resposta de uma sessão anterior é descartada, para
  /// nunca entrar na memória da conta atual.
  Future<bool> load() async {
    final userId = _currentUserId();
    if (userId == null) return false;

    _isLoading = true;
    _notify();
    try {
      final entries = await _repository.load(userId: userId);
      if (_disposed || _currentUserId() != userId) return false;
      _entries = entries;
      return true;
    } finally {
      _isLoading = false;
      _notify();
    }
  }

  Future<void> save(FinanceEntryInput input, {int? id}) => _write((userId) => id == null
      ? _repository.create(userId: userId, input: input)
      : _repository.update(id: id, input: input));

  Future<void> delete(int id) => _write((_) => _repository.delete(id));

  Future<void> _write(Future<void> Function(String userId) action) async {
    final userId = _currentUserId();
    if (userId == null) throw StateError('Sessão encerrada.');

    _isSaving = true;
    _notify();
    try {
      await action(userId);
      await load();
    } finally {
      _isSaving = false;
      _notify();
    }
  }

  void _notify() {
    if (!_disposed) notifyListeners();
  }

  @override
  void dispose() {
    _disposed = true;
    super.dispose();
  }
}
