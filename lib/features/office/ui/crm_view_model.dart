import 'package:flutter/foundation.dart';

import '/features/office/data/crm_repository.dart';
import '/features/office/domain/contacts.dart';
import '/features/office/domain/crm.dart' as crm;
import '/features/office/domain/crm.dart' show CrmStage, Interaction, InteractionInput;
import '/features/office/domain/office_models.dart';

/// Regras do CRM (histórico de conversas) e dos Contatos, sem depender de
/// widgets. Os clientes vêm do [OfficeViewModel] e são passados a cada cálculo.
class CrmViewModel extends ChangeNotifier {
  CrmViewModel({
    required CrmRepository repository,
    required String? Function() currentUserId,
    DateTime Function()? today,
  })  : _repository = repository,
        _currentUserId = currentUserId,
        _today = today ?? DateTime.now;

  final CrmRepository _repository;
  final String? Function() _currentUserId;
  final DateTime Function() _today;

  CrmData _data = const CrmData();
  CrmStage? _stage;
  DirectoryFilter _filter = DirectoryFilter.all;
  ContactRole? _role;
  String _query = '';
  bool _isLoading = false;
  bool _isSaving = false;
  bool _disposed = false;

  List<Contact> get contacts => _data.contacts;

  /// Etapa mostrada no CRM; nulo mostra quem está em negociação.
  CrmStage? get stage => _stage;
  DirectoryFilter get filter => _filter;
  ContactRole? get role => _role;
  String get query => _query;
  bool get isLoading => _isLoading;
  bool get isSaving => _isSaving;
  DateTime get today => dateOnly(_today());

  List<Interaction> interactionsOf(int clientId) => crm.interactionsOf(_data.interactions, clientId);

  List<DirectoryEntry> directory(List<Client> clients) =>
      buildDirectory(clients: clients, contacts: contacts, filter: _filter, role: _role, query: _query);

  void setStage(CrmStage? stage) {
    _stage = stage;
    _notify();
  }

  void setFilter(DirectoryFilter filter, {ContactRole? role}) {
    _filter = filter;
    _role = filter == DirectoryFilter.others ? role : null;
    _notify();
  }

  void setQuery(String query) {
    if (query == _query) return;
    _query = query;
    _notify();
  }

  /// Resposta de uma sessão anterior é descartada, para nunca entrar na
  /// memória da conta atual.
  Future<bool> load() async {
    final userId = _currentUserId();
    if (userId == null) return false;

    _isLoading = true;
    _notify();
    try {
      final data = await _repository.load(userId: userId);
      if (_disposed || _currentUserId() != userId) return false;
      _data = data;
      // O último contato desse tipo foi excluído: volta a mostrar todos.
      if (_role != null && !contacts.any((contact) => contact.role == _role)) {
        _filter = DirectoryFilter.all;
        _role = null;
      }
      return true;
    } finally {
      _isLoading = false;
      _notify();
    }
  }

  Future<void> addInteraction(InteractionInput input) =>
      _write((userId) => _repository.createInteraction(userId: userId, input: input));

  Future<void> deleteInteraction(int id) => _write((_) => _repository.deleteInteraction(id));

  Future<void> saveContact(ContactInput input, {int? id}) => _write((userId) => id == null
      ? _repository.createContact(userId: userId, input: input)
      : _repository.updateContact(id: id, input: input));

  Future<void> deleteContact(int id) => _write((_) => _repository.deleteContact(id));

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
