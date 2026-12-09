import 'package:flutter/foundation.dart';

import '/features/office/data/office_repository.dart';
import '/features/office/domain/kanban.dart';
import '/features/office/domain/office_models.dart';

enum CaseStatusFilter { all, active, finished }

/// Regras da tela de clientes e processos, sem depender de widgets.
class OfficeViewModel extends ChangeNotifier {
  OfficeViewModel({
    required OfficeRepository repository,
    required String? Function() currentUserId,
    Set<String> savedAreas = const {},
    DateTime Function()? today,
  })  : _repository = repository,
        _currentUserId = currentUserId,
        _savedAreas = savedAreas,
        _today = today ?? DateTime.now;

  final OfficeRepository _repository;
  final String? Function() _currentUserId;
  final Set<String> _savedAreas;
  final DateTime Function() _today;

  List<Client> _clients = const [];
  List<LegalCase> _cases = const [];
  List<KanbanColumn> _columns = const [];
  int _cardMoves = 0;
  String? _areaFilter;
  CaseStatusFilter _statusFilter = CaseStatusFilter.all;
  String _caseQuery = '';
  String _clientQuery = '';
  bool _isLoading = false;
  bool _isSaving = false;
  bool _disposed = false;

  List<Client> get clients => _clients;
  List<LegalCase> get cases => _cases;
  List<KanbanColumn> get columns => sortColumns(_columns);
  String? get areaFilter => _areaFilter;
  CaseStatusFilter get statusFilter => _statusFilter;
  String get caseQuery => _caseQuery;
  String get clientQuery => _clientQuery;
  bool get isLoading => _isLoading;
  bool get isSaving => _isSaving;
  DateTime get today => dateOnly(_today());

  /// Áreas escolhidas pelo advogado e as que já aparecem em algum processo.
  List<String> get availableAreas {
    final areas = <String>{..._savedAreas, ..._cases.map((item) => item.area)}.toList()..sort();
    return areas;
  }

  Client? clientById(int? id) {
    if (id == null) return null;
    for (final client in _clients) {
      if (client.id == id) return client;
    }
    return null;
  }

  int caseCountOf(int clientId) => _cases.where((item) => item.clientId == clientId).length;

  List<LegalCase> get visibleCases {
    final query = _normalize(_caseQuery);
    return _cases.where((item) {
      if (_areaFilter != null && item.area != _areaFilter) return false;
      if (_statusFilter == CaseStatusFilter.active && item.isFinished) return false;
      if (_statusFilter == CaseStatusFilter.finished && !item.isFinished) return false;
      if (query.isEmpty) return true;
      final haystack = [
        item.title,
        item.cnjNumber ?? '',
        item.opposingParty ?? '',
        item.court ?? '',
        clientById(item.clientId)?.name ?? '',
      ].map(_normalize).join(' ');
      return haystack.contains(query) ||
          (_digits(query).isNotEmpty && _digits(item.cnjNumber ?? '').contains(_digits(query)));
    }).toList();
  }

  List<Client> get visibleClients {
    final query = _normalize(_clientQuery);
    if (query.isEmpty) return _clients;
    return _clients
        .where((client) =>
            _normalize(client.name).contains(query) ||
            _normalize(client.email ?? '').contains(query) ||
            (_digits(query).isNotEmpty && _digits(client.document ?? '').contains(_digits(query))))
        .toList();
  }

  void setAreaFilter(String? area) {
    _areaFilter = area;
    _notify();
  }

  void setStatusFilter(CaseStatusFilter filter) {
    _statusFilter = filter;
    _notify();
  }

  void setCaseQuery(String query) {
    if (query == _caseQuery) return;
    _caseQuery = query;
    _notify();
  }

  void setClientQuery(String query) {
    if (query == _clientQuery) return;
    _clientQuery = query;
    _notify();
  }

  /// Carrega clientes e processos. Resposta de uma sessão anterior é
  /// descartada, para nunca entrar na memória da conta atual.
  Future<bool> load() async {
    final userId = _currentUserId();
    if (userId == null) return false;

    _isLoading = true;
    _notify();
    try {
      final data = await _repository.load(userId: userId);
      if (_disposed || _currentUserId() != userId) return false;
      _clients = data.clients;
      _cases = data.cases;
      _columns = data.columns;
      return true;
    } finally {
      _isLoading = false;
      _notify();
    }
  }

  Future<void> saveClient(ClientInput input, {int? id}) => _write((userId) => id == null
      ? _repository.createClient(userId: userId, input: input)
      : _repository.updateClient(id: id, input: input));

  /// Retorna false sem apagar quando o cliente ainda tem processos.
  Future<bool> deleteClient(int id) async {
    if (caseCountOf(id) > 0) return false;
    await _write((_) => _repository.deleteClient(id));
    return true;
  }

  Future<void> saveCase(LegalCaseInput input, {int? id}) => _write((userId) => id == null
      ? _repository.createCase(userId: userId, input: input)
      : _repository.updateCase(id: id, input: input));

  Future<void> deleteCase(int id) => _write((_) => _repository.deleteCase(id));

  // ---------------------------------------------------------------- Kanban

