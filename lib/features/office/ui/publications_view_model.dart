import 'package:flutter/foundation.dart';

import '/features/office/data/publications_repository.dart';
import '/features/office/domain/office_formats.dart';
import '/features/office/domain/office_models.dart';
import '/features/office/domain/publications.dart';

/// Busca de publicações pela OAB, sem depender de widgets.
class PublicationsViewModel extends ChangeNotifier {
  PublicationsViewModel({
    required PublicationsRepository repository,
    required OabStore store,
    required String? Function() currentUserId,
    DateTime Function()? today,
  })  : _repository = repository,
        _store = store,
        _currentUserId = currentUserId,
        _today = today ?? DateTime.now {
    setLastDays(7);
  }

  /// Acima disso o CNJ corta o resultado e não diz quantas ficaram de fora.
  static const int maxResults = 10000;

  final PublicationsRepository _repository;
  final OabStore _store;
  final String? Function() _currentUserId;
  final DateTime Function() _today;

  // O que está no formulário, guardado aqui para não sumir ao trocar de seção.
  String oabText = '';
  String? state;
  String fromText = '';
  String toText = '';

  Map<String, String> _errors = const {};
  PublicationSearch? _search;
  List<Publication> _items = const [];
  List<_Progress> _progress = const [];
  String? _failure;
  bool _onlyMyCases = false;
  bool _isLoading = false;
  bool _restored = false;
  bool _disposed = false;

  /// Cada busca ganha um número; resposta de uma busca antiga é descartada.
  int _request = 0;

  DateTime get today => dateOnly(_today());
  Map<String, String> get errors => _errors;

  /// Busca a que a lista na tela se refere. Nulo antes da primeira.
  PublicationSearch? get search => _search;
  List<Publication> get items => _items;
  String? get failure => _failure;
  bool get isLoading => _isLoading;
  bool get onlyMyCases => _onlyMyCases;
  bool get hasMore => _progress.any((progress) => progress.hasMore);
  bool get isTruncated => _progress.any((progress) => progress.total >= maxResults);

  List<Publication> visible(List<LegalCase> cases) =>
      _onlyMyCases ? _items.where((item) => caseOfPublication(item, cases) != null).toList() : _items;

  void setOnlyMyCases(bool value) {
    _onlyMyCases = value;
    _notify();
  }

  void setState(String? value) {
    state = value;
    _notify();
  }

  /// De [days] dias atrás até hoje; zero é só hoje.
  void setLastDays(int days) {
    final end = today;
    fromText = formatDate(DateTime(end.year, end.month, end.day - days));
    toText = formatDate(end);
    _notify();
  }

  bool isLastDays(int days) =>
      toText == formatDate(today) && fromText == formatDate(DateTime(today.year, today.month, today.day - days));

  /// Preenche a OAB usada da última vez, se o campo ainda estiver vazio.
  Future<void> restoreOab() async {
    final userId = _currentUserId();
    if (_restored || userId == null) return;
    _restored = true;
    try {
      final saved = await _store.read(userId);
      if (saved == null || oabText.isNotEmpty || _currentUserId() != userId) return;
      oabText = saved.display;
      state = saved.state;
      _notify();
    } catch (e) {
      // Sem a OAB lembrada, o advogado só precisa digitar de novo.
      debugPrint('Falha ao ler a OAB salva: $e');
    }
  }

  Future<void> submit() async {
    final result = parsePublicationSearch(oab: oabText, state: state, from: fromText, to: toText);
    _errors = result.errors;
    if (!result.isValid) return _notify();

    final search = result.value!;
    _search = search;
    _items = const [];
    _onlyMyCases = false;
    _progress = [for (final spelling in search.oab.spellings) _Progress(spelling)];
    if (await _loadNextPages()) await _remember(search.oab);
  }

  Future<void> loadMore() async {
    if (_isLoading || !hasMore) return;
    await _loadNextPages();
  }

  /// Tenta de novo de onde parou, com a mesma busca da tela.
  Future<void> retry() async {
    if (_isLoading || _search == null) return;
    await _loadNextPages();
  }

  /// Próxima página de cada forma da OAB. Se uma falhar, nenhuma entra: uma
  /// lista incompleta pareceria completa.
  Future<bool> _loadNextPages() async {
    final search = _search!;
    final progress = _progress;
    final request = ++_request;
    _failure = null;
    _isLoading = true;
    _notify();
    try {
      final pages = await Future.wait([
        for (final item in progress)
          if (item.hasMore)
            _repository.fetch(search, spelling: item.spelling, page: item.page + 1).then((page) => (item, page)),
      ]);
      if (_disposed || request != _request) return false;
      for (final (item, page) in pages) {
        item.register(page);
      }
      _items = mergePublications([..._items, for (final (_, page) in pages) ...page.items]);
      return true;
    } catch (e) {
      if (_disposed || request != _request) return false;
      debugPrint('Falha na busca de publicações: $e');
      _failure = e is PublicationsException ? e.message : 'Não foi possível buscar agora. Tente de novo.';
      return false;
    } finally {
      if (request == _request) {
        _isLoading = false;
        _notify();
      }
    }
  }

  Future<void> _remember(OabRegistration oab) async {
    final userId = _currentUserId();
    if (userId == null) return;
    try {
      await _store.write(userId, oab);
    } catch (e) {
      debugPrint('Falha ao guardar a OAB: $e');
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

/// Até onde a busca por uma das formas da OAB já foi.
class _Progress {
  _Progress(this.spelling);

  final String spelling;
  int page = 0;
  int total = 0;
  int _received = 0;
  bool hasMore = true;

  void register(PublicationPage result) {
    page += 1;
    total = result.total;
    _received += result.items.length;
    hasMore = result.items.isNotEmpty && _received < total;
  }
}
