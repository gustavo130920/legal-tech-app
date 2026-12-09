import '/core/errors/user_messages.dart';
import '/features/office/domain/kanban.dart';
import '/features/office/domain/office_models.dart';
import 'package:flutter/material.dart';

import 'office_form_helpers.dart';

/// Pede o nome de uma coluna nova ou o novo nome de uma coluna existente.
/// [onSave] devolve o erro do nome, ou nulo quando deu certo.
class ColumnNameDialog extends StatefulWidget {
  const ColumnNameDialog({super.key, this.initialName, required this.onSave});

  final String? initialName;
  final Future<String?> Function(String name) onSave;

  @override
  State<ColumnNameDialog> createState() => _ColumnNameDialogState();
}

class _ColumnNameDialogState extends State<ColumnNameDialog> {
  late final TextEditingController _name = TextEditingController(text: widget.initialName ?? '');
  String? _error;
  bool _saving = false;

  @override
  void dispose() {
    _name.dispose();
    super.dispose();
  }

  Future<void> _submit() async {
    setState(() {
      _saving = true;
      _error = null;
    });
    try {
      final error = await widget.onSave(_name.text);
      if (!mounted) return;
      if (error == null) {
        Navigator.pop(context, true);
      } else {
        setState(() => _error = error);
      }
    } catch (e) {
      if (mounted) setState(() => _error = friendlyError(e));
    } finally {
      if (mounted) setState(() => _saving = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final style = OfficeFormStyle(context);
    return AlertDialog(
      backgroundColor: style.theme.secondaryBackground,
      title: style.title(widget.initialName == null ? 'Nova coluna' : 'Renomear coluna'),
      content: SizedBox(
        width: 400.0,
        child: TextField(
          controller: _name,
          autofocus: true,
          maxLength: maxColumnNameLength,
          style: style.fieldStyle,
          onSubmitted: (_) => _saving ? null : _submit(),
          decoration: style.decoration(label: 'Nome da coluna', hint: 'Ex: Aguardando perícia', error: _error),
        ),
      ),
      actions: [
        TextButton(
          onPressed: _saving ? null : () => Navigator.pop(context, false),
          child: Text('Cancelar', style: TextStyle(color: style.theme.secondaryText)),
        ),
        ElevatedButton(
          onPressed: _saving ? null : _submit,
          style: ElevatedButton.styleFrom(backgroundColor: style.theme.primary),
          child: Text(_saving ? 'Salvando...' : 'Salvar', style: const TextStyle(color: Colors.white)),
        ),
      ],
    );
  }
}

/// Resposta do diálogo de exclusão: para onde vão os cartões.
class ColumnDeletion {
  const ColumnDeletion(this.moveCardsTo);

  /// Nulo = "Sem coluna".
  final int? moveCardsTo;
}

/// Confirma a exclusão da coluna. Se ela tem cartões, pergunta para onde
/// levá-los.
class DeleteColumnDialog extends StatefulWidget {
  const DeleteColumnDialog({super.key, required this.column, required this.cardCount, required this.otherColumns});

  final KanbanColumn column;
  final int cardCount;
  final List<KanbanColumn> otherColumns;

  @override
  State<DeleteColumnDialog> createState() => _DeleteColumnDialogState();
}

class _DeleteColumnDialogState extends State<DeleteColumnDialog> {
  int? _target;

  @override
  Widget build(BuildContext context) {
    final style = OfficeFormStyle(context);
    final count = widget.cardCount;
    final cards = count == 1 ? '1 processo' : '$count processos';

    return AlertDialog(
      backgroundColor: style.theme.secondaryBackground,
      title: style.title('Excluir coluna'),
      content: SizedBox(
        width: 400.0,
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Text(
              count == 0
                  ? 'Excluir a coluna "${widget.column.name}"? Ela está vazia.'
                  : 'A coluna "${widget.column.name}" tem $cards. Para onde eles devem ir?',
              style: TextStyle(color: style.theme.secondaryText),
            ),
            if (count > 0) ...[
              const SizedBox(height: 16.0),
              DropdownButtonFormField<int?>(
                initialValue: _target,
                isExpanded: true,
                dropdownColor: style.theme.secondaryBackground,
                style: style.fieldStyle,
                decoration: style.decoration(label: 'Mover os processos para'),
                items: [
                  const DropdownMenuItem<int?>(value: null, child: Text(noColumnLabel)),
                  for (final column in widget.otherColumns)
                    DropdownMenuItem<int?>(value: column.id, child: Text(column.name, overflow: TextOverflow.ellipsis)),
                ],
                onChanged: (value) => setState(() => _target = value),
              ),
              const SizedBox(height: 8.0),
              Text(
                'Os processos não são apagados, só mudam de coluna.',
                style: TextStyle(color: style.theme.secondaryText, fontSize: 12.0),
              ),
            ],
          ],
        ),
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.pop(context),
          child: Text('Cancelar', style: TextStyle(color: style.theme.secondaryText)),
        ),
        ElevatedButton(
          style: ElevatedButton.styleFrom(backgroundColor: Colors.redAccent),
          onPressed: () => Navigator.pop(context, ColumnDeletion(_target)),
          child: const Text('Excluir coluna', style: TextStyle(color: Colors.white)),
        ),
      ],
    );
  }
}
