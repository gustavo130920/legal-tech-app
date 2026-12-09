import 'package:flutter/foundation.dart';

import '/features/office/data/agenda_repository.dart';
import '/features/office/domain/agenda.dart';
import '/features/office/domain/office_models.dart';

enum AgendaView { list, calendar }

/// Regras da aba Agenda (prazos, compromissos e tarefas), sem depender de
/// widgets.
class AgendaViewModel extends ChangeNotifier {
  AgendaViewModel({
    required AgendaRepository repository,
    required String? Function() currentUserId,
    DateTime Function()? today,
  })  : _repository = repository,
        _currentUserId = currentUserId,
        _today = today ?? DateTime.now {
    _selectedDay = this.today;
    _month = DateTime(_selectedDay.year, _selectedDay.month);
  }

  final AgendaRepository _repository;
  final String? Function() _currentUserId;
  final DateTime Function() _today;

  List<AgendaItem> _items = const [];
  AgendaView _view = AgendaView.list;
  bool _showDone = false;
  int? _processFilter;
  late DateTime _selectedDay;
  late DateTime _month;
  bool _isLoading = false;
  bool _isSaving = false;
  bool _disposed = false;

  List<AgendaItem> get items => _items;
  AgendaView get view => _view;
  bool get showDone => _showDone;
  int? get processFilter => _processFilter;
  DateTime get selectedDay => _selectedDay;

  /// Primeiro dia do mês mostrado no calendário.
  DateTime get month => _month;
  bool get isLoading => _isLoading;
  bool get isSaving => _isSaving;
  DateTime get today => dateOnly(_today());

  List<AgendaItem> get _filtered =>
      _processFilter == null ? _items : _items.where((item) => item.processId == _processFilter).toList();

  /// Grupos da lista: atrasados, hoje, próximos dias, mais adiante...
  List<AgendaSection> get sections => groupAgenda(_filtered, today, showDone: _showDone);

  int _countOf(DueStatus status) => _filtered.where((item) => dueStatusOf(item, today) == status).length;
  int get overdueCount => _countOf(DueStatus.overdue);
  int get todayCount => _countOf(DueStatus.today);
  int get soonCount => _countOf(DueStatus.soon);

  /// Itens do dia, em ordem de hora. Concluídos só com "mostrar concluídos".
  List<AgendaItem> itemsOn(DateTime day) {
    final target = dateOnly(day);
    return sortAgenda(_filtered
        .where((item) => item.dueOn != null && dateOnly(item.dueOn!) == target && (_showDone || !item.done))
        .toList());
  }

  /// Pior situação entre os itens do dia (para colorir o calendário).
  DueStatus? statusOn(DateTime day) {
    final list = itemsOn(day);
    if (list.isEmpty) return null;
    final statuses = list.map((item) => dueStatusOf(item, today)).toList();
    return DueStatus.values.firstWhere(statuses.contains);
  }

  void setView(AgendaView view) {
    _view = view;
    _notify();
  }

  void setShowDone(bool value) {
    _showDone = value;
    _notify();
  }

  void setProcessFilter(int? processId) {
    _processFilter = processId;
    _notify();
  }

  void selectDay(DateTime day) {
    _selectedDay = dateOnly(day);
    _month = DateTime(day.year, day.month);
    _notify();
  }

  /// Avança (+1) ou volta (-1) meses no calendário.
  void changeMonth(int step) {
    _month = DateTime(_month.year, _month.month + step);
    _notify();
  }

  void goToToday() => selectDay(today);

  /// Carrega a agenda. Resposta de uma sessão anterior é descartada, para
  /// nunca entrar na memória da conta atual.
  Future<bool> load() async {
    final userId = _currentUserId();
    if (userId == null) return false;

    _isLoading = true;
    _notify();
    try {
      final items = await _repository.load(userId: userId);
      if (_disposed || _currentUserId() != userId) return false;
      _items = items;
      return true;
    } finally {
      _isLoading = false;
      _notify();
    }
  }

  Future<void> save(AgendaItemInput input, {int? id}) => _write((userId) => id == null
      ? _repository.create(userId: userId, input: input)
      : _repository.update(id: id, input: input));

  Future<void> delete(int id) => _write((_) => _repository.delete(id));

  /// Marca como feito ou não feito. A tela muda na hora; se a gravação falhar,
  /// volta ao que está salvo.
  Future<void> toggleDone(int id) async {
    final userId = _currentUserId();
    if (userId == null) throw StateError('Sessão encerrada.');
    final index = _items.indexWhere((item) => item.id == id);
    if (index < 0) return;

    final done = !_items[index].done;
    _items = [..._items]..[index] = _items[index].withDone(done);
    _notify();
    try {
      await _repository.setDone(id: id, done: done);
    } catch (_) {
      await load();
      rethrow;
    }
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
