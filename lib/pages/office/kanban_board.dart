import '/core/theme/status_colors.dart';
import '/core/errors/user_messages.dart';
import '/features/office/domain/kanban.dart';
import '/features/office/domain/office_formats.dart';
import '/features/office/domain/office_models.dart';
import '/features/office/ui/office_view_model.dart';
import '/flutter_flow/flutter_flow_theme.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';

import 'kanban_column_dialogs.dart';

const double _laneWidth = 280.0;

/// Abre o diálogo de nova coluna. Usado pelo botão da tela e pelo quadro.
Future<void> showNewColumnDialog(BuildContext context, OfficeViewModel vm) async {
  final saved = await showDialog<bool>(
    context: context,
    barrierDismissible: false,
    builder: (_) => ColumnNameDialog(onSave: vm.addColumn),
  );
  if (saved == true && context.mounted) {
    ScaffoldMessenger.of(context)
        .showSnackBar(const SnackBar(content: Text('Coluna criada.'), backgroundColor: Colors.green));
  }
}

/// Aba Kanban: os processos em colunas que o advogado monta.
class KanbanBoard extends StatefulWidget {
  const KanbanBoard({super.key, required this.vm, required this.filters, required this.onOpenCase});

  final OfficeViewModel vm;

  /// Filtro por área, o mesmo da aba Processos.
  final Widget filters;
  final void Function(LegalCase item) onOpenCase;

  @override
  State<KanbanBoard> createState() => _KanbanBoardState();
}

class _KanbanBoardState extends State<KanbanBoard> {
  final _scroll = ScrollController();

  OfficeViewModel get _vm => widget.vm;

  /// No celular o arraste começa com um toque longo, para não brigar com a
  /// rolagem. No computador, basta clicar e arrastar.
  bool get _touch => switch (defaultTargetPlatform) {
        TargetPlatform.android || TargetPlatform.iOS => true,
        _ => false,
      };

  @override
  void dispose() {
    _scroll.dispose();
    super.dispose();
  }

