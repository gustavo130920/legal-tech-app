import '/features/office/domain/agenda.dart';
import '/features/office/domain/office_models.dart';
import '/flutter_flow/flutter_flow_theme.dart';
import 'package:flutter/material.dart';

import 'agenda_style.dart';

/// Quantos itens aparecem no cartão antes de "Ver todos".
const int _previewCount = 3;

/// Prazos, compromissos e tarefas de um processo, dentro do cartão dele na
/// aba Processos. Os atrasados vêm primeiro; os concluídos, só em "Ver todos".
class CaseAgenda extends StatefulWidget {
  const CaseAgenda({
    super.key,
    required this.legalCase,
    required this.items,
    required this.today,
    required this.onOpen,
    required this.onAdd,
  });

  final LegalCase legalCase;

  /// Agenda inteira; aqui só entram os itens deste processo.
  final List<AgendaItem> items;
  final DateTime today;
  final void Function(AgendaItem item) onOpen;
  final VoidCallback onAdd;

  @override
  State<CaseAgenda> createState() => _CaseAgendaState();
}

class _CaseAgendaState extends State<CaseAgenda> {
  bool _expanded = false;

  @override
  Widget build(BuildContext context) {
    final theme = FlutterFlowTheme.of(context);
    final agenda = agendaOfCase(widget.items, widget.legalCase.id);
    final total = agenda.pending.length + agenda.done.length;
    final canExpand = agenda.pending.length > _previewCount || agenda.done.isNotEmpty;
    final shown = _expanded ? [...agenda.pending, ...agenda.done] : agenda.pending.take(_previewCount).toList();

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Divider(color: theme.alternate, height: 24.0),
        Wrap(
          alignment: WrapAlignment.spaceBetween,
          crossAxisAlignment: WrapCrossAlignment.center,
          children: [
            Text(
              'Prazos e agenda (${agenda.pending.length})',
              style: TextStyle(color: theme.primaryText, fontWeight: FontWeight.w600, fontSize: 13.0),
            ),
            TextButton.icon(
              onPressed: widget.onAdd,
              icon: const Icon(Icons.add_rounded, size: 18.0),
              label: const Text('Novo prazo'),
            ),
          ],
        ),
        if (total == 0)
          Text('Nenhum prazo vinculado.', style: TextStyle(color: theme.secondaryText, fontSize: 13.0))
        else if (agenda.pending.isEmpty && !_expanded)
          Text('Nada pendente.', style: TextStyle(color: theme.secondaryText, fontSize: 13.0)),
        for (final item in shown) _row(context, item),
        if (canExpand)
          Align(
            alignment: Alignment.centerLeft,
            child: TextButton(
              onPressed: () => setState(() => _expanded = !_expanded),
              child: Text(_expanded ? 'Ver menos' : 'Ver todos ($total)'),
            ),
          ),
      ],
    );
  }

  Widget _row(BuildContext context, AgendaItem item) {
    final theme = FlutterFlowTheme.of(context);
    final color = dueColor(context, dueStatusOf(item, widget.today)) ?? theme.secondaryText;
    final due = item.dueOn;
    final when = [
      item.kind.label,
      if (due != null) formatAgendaDate(due, time: item.time),
      item.done ? 'Concluído' : describeDue(item, widget.today),
    ].join(' · ');
    return InkWell(
      borderRadius: BorderRadius.circular(8.0),
      onTap: () => widget.onOpen(item),
      child: Padding(
        padding: const EdgeInsets.symmetric(vertical: 6.0),
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Icon(item.done ? Icons.check_circle_rounded : agendaKindIcon(item.kind), size: 16.0, color: color),
            const SizedBox(width: 8.0),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    item.title,
                    style: TextStyle(
                      color: item.done ? theme.secondaryText : theme.primaryText,
                      decoration: item.done ? TextDecoration.lineThrough : null,
                    ),
                  ),
                  Text(when, style: TextStyle(color: color, fontSize: 12.0)),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}
