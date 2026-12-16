import '/core/errors/user_messages.dart';
import '/features/office/domain/crm.dart';
import '/features/office/domain/office_formats.dart';
import '/features/office/domain/office_models.dart';
import '/features/office/ui/crm_view_model.dart';
import '/flutter_flow/flutter_flow_util.dart';
import 'package:flutter/material.dart';

import 'office_form_helpers.dart';

/// Histórico de conversas de um cliente, com o registro de uma nova.
class ClientHistoryDialog extends StatefulWidget {
  const ClientHistoryDialog({super.key, required this.client, required this.vm});

  final Client client;
  final CrmViewModel vm;

  @override
  State<ClientHistoryDialog> createState() => _ClientHistoryDialogState();
}

class _ClientHistoryDialogState extends State<ClientHistoryDialog> {
  late final _date = TextEditingController(text: formatDate(widget.vm.today));
  final _summary = TextEditingController();
  InteractionKind _kind = InteractionKind.call;
  Map<String, String> _errors = const {};
  String? _failure;

  /// Conversa esperando a confirmação para ser apagada.
  int? _confirming;

  @override
  void dispose() {
    _date.dispose();
    _summary.dispose();
    super.dispose();
  }

  Future<void> _run(Future<void> Function() action, {VoidCallback? onDone}) async {
    setState(() => _failure = null);
    try {
      await action();
      if (mounted) setState(() => onDone?.call());
    } catch (e) {
      if (mounted) setState(() => _failure = friendlyError(e));
    }
  }

  Future<void> _add() async {
    if (widget.vm.isSaving) return;
    final result = parseInteractionForm(
      clientId: widget.client.id,
      kind: _kind,
      date: _date.text,
      summary: _summary.text,
      today: widget.vm.today,
    );
    setState(() => _errors = result.errors);
    if (!result.isValid) return;
    await _run(() => widget.vm.addInteraction(result.value!), onDone: _summary.clear);
  }

  @override
  Widget build(BuildContext context) {
    final style = OfficeFormStyle(context);
    return ListenableBuilder(
      listenable: widget.vm,
      builder: (context, _) {
        final history = widget.vm.interactionsOf(widget.client.id);
        final saving = widget.vm.isSaving;
        return AlertDialog(
          backgroundColor: style.theme.secondaryBackground,
          title: style.title('Conversas com ${widget.client.name}'),
          content: SizedBox(
            width: 560.0,
            child: SingleChildScrollView(
              child: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  ResponsivePair(
                    first: DropdownButtonFormField<InteractionKind>(
                      initialValue: _kind,
                      isExpanded: true,
                      dropdownColor: style.theme.secondaryBackground,
                      style: style.fieldStyle,
                      decoration: style.decoration(label: 'Tipo'),
                      items: [
                        for (final kind in InteractionKind.values)
                          DropdownMenuItem(value: kind, child: Text(kind.label)),
                      ],
                      onChanged: (kind) => setState(() => _kind = kind ?? _kind),
                    ),
                    second: style.dateField(controller: _date, label: 'Data *', error: _errors['date']),
                  ),
                  TextField(
                    controller: _summary,
                    minLines: 2,
                    maxLines: 4,
                    style: style.fieldStyle,
                    decoration: style.decoration(
                      label: 'O que foi conversado *',
                      hint: 'Ex: pediu proposta para ação trabalhista',
                      error: _errors['summary'],
                    ),
                  ),
                  Align(
                    alignment: Alignment.centerRight,
                    child: ElevatedButton(
                      onPressed: saving ? null : _add,
                      style: ElevatedButton.styleFrom(backgroundColor: style.theme.primary),
                      child: Text(saving ? 'Salvando...' : 'Registrar conversa',
                          style: const TextStyle(color: Colors.white)),
                    ),
                  ),
                  if (_failure != null) Text(_failure!, style: const TextStyle(color: Colors.redAccent)),
                  style.section(history.isEmpty ? 'Nenhuma conversa registrada' : 'Histórico (${history.length})'),
                  for (final item in history) _row(style, item, saving),
                ].divide(const SizedBox(height: 12.0)),
              ),
            ),
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(context),
              child: Text('Fechar', style: TextStyle(color: style.theme.secondaryText)),
            ),
          ],
        );
      },
    );
  }

  Widget _row(OfficeFormStyle style, Interaction item, bool saving) {
    final confirming = _confirming == item.id;
    return Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text('${item.kind.label} · ${formatDate(item.date)}',
                  style: TextStyle(color: style.theme.secondaryText, fontSize: 13.0)),
              Text(item.summary, style: TextStyle(color: style.theme.primaryText)),
            ],
          ),
        ),
        if (confirming) ...[
          TextButton(onPressed: () => setState(() => _confirming = null), child: const Text('Manter')),
          TextButton(
            onPressed: saving
                ? null
                : () => _run(() => widget.vm.deleteInteraction(item.id), onDone: () => _confirming = null),
            child: const Text('Excluir', style: TextStyle(color: Colors.redAccent)),
          ),
        ] else
          IconButton(
            tooltip: 'Excluir conversa',
            icon: const Icon(Icons.delete_outline_rounded, color: Colors.redAccent, size: 20.0),
            onPressed: () => setState(() => _confirming = item.id),
          ),
      ],
    );
  }
}
