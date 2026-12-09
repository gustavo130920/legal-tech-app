import 'package:flutter_test/flutter_test.dart';
import 'package:legal_flow/features/office/domain/kanban.dart';
import 'package:legal_flow/features/office/domain/office_models.dart';

LegalCase card(int id, {int? column, int position = 0, String area = 'Civil'}) => LegalCase(
      id: id,
      area: area,
      title: 'Processo $id',
      startedOn: DateTime(2026, 1, 1),
      kanbanColumnId: column,
      kanbanPosition: position,
    );

const aIniciar = KanbanColumn(id: 1, name: 'A iniciar', position: 0);
const andamento = KanbanColumn(id: 2, name: 'Em andamento', position: 1);
const recurso = KanbanColumn(id: 3, name: 'Recurso', position: 2);

List<int> ids(KanbanLane lane) => lane.cases.map((item) => item.id).toList();

void main() {
  group('montagem do quadro', () {
    test('põe "Sem coluna" primeiro e as colunas na ordem escolhida', () {
      final lanes = buildLanes([recurso, aIniciar, andamento], []);
      expect(lanes.map((lane) => lane.name), ['Sem coluna', 'A iniciar', 'Em andamento', 'Recurso']);
      expect(lanes.first.column, isNull);
    });

    test('ordena os cartões pela posição e manda órfãos para "Sem coluna"', () {
      final lanes = buildLanes([aIniciar], [
        card(1, column: 1, position: 1),
        card(2, column: 1, position: 0),
        card(3),
        card(4, column: 99),
      ]);
      expect(ids(lanes[0]), [3, 4]);
      expect(ids(lanes[1]), [2, 1]);
    });
  });

  group('mover cartão', () {
    final cases = [
      card(1, column: 1, position: 0),
      card(2, column: 1, position: 1),
      card(3, column: 1, position: 2),
      card(4, column: 2, position: 0),
    ];
    final lanes = buildLanes([aIniciar, andamento], cases);

    test('para outra coluna, no fim, e fecha o buraco na coluna de origem', () {
      final changes = planCardMove(lanes, caseId: 1, toColumnId: 2);
      expect(changes, containsAll(const [
        CardPlacement(caseId: 2, columnId: 1, position: 0),
        CardPlacement(caseId: 3, columnId: 1, position: 1),
        CardPlacement(caseId: 1, columnId: 2, position: 1),
      ]));
      expect(changes, hasLength(3));
    });

    test('para antes de outro cartão', () {
      expect(planCardMove(lanes, caseId: 2, toColumnId: 2, beforeCaseId: 4), const [
        CardPlacement(caseId: 3, columnId: 1, position: 1),
        CardPlacement(caseId: 2, columnId: 2, position: 0),
        CardPlacement(caseId: 4, columnId: 2, position: 1),
      ]);
    });

    test('dentro da mesma coluna grava só o que mudou', () {
      expect(planCardMove(lanes, caseId: 3, toColumnId: 1, beforeCaseId: 1), const [
        CardPlacement(caseId: 3, columnId: 1, position: 0),
        CardPlacement(caseId: 1, columnId: 1, position: 1),
        CardPlacement(caseId: 2, columnId: 1, position: 2),
      ]);
    });

    test('para "Sem coluna"', () {
      expect(planCardMove(lanes, caseId: 4, toColumnId: null), const [
        CardPlacement(caseId: 4, columnId: null, position: 0),
      ]);
    });

    test('não muda nada ao soltar no mesmo lugar ou em coluna que não existe', () {
      expect(planCardMove(lanes, caseId: 3, toColumnId: 1), isEmpty);
      expect(planCardMove(lanes, caseId: 1, toColumnId: 1, beforeCaseId: 1), isEmpty);
      expect(planCardMove(lanes, caseId: 1, toColumnId: 42), isEmpty);
      expect(planCardMove(lanes, caseId: 42, toColumnId: 1), isEmpty);
    });

    test('sobe e desce uma posição', () {
      expect(planCardStep(lanes, caseId: 2, step: -1), const [
        CardPlacement(caseId: 2, columnId: 1, position: 0),
        CardPlacement(caseId: 1, columnId: 1, position: 1),
      ]);
      expect(planCardStep(lanes, caseId: 1, step: -1), isEmpty);
      expect(planCardStep(lanes, caseId: 3, step: 1), isEmpty);
    });
  });

  group('colunas', () {
    test('reordena e grava só as posições que mudaram', () {
      expect(planColumnMove([aIniciar, andamento, recurso], columnId: 3, newIndex: 0), const [
        ColumnPlacement(columnId: 3, position: 0),
        ColumnPlacement(columnId: 1, position: 1),
        ColumnPlacement(columnId: 2, position: 2),
      ]);
      expect(planColumnMove([aIniciar, andamento], columnId: 1, newIndex: 5), isEmpty);
    });

    test('ao excluir, leva os cartões para o fim da coluna escolhida', () {
      final lanes = buildLanes([aIniciar, andamento], [
        card(1, column: 1, position: 0),
        card(2, column: 1, position: 1),
        card(3, column: 2, position: 0),
      ]);
      expect(planColumnEvacuation(lanes, fromColumnId: 1, toColumnId: 2), const [
        CardPlacement(caseId: 1, columnId: 2, position: 1),
        CardPlacement(caseId: 2, columnId: 2, position: 2),
      ]);
      expect(planColumnEvacuation(lanes, fromColumnId: 1, toColumnId: null), const [
        CardPlacement(caseId: 1, columnId: null, position: 0),
        CardPlacement(caseId: 2, columnId: null, position: 1),
      ]);
    });

    test('valida o nome da coluna', () {
      const columns = [aIniciar, andamento];
      expect(validateColumnName('  ', columns), 'Dê um nome para a coluna.');
      expect(validateColumnName('em ANDAMENTO', columns), 'Já existe uma coluna com esse nome.');
      expect(validateColumnName('Em andamento', columns, exceptId: 2), isNull);
      expect(validateColumnName('sem coluna', columns), isNotNull);
      expect(validateColumnName('x' * 41, columns), 'Use no máximo 40 letras.');
      expect(validateColumnName('Perícia', columns), isNull);
    });

    test('as colunas sugeridas têm nomes válidos e diferentes', () {
      expect(suggestedKanbanColumns.toSet(), hasLength(suggestedKanbanColumns.length));
      for (final name in suggestedKanbanColumns) {
        expect(validateColumnName(name, const []), isNull);
      }
    });
  });
}
