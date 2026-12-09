import '/features/office/domain/office_models.dart';

/// Colunas oferecidas a quem ainda não montou o quadro.
const List<String> suggestedKanbanColumns = [
  'A iniciar',
  'Em andamento',
  'Aguardando decisão',
  'Recurso',
  'Finalizado',
];

const int maxColumnNameLength = 40;

/// Nome usado para os cartões que não estão em nenhuma coluna.
const String noColumnLabel = 'Sem coluna';

/// Uma faixa do quadro: uma coluna do advogado ou "Sem coluna" (column nula).
class KanbanLane {
  const KanbanLane({required this.column, required this.cases});

  final KanbanColumn? column;
  final List<LegalCase> cases;

  int? get columnId => column?.id;
  String get name => column?.name ?? noColumnLabel;
}

/// Novo lugar de um processo no quadro.
class CardPlacement {
  const CardPlacement({required this.caseId, required this.columnId, required this.position});

  final int caseId;
  final int? columnId;
  final int position;

  @override
  bool operator ==(Object other) =>
      other is CardPlacement &&
      other.caseId == caseId &&
      other.columnId == columnId &&
      other.position == position;

  @override
  int get hashCode => Object.hash(caseId, columnId, position);

  @override
  String toString() => 'CardPlacement($caseId -> $columnId #$position)';
}

/// Nova posição de uma coluna.
class ColumnPlacement {
  const ColumnPlacement({required this.columnId, required this.position});

  final int columnId;
  final int position;

  @override
  bool operator ==(Object other) =>
      other is ColumnPlacement && other.columnId == columnId && other.position == position;

  @override
  int get hashCode => Object.hash(columnId, position);

  @override
  String toString() => 'ColumnPlacement($columnId #$position)';
}

/// Colunas na ordem de exibição.
List<KanbanColumn> sortColumns(List<KanbanColumn> columns) =>
    [...columns]..sort((a, b) => a.position != b.position ? a.position.compareTo(b.position) : a.id.compareTo(b.id));

/// Monta o quadro: "Sem coluna" primeiro, depois as colunas na ordem.
/// Processo que aponta para uma coluna que não existe mais cai em "Sem coluna".
List<KanbanLane> buildLanes(List<KanbanColumn> columns, List<LegalCase> cases) {
  final sorted = sortColumns(columns);
  final ids = sorted.map((column) => column.id).toSet();
  int? laneOf(LegalCase item) => ids.contains(item.kanbanColumnId) ? item.kanbanColumnId : null;

  List<LegalCase> casesOf(int? columnId) => cases.where((item) => laneOf(item) == columnId).toList()
    ..sort((a, b) => a.kanbanPosition != b.kanbanPosition
        ? a.kanbanPosition.compareTo(b.kanbanPosition)
        : a.id.compareTo(b.id));

  return [
    KanbanLane(column: null, cases: casesOf(null)),
    for (final column in sorted) KanbanLane(column: column, cases: casesOf(column.id)),
  ];
}

/// Calcula o que muda para pôr o processo [caseId] na coluna [toColumnId],
/// logo antes do processo [beforeCaseId] (ou no fim, se nulo).
///
/// Usa o quadro completo (sem filtro), para que mover com um filtro de área
/// ligado não bagunce a ordem dos cartões escondidos. Retorna só os cartões
/// cujo lugar mudou.
List<CardPlacement> planCardMove(
  List<KanbanLane> lanes, {
  required int caseId,
  required int? toColumnId,
  int? beforeCaseId,
}) {
  if (beforeCaseId == caseId) return const [];
  LegalCase? moving;
  for (final lane in lanes) {
    for (final item in lane.cases) {
      if (item.id == caseId) moving = item;
    }
  }
  if (moving == null) return const [];
  final target = lanes.where((lane) => lane.columnId == toColumnId).firstOrNull;
  if (target == null) return const [];

  final fromLane = lanes.firstWhere((lane) => lane.cases.any((item) => item.id == caseId));
  final changes = <CardPlacement>[];

  if (fromLane.columnId != toColumnId) {
    final remaining = fromLane.cases.where((item) => item.id != caseId).toList();
    changes.addAll(_renumber(remaining, fromLane.columnId));
  }

  final order = target.cases.where((item) => item.id != caseId).toList();
  final index = beforeCaseId == null ? -1 : order.indexWhere((item) => item.id == beforeCaseId);
  order.insert(index < 0 ? order.length : index, moving);
  changes.addAll(_renumber(order, toColumnId));
  return changes;
}

/// Move o processo uma posição para cima (-1) ou para baixo (+1) na coluna.
List<CardPlacement> planCardStep(List<KanbanLane> lanes, {required int caseId, required int step}) {
  final lane = lanes.where((lane) => lane.cases.any((item) => item.id == caseId)).firstOrNull;
  if (lane == null) return const [];
  final order = [...lane.cases];
  final from = order.indexWhere((item) => item.id == caseId);
  final to = from + step;
  if (to < 0 || to >= order.length) return const [];
  order.insert(to, order.removeAt(from));
  return _renumber(order, lane.columnId);
}

List<CardPlacement> _renumber(List<LegalCase> order, int? columnId) => [
      for (var i = 0; i < order.length; i++)
        if (order[i].kanbanColumnId != columnId || order[i].kanbanPosition != i)
          CardPlacement(caseId: order[i].id, columnId: columnId, position: i),
    ];

/// Leva todos os cartões de uma coluna que será excluída para o fim de
/// [toColumnId] (nulo = "Sem coluna").
List<CardPlacement> planColumnEvacuation(
  List<KanbanLane> lanes, {
  required int fromColumnId,
  required int? toColumnId,
}) {
  if (fromColumnId == toColumnId) return const [];
  final from = lanes.where((lane) => lane.columnId == fromColumnId).firstOrNull;
  final target = lanes.where((lane) => lane.columnId == toColumnId).firstOrNull;
  if (from == null || target == null) return const [];
  final order = [...target.cases, ...from.cases];
  return _renumber(order, toColumnId);
}

/// Coloca a coluna [columnId] no lugar [newIndex] e renumera as que mudaram.
List<ColumnPlacement> planColumnMove(List<KanbanColumn> columns, {required int columnId, required int newIndex}) {
  final order = sortColumns(columns);
  final from = order.indexWhere((column) => column.id == columnId);
  if (from < 0 || newIndex < 0 || newIndex >= order.length) return const [];
  order.insert(newIndex, order.removeAt(from));
  return [
    for (var i = 0; i < order.length; i++)
      if (order[i].position != i) ColumnPlacement(columnId: order[i].id, position: i),
  ];
}

/// Erro do nome da coluna, ou nulo se estiver bom. Não aceita nome repetido,
/// mesmo com maiúsculas e minúsculas diferentes.
String? validateColumnName(String name, List<KanbanColumn> columns, {int? exceptId}) {
  final trimmed = name.trim();
  if (trimmed.isEmpty) return 'Dê um nome para a coluna.';
  if (trimmed.length > maxColumnNameLength) return 'Use no máximo $maxColumnNameLength letras.';
  if (trimmed.toLowerCase() == noColumnLabel.toLowerCase()) return '"$noColumnLabel" já existe no quadro.';
  final taken = columns.any((column) => column.id != exceptId && column.name.trim().toLowerCase() == trimmed.toLowerCase());
  return taken ? 'Já existe uma coluna com esse nome.' : null;
}