  void _showMessage(String message, {Color? color}) {
    if (!mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(message), backgroundColor: color));
  }

  Future<void> _run(Future<void> Function() action, String failure) async {
    try {
      await action();
    } catch (e) {
      _showMessage('$failure ${friendlyError(e)}', color: Colors.red);
    }
  }

  Future<void> _moveCard(int caseId, int? toColumnId, {int? beforeCaseId}) => _run(
        () => _vm.moveCard(caseId, toColumnId: toColumnId, beforeCaseId: beforeCaseId),
        'Erro ao mover o processo.',
      );

  Future<void> _useSuggested() => _run(() async {
        await _vm.createSuggestedColumns();
        _showMessage('Colunas criadas. Arraste os processos para elas.', color: Colors.green);
      }, 'Erro ao criar as colunas.');

  Future<void> _rename(KanbanColumn column) async {
    final saved = await showDialog<bool>(
      context: context,
      barrierDismissible: false,
      builder: (_) => ColumnNameDialog(
        initialName: column.name,
        onSave: (name) => _vm.renameColumn(column.id, name),
      ),
    );
    if (saved == true) _showMessage('Coluna renomeada.', color: Colors.green);
  }

  Future<void> _delete(KanbanColumn column) async {
    final choice = await showDialog<ColumnDeletion>(
      context: context,
      builder: (_) => DeleteColumnDialog(
        column: column,
        cardCount: _vm.cardCountOf(column.id),
        otherColumns: _vm.columns.where((other) => other.id != column.id).toList(),
      ),
    );
    if (choice == null) return;
    await _run(() async {
      await _vm.deleteColumn(column.id, moveCardsTo: choice.moveCardsTo);
      _showMessage('Coluna excluída.', color: Colors.green);
    }, 'Erro ao excluir a coluna.');
  }

  @override
  Widget build(BuildContext context) {
    final theme = FlutterFlowTheme.of(context);
    final lanes = _vm.kanbanLanes;

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Padding(padding: const EdgeInsets.fromLTRB(16.0, 16.0, 16.0, 8.0), child: widget.filters),
        if (_vm.columns.isEmpty) _suggestion(theme),
        Expanded(
          child: Scrollbar(
            controller: _scroll,
            thumbVisibility: true,
            child: ListView(
              controller: _scroll,
              scrollDirection: Axis.horizontal,
              padding: const EdgeInsets.fromLTRB(16.0, 8.0, 16.0, 88.0),
              children: [for (final lane in lanes) _lane(lane, lanes, theme)],
            ),
          ),
        ),
      ],
    );
  }

  Widget _suggestion(FlutterFlowTheme theme) => Container(
        margin: const EdgeInsets.fromLTRB(16.0, 0.0, 16.0, 8.0),
        padding: const EdgeInsets.all(16.0),
        decoration: BoxDecoration(
          color: theme.primary.withValues(alpha: 0.08),
          borderRadius: BorderRadius.circular(12.0),
          border: Border.all(color: theme.primary.withValues(alpha: 0.3)),
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text('Monte seu quadro',
                style: TextStyle(color: theme.primaryText, fontWeight: FontWeight.bold, fontSize: 16.0)),
            const SizedBox(height: 4.0),
            Text(
              'Você ainda não tem colunas. Pode começar com as sugeridas '
              '(${suggestedKanbanColumns.join(', ')}) e mudar depois, ou criar as suas.',
              style: TextStyle(color: theme.secondaryText),
            ),
            const SizedBox(height: 12.0),
            Wrap(
              spacing: 8.0,
              runSpacing: 8.0,
              children: [
                ElevatedButton.icon(
                  style: ElevatedButton.styleFrom(backgroundColor: theme.primary),
                  onPressed: _vm.isSaving ? null : _useSuggested,
                  icon: const Icon(Icons.view_week_rounded, color: Colors.white, size: 18.0),
                  label: const Text('Usar colunas sugeridas', style: TextStyle(color: Colors.white)),
                ),
                OutlinedButton(
                  onPressed: _vm.isSaving ? null : () => showNewColumnDialog(context, _vm),
                  child: Text('Criar minha própria coluna', style: TextStyle(color: theme.primary)),
                ),
              ],
            ),
          ],
        ),
      );

  Widget _lane(KanbanLane lane, List<KanbanLane> lanes, FlutterFlowTheme theme) {
    final column = lane.column;
    final columnIndex = column == null ? -1 : _vm.columns.indexWhere((item) => item.id == column.id);

    return Container(
      key: ValueKey('lane-${lane.columnId}'),
      width: _laneWidth,
      margin: const EdgeInsets.only(right: 12.0),
      decoration: BoxDecoration(
        color: theme.secondaryBackground.withValues(alpha: 0.6),
        borderRadius: BorderRadius.circular(12.0),
        border: Border.all(color: theme.alternate),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Padding(
            padding: const EdgeInsets.fromLTRB(12.0, 8.0, 4.0, 4.0),
            child: Row(
              children: [
                Expanded(
                  child: Text(
                    lane.name,
                    overflow: TextOverflow.ellipsis,
                    style: theme.titleSmall.override(
                      font: GoogleFonts.plusJakartaSans(fontWeight: FontWeight.bold),
                      color: column == null ? theme.secondaryText : theme.primaryText,
                    ),
                  ),
                ),
                Container(
                  padding: const EdgeInsets.symmetric(horizontal: 8.0, vertical: 2.0),
                  decoration: BoxDecoration(color: theme.alternate, borderRadius: BorderRadius.circular(10.0)),
                  child: Text('${lane.cases.length}', style: TextStyle(color: theme.primaryText, fontSize: 12.0)),
                ),
                if (column == null)
                  const SizedBox(width: 40.0, height: 40.0)
                else
                  PopupMenuButton<String>(
                    tooltip: 'Opções da coluna ${column.name}',
                    icon: Icon(Icons.more_vert_rounded, color: theme.secondaryText),
                    color: theme.secondaryBackground,
                    onSelected: (action) => switch (action) {
                      'rename' => _rename(column),
                      'left' => _run(() => _vm.moveColumn(column.id, columnIndex - 1), 'Erro ao mover a coluna.'),
                      'right' => _run(() => _vm.moveColumn(column.id, columnIndex + 1), 'Erro ao mover a coluna.'),
                      _ => _delete(column),
                    },
                    itemBuilder: (_) => [
                      const PopupMenuItem(value: 'rename', child: Text('Renomear')),
                      PopupMenuItem(
                          value: 'left', enabled: columnIndex > 0, child: const Text('Mover para a esquerda')),
                      PopupMenuItem(
                        value: 'right',
                        enabled: columnIndex < _vm.columns.length - 1,
                        child: const Text('Mover para a direita'),
                      ),
                      const PopupMenuItem(
                        value: 'delete',
                        child: Text('Excluir coluna', style: TextStyle(color: Colors.redAccent)),
                      ),
                    ],
                  ),
              ],
            ),
          ),
          Expanded(
            // Soltar no espaço vazio da coluna leva o cartão para o fim dela.
            child: DragTarget<int>(
              onAcceptWithDetails: (details) => _moveCard(details.data, lane.columnId),
              builder: (context, candidates, _) => Container(
                decoration: BoxDecoration(
                  color: candidates.isEmpty ? null : theme.primary.withValues(alpha: 0.06),
                  borderRadius: const BorderRadius.vertical(bottom: Radius.circular(12.0)),
                ),
                child: lane.cases.isEmpty
                    ? Padding(
                        padding: const EdgeInsets.all(16.0),
                        child: Text(
                          column == null ? 'Nenhum processo fora das colunas.' : 'Arraste processos para cá.',
                          textAlign: TextAlign.center,
                          style: TextStyle(color: theme.secondaryText, fontSize: 13.0),
                        ),
                      )
                    : ListView(
                        padding: const EdgeInsets.fromLTRB(8.0, 4.0, 8.0, 24.0),
                        children: [for (final item in lane.cases) _droppableCard(item, lane, lanes, theme)],
                      ),
              ),
            ),
          ),
        ],
      ),
    );
  }

  /// Soltar em cima de um cartão põe o arrastado logo antes dele.
  Widget _droppableCard(LegalCase item, KanbanLane lane, List<KanbanLane> lanes, FlutterFlowTheme theme) {
    return DragTarget<int>(
      key: ValueKey('card-${item.id}'),
      // Aceita o próprio cartão sem fazer nada: soltar no lugar não mexe nele.
      onAcceptWithDetails: (details) {
        if (details.data != item.id) _moveCard(details.data, lane.columnId, beforeCaseId: item.id);
      },
      builder: (context, candidates, _) => Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          if (candidates.any((id) => id != item.id))
            Container(
              height: 4.0,
              margin: const EdgeInsets.only(bottom: 6.0),
              decoration: BoxDecoration(color: theme.primary, borderRadius: BorderRadius.circular(2.0)),
            ),
          _draggable(item, lane, lanes, theme),
        ],
      ),
    );
  }

  Widget _draggable(LegalCase item, KanbanLane lane, List<KanbanLane> lanes, FlutterFlowTheme theme) {
    final card = _card(item, lane, lanes, theme);
    final feedback = Material(
      color: Colors.transparent,
      child: SizedBox(width: _laneWidth - 16.0, child: Opacity(opacity: 0.9, child: card)),
    );
    final placeholder = Opacity(opacity: 0.35, child: card);
    return _touch
        ? LongPressDraggable<int>(data: item.id, feedback: feedback, childWhenDragging: placeholder, child: card)
        : Draggable<int>(data: item.id, feedback: feedback, childWhenDragging: placeholder, child: card);
  }

  Widget _card(LegalCase item, KanbanLane lane, List<KanbanLane> lanes, FlutterFlowTheme theme) {
    final client = _vm.clientById(item.clientId);
    final index = lane.cases.indexOf(item);
    final elapsed = item.isFinished
        ? 'Finalizado · durou ${describeElapsed(item.startedOn, item.finishedOn!)}'
        : 'Em andamento há ${describeElapsed(item.startedOn, _vm.today)}';

    return Card(
      color: theme.secondaryBackground,
      margin: const EdgeInsets.only(bottom: 8.0),
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(10.0),
        side: BorderSide(color: theme.alternate),
      ),
      child: InkWell(
        borderRadius: BorderRadius.circular(10.0),
        onTap: () => widget.onOpenCase(item),
        child: Padding(
          padding: const EdgeInsets.fromLTRB(12.0, 8.0, 0.0, 10.0),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Expanded(
                    child: Padding(
                      padding: const EdgeInsets.only(top: 6.0),
                      child: Text(
                        item.title,
                        style: TextStyle(color: theme.primaryText, fontWeight: FontWeight.bold),
                      ),
                    ),
                  ),
                  PopupMenuButton<VoidCallback>(
                    tooltip: 'Mover para…',
                    icon: Icon(Icons.more_vert_rounded, color: theme.secondaryText, size: 20.0),
                    color: theme.secondaryBackground,
                    onSelected: (action) => action(),
                    itemBuilder: (_) => [
                      PopupMenuItem(
                        enabled: index > 0,
                        value: () => _run(() => _vm.stepCard(item.id, -1), 'Erro ao mover o processo.'),
                        child: const Text('Subir'),
                      ),
                      PopupMenuItem(
                        enabled: index < lane.cases.length - 1,
                        value: () => _run(() => _vm.stepCard(item.id, 1), 'Erro ao mover o processo.'),
                        child: const Text('Descer'),
                      ),
                      const PopupMenuDivider(),
                      for (final other in lanes)
                        if (other.columnId != lane.columnId)
                          PopupMenuItem(
                            value: () => _moveCard(item.id, other.columnId),
                            child: Text('Mover para ${other.name}'),
                          ),
                    ],
                  ),
                ],
              ),
              if (client != null)
                Text(client.name, style: TextStyle(color: theme.secondaryText, fontSize: 13.0)),
              const SizedBox(height: 6.0),
              Padding(
                padding: const EdgeInsets.only(right: 12.0),
                child: Wrap(
                  spacing: 8.0,
                  runSpacing: 4.0,
                  crossAxisAlignment: WrapCrossAlignment.center,
                  children: [
                    Container(
                      padding: const EdgeInsets.symmetric(horizontal: 6.0, vertical: 2.0),
                      decoration: BoxDecoration(
                        color: theme.primary.withValues(alpha: 0.12),
                        borderRadius: BorderRadius.circular(6.0),
                      ),
                      child: Text(item.area, style: TextStyle(color: theme.primary, fontSize: 11.0)),
                    ),
                    Text(
                      elapsed,
                      style: TextStyle(
                        color: item.isFinished ? StatusColors.of(context).done : StatusColors.of(context).soon,
                        fontSize: 12.0,
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                  ],
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
