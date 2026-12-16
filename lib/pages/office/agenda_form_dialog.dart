import '/core/theme/status_colors.dart';
import '/core/errors/user_messages.dart';
import '/features/office/domain/agenda.dart';
import '/features/office/domain/office_formats.dart';
import '/features/office/domain/office_models.dart';
import '/flutter_flow/flutter_flow_util.dart';
import 'package:flutter/material.dart';

import 'office_form_helpers.dart';

/// Formulário de prazo, compromisso ou tarefa. Fecha sozinho depois de salvar.
class AgendaFormDialog extends StatefulWidget {
  const AgendaFormDialog({
    super.key,
    this.item,
    required this.cases,
    required this.onSave,
    this.initialKind = AgendaKind.deadline,
    this.initialDate,
    this.initialProcessId,
    this.initialTitle = '',
    this.initialNotes = '',
  });

  final AgendaItem? item;
  final List<LegalCase> cases;
  final AgendaKind initialKind;
  final DateTime? initialDate;
  final int? initialProcessId;
  final String initialTitle;
  final String initialNotes;
  final Future<void> Function(AgendaItemInput input) onSave;

  @override
  State<AgendaFormDialog> createState() => _AgendaFormDialogState();
}

class _AgendaFormDialogState extends State<AgendaFormDialog> {
  late final TextEditingController _title;
  late final TextEditingController _date;
  late final TextEditingController _time;
  late final TextEditingController _notes;
  late AgendaKind _kind;
  int? _processId;
  Map<String, String> _errors = const {};
  String? _saveError;
  bool _saving = false;

  @override
  void initState() {
    super.initState();
    final item = widget.item;
    _kind = item?.kind ?? widget.initialKind;
    final date = item?.dueOn ?? widget.initialDate;
    _title = TextEditingController(text: item?.title ?? widget.initialTitle);
    _date = TextEditingController(text: date == null ? '' : formatDate(date))..addListener(() => setState(() {}));
    _time = TextEditingController(text: item?.time ?? '');
    _notes = TextEditingController(text: item?.notes ?? widget.initialNotes);
    final processId = item?.processId ?? widget.initialProcessId;
    _processId = widget.cases.any((item) => item.id == processId) ? processId : null;
  }

  @override
  void dispose() {
    for (final controller in [_title, _date, _time, _notes]) {
      controller.dispose();
    }
    super.dispose();
  }

  Future<void> _submit() async {
    if (_saving) return;
    final result = parseAgendaForm(
      kind: _kind,
      title: _title.text,
      date: _date.text,
      time: _time.text,
      processId: _processId,
      notes: _notes.text,
      done: widget.item?.done ?? false,
    );
    setState(() {
      _errors = result.errors;
      _saveError = null;
    });
    if (!result.isValid) return;

    setState(() => _saving = true);
    try {
      await widget.onSave(result.value!);
      if (mounted) Navigator.pop(context, true);
    } catch (e) {
      if (mounted) setState(() => _saveError = friendlyError(e));
    } finally {
      if (mounted) setState(() => _saving = false);
    }
  }

  String get _dialogTitle {
    final name = _kind.label.toLowerCase();
    if (widget.item != null) return 'Editar $name';
    return _kind == AgendaKind.task ? 'Nova tarefa' : 'Novo $name';
  }

  String get _titleHint => switch (_kind) {
        AgendaKind.deadline => 'Ex: Contestação',
        AgendaKind.appointment => 'Ex: Audiência de instrução',
        AgendaKind.task => 'Ex: Ligar para o cliente',
      };

  String get _dateHelper => switch (_kind) {
        AgendaKind.deadline => 'Digite a data final já contada. O app não calcula o prazo.',
        AgendaKind.appointment => 'Dia do compromisso.',
        AgendaKind.task => 'Opcional.',
      };

  @override
  Widget build(BuildContext context) {
    final style = OfficeFormStyle(context);
    final parsedDate = parseDate(_date.text);
    final warnings = parsedDate == null ? const <String>[] : dayWarnings(parsedDate);
    final cases = [...widget.cases]..sort((a, b) {
        if (a.isFinished != b.isFinished) return a.isFinished ? 1 : -1;
        return a.title.compareTo(b.title);
      });

    return AlertDialog(
      backgroundColor: style.theme.secondaryBackground,
      title: style.title(_dialogTitle),
      content: SizedBox(
        width: 560.0,
        child: SingleChildScrollView(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Wrap(
                spacing: 8.0,
                runSpacing: 8.0,
                children: [
                  for (final kind in AgendaKind.values)
                    ChoiceChip(
                      label: Text(kind.label),
                      selected: _kind == kind,
                      selectedColor: style.theme.primary,
                      backgroundColor: style.theme.primaryBackground,
                      labelStyle: TextStyle(color: _kind == kind ? Colors.white : style.theme.primaryText),
                      onSelected: (_) => setState(() => _kind = kind),
                    ),
                ],
              ),
              TextField(
                controller: _title,
                autofocus: true,
                style: style.fieldStyle,
                decoration: style.decoration(label: 'Descrição *', hint: _titleHint, error: _errors['title']),
              ),
              if (_kind == AgendaKind.task)
                style.dateField(controller: _date, label: 'Data', helper: _dateHelper, error: _errors['date'])
              else
                ResponsivePair(
                  first: style.dateField(
                    controller: _date,
                    label: _kind == AgendaKind.deadline ? 'Data final *' : 'Data *',
                    helper: _dateHelper,
                    error: _errors['date'],
                  ),
                  second: TextField(
                    controller: _time,
                    keyboardType: TextInputType.datetime,
                    style: style.fieldStyle,
                    decoration: style.decoration(
                      label: 'Hora',
                      hint: 'Ex: 14:30',
                      helper: 'Opcional.',
                      error: _errors['time'],
                    ),
                  ),
                ),
              for (final warning in warnings)
                Row(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Icon(Icons.info_outline_rounded, size: 18.0, color: StatusColors.of(context).warning),
                    const SizedBox(width: 6.0),
                    Expanded(child: Text(warning, style: TextStyle(color: StatusColors.of(context).warning))),
                  ],
                ),
              if (warnings.isNotEmpty)
                Text(
                  'É só um aviso: a data digitada não muda.',
                  style: TextStyle(color: style.theme.secondaryText, fontSize: 12.0),
                ),
              DropdownButtonFormField<int?>(
                initialValue: _processId,
                isExpanded: true,
                dropdownColor: style.theme.secondaryBackground,
                style: style.fieldStyle,
                decoration: style.decoration(label: 'Processo'),
                items: [
                  const DropdownMenuItem<int?>(value: null, child: Text('Sem processo')),
                  for (final item in cases)
                    DropdownMenuItem<int?>(
                      value: item.id,
                      child: Text(
                        item.isFinished ? '${item.title} (finalizado)' : item.title,
                        overflow: TextOverflow.ellipsis,
                      ),
                    ),
                ],
                onChanged: (value) => setState(() => _processId = value),
              ),
              TextField(
                controller: _notes,
                minLines: 2,
                maxLines: 4,
                style: style.fieldStyle,
                decoration: style.decoration(label: 'Observações'),
              ),
              if (_saveError != null) Text(_saveError!, style: const TextStyle(color: Colors.redAccent)),
            ].divide(const SizedBox(height: 12.0)),
          ),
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