  /// Quadro com o filtro de área aplicado. "Sem coluna" vem primeiro.
  List<KanbanLane> get kanbanLanes {
    final filter = _areaFilter;
    final cases = filter == null ? _cases : _cases.where((item) => item.area == filter).toList();
    return buildLanes(_columns, cases);
  }

  /// Quantos processos estão na coluna, com ou sem filtro.
  int cardCountOf(int columnId) => buildLanes(_columns, _cases)
      .firstWhere((lane) => lane.columnId == columnId, orElse: () => const KanbanLane(column: null, cases: []))
      .cases
      .length;

  String? validateColumn(String name, {int? exceptId}) => validateColumnName(name, _columns, exceptId: exceptId);

  /// Cria as colunas sugeridas. Só funciona para quem ainda não tem colunas.
  Future<bool> createSuggestedColumns() async {
    if (_columns.isNotEmpty) return false;
    await _write((userId) =>
        _repository.createColumns(userId: userId, names: suggestedKanbanColumns, firstPosition: 0));
    return true;
  }

  /// Cria uma coluna no fim do quadro. Retorna o erro do nome, se houver.
  Future<String?> addColumn(String name) async {
    final error = validateColumn(name);
    if (error != null) return error;
    final next = _columns.isEmpty ? 0 : _columns.map((column) => column.position).reduce((a, b) => a > b ? a : b) + 1;
    await _write((userId) => _repository.createColumns(userId: userId, names: [name.trim()], firstPosition: next));
    return null;
  }

  Future<String?> renameColumn(int id, String name) async {
    final error = validateColumn(name, exceptId: id);
    if (error != null) return error;
    await _write((_) => _repository.renameColumn(id: id, name: name.trim()));
    return null;
  }

  /// Leva a coluna para a posição [newIndex] (0 = primeira).
  Future<void> moveColumn(int id, int newIndex) async {
    final changes = planColumnMove(_columns, columnId: id, newIndex: newIndex);
    if (changes.isEmpty) return;
    await _write((_) => _repository.saveColumnPlacements(changes));
  }

  /// Exclui a coluna. Os cartões dela vão antes para [moveCardsTo]
  /// (nulo = "Sem coluna").
  Future<void> deleteColumn(int id, {int? moveCardsTo}) async {
    final target = moveCardsTo == id ? null : moveCardsTo;
    final changes = planColumnEvacuation(buildLanes(_columns, _cases), fromColumnId: id, toColumnId: target);
    await _write((_) async {
      if (changes.isNotEmpty) await _repository.saveCardPlacements(changes);
      await _repository.deleteColumn(id);
    });
  }

  /// Põe o processo na coluna [toColumnId], antes de [beforeCaseId] (ou no fim).
  Future<void> moveCard(int caseId, {required int? toColumnId, int? beforeCaseId}) => _placeCards(planCardMove(
        buildLanes(_columns, _cases),
        caseId: caseId,
        toColumnId: toColumnId,
        beforeCaseId: beforeCaseId,
      ));

  /// Sobe (-1) ou desce (+1) o processo uma posição dentro da coluna. Com
  /// filtro de área, pula os cartões escondidos.
  Future<void> stepCard(int caseId, int step) {
    final visible = kanbanLanes.where((lane) => lane.cases.any((item) => item.id == caseId)).firstOrNull;
    if (visible == null) return Future.value();
    final index = visible.cases.indexWhere((item) => item.id == caseId);
    final neighbor = index + step;
    if (neighbor < 0 || neighbor >= visible.cases.length) return Future.value();
    if (step < 0) {
      return moveCard(caseId, toColumnId: visible.columnId, beforeCaseId: visible.cases[neighbor].id);
    }
    // Descer = ficar antes do cartão que vem depois do vizinho de baixo.
    final full = buildLanes(_columns, _cases).firstWhere((lane) => lane.columnId == visible.columnId).cases;
    final after = full.indexWhere((item) => item.id == visible.cases[neighbor].id) + 1;
    return moveCard(caseId,
        toColumnId: visible.columnId, beforeCaseId: after < full.length ? full[after].id : null);
  }

  /// Mostra a mudança na hora e grava em seguida. Se der erro, recarrega do
  /// banco para a tela voltar ao que está salvo.
  Future<void> _placeCards(List<CardPlacement> changes) async {
    if (changes.isEmpty) return;
    final userId = _currentUserId();
    if (userId == null) throw StateError('Sessão encerrada.');

    final byId = {for (final change in changes) change.caseId: change};
    _cases = [
      for (final item in _cases)
        if (byId[item.id] case final change?) item.placedAt(change.columnId, change.position) else item,
    ];
    final move = ++_cardMoves;
    _notify();

    try {
      await _repository.saveCardPlacements(changes);
    } catch (_) {
      await load();
      rethrow;
    }
    // Só recarrega depois do último movimento, para a tela não pular.
    if (move == _cardMoves) await load();
  }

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

String _digits(String value) => value.replaceAll(RegExp(r'\D'), '');

String _normalize(String value) {
  const from = 'áàâãäéèêëíìîïóòôõöúùûüç';
  const to = 'aaaaaeeeeiiiiooooouuuuc';
  final lower = value.toLowerCase().trim();
  final buffer = StringBuffer();
  for (final char in lower.split('')) {
    final index = from.indexOf(char);
    buffer.write(index >= 0 ? to[index] : char);
  }
  return buffer.toString();
}
