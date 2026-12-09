import '/core/errors/user_messages.dart';
import '/features/office/domain/finance.dart';
import '/features/office/domain/office_formats.dart';
import '/features/office/domain/office_models.dart';
import '/flutter_flow/flutter_flow_util.dart';
import 'package:flutter/material.dart';

import 'office_form_helpers.dart';

/// Formulário de recebimento ou despesa. Fecha sozinho depois de salvar.
class FinanceFormDialog extends StatefulWidget {
  const FinanceFormDialog({
    super.key,
    this.entry,
    required this.cases,
    required this.clients,
    required this.onSave,
    required this.today,
    this.initialKind = FinanceKind.income,
    this.initialProcessId,
    this.initialClientId,
  });

  final FinanceEntry? entry;
  final List<LegalCase> cases;
  final List<Client> clients;
  final DateTime today;
  final FinanceKind initialKind;
  final int? initialProcessId;
  final int? initialClientId;
  final Future<void> Function(FinanceEntryInput input) onSave;

  @override
  State<FinanceFormDialog> createState() => _FinanceFormDialogState();
}

class _FinanceFormDialogState extends State<FinanceFormDialog> {
  late final TextEditingController _amount;
  late final TextEditingController _date;
  late final TextEditingController _description;
  late final TextEditingController _notes;
  late FinanceCategory _category;
  int? _processId;
  int? _clientId;
  Map<String, String> _errors = const {};
  String? _saveError;
  bool _saving = false;

  @override
  void initState() {
    super.initState();
    final entry = widget.entry;
    _category = entry?.category ?? FinanceCategory.defaultOf(widget.initialKind);
    _amount = TextEditingController(text: entry == null ? '' : centsToInput(entry.amountCents));
    _date = TextEditingController(text: formatDate(entry?.date ?? widget.today));
    _description = TextEditingController(text: entry?.description ?? '');
    _notes = TextEditingController(text: entry?.notes ?? '');
    final processId = entry?.processId ?? widget.initialProcessId;
    _processId = widget.cases.any((item) => item.id == processId) ? processId : null;
    final clientId = entry?.clientId ?? widget.initialClientId ?? _caseClient(_processId);
    _clientId = widget.clients.any((item) => item.id == clientId) ? clientId : null;
  }

  @override
  void dispose() {
    for (final controller in [_amount, _date, _description, _notes]) {
      controller.dispose();
    }
    super.dispose();
  }

  int? _caseClient(int? processId) =>
      widget.cases.where((item) => item.id == processId).firstOrNull?.clientId;

  void _setKind(FinanceKind kind) {
    if (_category.kind == kind) return;
    setState(() => _category = FinanceCategory.defaultOf(kind));
  }

  void _setProcess(int? processId) {
    setState(() {
      _processId = processId;
      // O cliente acompanha o processo escolhido.
      final client = _caseClient(processId);
      if (client != null && widget.clients.any((item) => item.id == client)) _clientId = client;
    });
  }

  Future<void> _submit() async {
    if (_saving) return;
    final result = parseFinanceForm(
      category: _category,
      amount: _amount.text,
      date: _date.text,
      description: _description.text,
      processId: _processId,
      clientId: _clientId,
      notes: _notes.text,
      cases: widget.cases,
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
    final name = _category.kind.label.toLowerCase();
    if (widget.entry != null) return 'Editar $name';
    return _category.kind == FinanceKind.income ? 'Novo recebimento' : 'Nova despesa';
  }

  String get _descriptionHint =>
      _category.kind == FinanceKind.income ? 'Ex: Honorários - parcela 2 de 5' : 'Ex: Guia de custas iniciais';

  @override
  Widget build(BuildContext context) {
    final style = OfficeFormStyle(context);
    final kind = _category.kind;
    final cases = [...widget.cases]..sort((a, b) {
        if (a.isFinished != b.isFinished) return a.isFinished ? 1 : -1;
        return a.title.compareTo(b.title);
      });
    final clients = [...widget.clients]..sort((a, b) => a.name.compareTo(b.name));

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
                  for (final option in FinanceKind.values)
                    ChoiceChip(
                      label: Text(option.label),
                      selected: kind == option,
                      selectedColor: style.theme.primary,
                      backgroundColor: style.theme.primaryBackground,
                      labelStyle: TextStyle(color: kind == option ? Colors.white : style.theme.primaryText),
                      onSelected: (_) => _setKind(option),
                    ),
                ],
              ),
              DropdownButtonFormField<FinanceCategory>(
                key: ValueKey(kind),
                initialValue: _category,
                isExpanded: true,
                dropdownColor: style.theme.secondaryBackground,
                style: style.fieldStyle,
                decoration: style.decoration(label: 'Categoria'),
                items: [
                  for (final category in FinanceCategory.of(kind))
                    DropdownMenuItem(value: category, child: Text(category.label, overflow: TextOverflow.ellipsis)),
                ],
                onChanged: (value) {
                  if (value != null) setState(() => _category = value);
                },
              ),
              ResponsivePair(
                first: TextField(
                  controller: _amount,
                  autofocus: widget.entry == null,
                  keyboardType: const TextInputType.numberWithOptions(decimal: true),
                  style: style.fieldStyle,
                  decoration: style.decoration(label: 'Valor (R\$) *', hint: 'Ex: 1.500,00', error: _errors['amount']),
                ),
                second: style.dateField(controller: _date, label: 'Data *', error: _errors['date']),
              ),
              TextField(
                controller: _description,
                style: style.fieldStyle,
                decoration: style.decoration(
                  label: 'Descrição *',
                  hint: _descriptionHint,
                  error: _errors['description'],
                ),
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
                onChanged: _setProcess,
              ),
              DropdownButtonFormField<int?>(
                // Recria o campo quando o processo troca o cliente.
                key: ValueKey('client-$_clientId'),
                initialValue: _clientId,
                isExpanded: true,
                dropdownColor: style.theme.secondaryBackground,
                style: style.fieldStyle,
                decoration: style.decoration(
                  label: 'Cliente',
                  helper: 'Preenchido pelo processo, quando ele tem cliente.',
                  error: _errors['client'],
                ),
                items: [
                  const DropdownMenuItem<int?>(value: null, child: Text('Sem cliente')),
                  for (final client in clients)
                    DropdownMenuItem<int?>(
                      value: client.id,
                      child: Text(client.name, overflow: TextOverflow.ellipsis),
                    ),
                ],
                onChanged: (value) => setState(() => _clientId = value),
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
