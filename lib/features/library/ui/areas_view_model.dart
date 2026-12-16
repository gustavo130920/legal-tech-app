import 'package:flutter/foundation.dart';

import '/app_state.dart';
import '/features/library/data/areas_repository.dart';
import '/features/library/domain/legal_areas.dart';

/// Escolha das áreas de atuação, incluindo as criadas pelo advogado.
///
/// As áreas salvas também vão para a memória compartilhada ([rememberAreas]),
/// que as outras telas leem.
class AreasViewModel extends ChangeNotifier {
  AreasViewModel({required AreasRepository repository, required String? Function() currentUserId})
      : _repository = repository,
        _currentUserId = currentUserId,
        _saved = {...globalSavedAreas},
        _selected = {...globalSavedAreas};

  final AreasRepository _repository;
  final String? Function() _currentUserId;

  Set<String> _saved;
  Set<String> _selected;
  Set<String> _custom = {};
  bool _isSaving = false;
  bool _disposed = false;

  Set<String> get saved => _saved;
  Set<String> get selected => _selected;
  bool get isSaving => _isSaving;

  /// Todas as áreas que aparecem para marcar: as prontas e depois as criadas.
  List<String> get options {
    final custom = {..._custom, ..._saved, ..._selected}.where((area) => !isBuiltInArea(area)).toList()..sort();
    return [...builtInAreas, ...custom];
  }

  /// Resposta de uma sessão anterior é descartada, para nunca entrar na
  /// memória da conta atual.
  Future<bool> load() async {
    final userId = _currentUserId();
    if (userId == null) return false;
    final data = await _repository.load(userId: userId);
    if (_disposed || _currentUserId() != userId) return false;
    _saved = {...data.selected};
    _selected = {...data.selected};
    _custom = {...data.withContent.where((area) => !isBuiltInArea(area))};
    rememberAreas(_saved);
    _notify();
    return true;
  }

  void toggle(String area) {
    // Fica na lista mesmo desmarcada, para dar para voltar atrás.
    if (!isBuiltInArea(area)) _custom.add(area);
    if (!_selected.remove(area)) _selected.add(area);
    _notify();
  }

  /// Põe uma área nova na lista, já marcada. Retorna o erro do nome, se houver.
  String? addCustom(String name) {
    final error = validateNewArea(name, options);
    if (error != null) return error;
    final area = cleanAreaName(name);
    _custom.add(area);
    _selected.add(area);
    _notify();
    return null;
  }

  Future<void> save() async {
    final userId = _currentUserId();
    if (userId == null) throw StateError('Sessão encerrada.');
    final areas = {..._selected};
    _isSaving = true;
    _notify();
    try {
      await _repository.save(userId: userId, areas: areas);
      if (_disposed || _currentUserId() != userId) return;
      _saved = areas;
      rememberAreas(areas);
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

/// Recarregar a página apaga a memória. As telas abertas direto pelo endereço
/// chamam isto para saber as áreas do advogado sem passar pelo menu.
Future<void> restoreSavedAreas({
  required AreasRepository repository,
  required String? Function() currentUserId,
}) async {
  final userId = currentUserId();
  if (userId == null || globalSavedAreas.isNotEmpty) return;
  final data = await repository.load(userId: userId);
  if (currentUserId() == userId) rememberAreas(data.selected);
}
