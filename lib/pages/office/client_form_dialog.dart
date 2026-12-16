import '/core/errors/user_messages.dart';
import '/features/office/domain/crm.dart';
import '/features/office/domain/office_formats.dart';
import '/features/office/domain/office_models.dart';
import '/flutter_flow/flutter_flow_util.dart';
import 'package:flutter/material.dart';

import 'office_form_helpers.dart';

/// Formulário de cadastro e edição de cliente. Fecha sozinho depois de salvar.
class ClientFormDialog extends StatefulWidget {
  const ClientFormDialog({super.key, this.client, this.initialStage = CrmStage.client, required this.onSave});

  final Client? client;

  /// Etapa de um cadastro novo. No CRM começa em "Novo contato".
  final CrmStage initialStage;
  final Future<void> Function(ClientInput input) onSave;

  @override
  State<ClientFormDialog> createState() => _ClientFormDialogState();
}

class _ClientFormDialogState extends State<ClientFormDialog> {
  late final TextEditingController _name;
  late final TextEditingController _document;
  late final TextEditingController _email;
  late final TextEditingController _phone;
  late final TextEditingController _notes;
  late final TextEditingController _nextContact;
  late CrmStage _stage = widget.client?.stage ?? widget.initialStage;
  Map<String, String> _errors = const {};
  String? _saveError;
  bool _saving = false;

  @override
  void initState() {
    super.initState();
    final client = widget.client;
    _name = TextEditingController(text: client?.name ?? '');
    _document = TextEditingController(text: client?.document ?? '');
    _email = TextEditingController(text: client?.email ?? '');
    _phone = TextEditingController(text: client?.phone ?? '');
    _notes = TextEditingController(text: client?.notes ?? '');
    _nextContact =
        TextEditingController(text: client?.nextContactOn == null ? '' : formatDate(client!.nextContactOn!));
  }

  @override
  void dispose() {
    for (final controller in [_name, _document, _email, _phone, _notes, _nextContact]) {
      controller.dispose();
    }
    super.dispose();
  }

  Future<void> _submit() async {
    if (_saving) return;
    final result = parseClientForm(
      name: _name.text,
      document: _document.text,
      email: _email.text,
      phone: _phone.text,
      notes: _notes.text,
      stage: _stage,
      nextContactOn: _nextContact.text,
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

  @override
  Widget build(BuildContext context) {
    final style = OfficeFormStyle(context);

    return AlertDialog(
      backgroundColor: style.theme.secondaryBackground,
      title: style.title(switch (widget.client) {
        null => widget.initialStage == CrmStage.client ? 'Novo cliente' : 'Novo atendimento',
        _ => 'Editar cadastro',
      }),
      content: SizedBox(
        width: 560.0,
        child: SingleChildScrollView(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              TextField(
                controller: _name,
                autofocus: true,
                style: style.fieldStyle,
                decoration: style.decoration(label: 'Nome completo *', error: _errors['name']),
              ),
              ResponsivePair(
                first: TextField(
                  controller: _document,
                  style: style.fieldStyle,
                  decoration: style.decoration(label: 'CPF ou CNPJ', error: _errors['document']),
                ),
                second: TextField(
                  controller: _phone,
                  keyboardType: TextInputType.phone,
                  style: style.fieldStyle,
                  decoration: style.decoration(label: 'Telefone'),
                ),
              ),
              TextField(
                controller: _email,
                keyboardType: TextInputType.emailAddress,
                style: style.fieldStyle,
                decoration: style.decoration(label: 'E-mail', error: _errors['email']),
              ),
              ResponsivePair(
                first: DropdownButtonFormField<CrmStage>(
                  initialValue: _stage,
                  isExpanded: true,
                  dropdownColor: style.theme.secondaryBackground,
                  style: style.fieldStyle,
                  decoration: style.decoration(label: 'Etapa do atendimento'),
                  items: [
                    for (final stage in CrmStage.values) DropdownMenuItem(value: stage, child: Text(stage.label)),
                  ],
                  onChanged: (stage) => setState(() => _stage = stage ?? _stage),
                ),
                second: style.dateField(
                  controller: _nextContact,
                  label: 'Próximo contato',
                  helper: 'Opcional. O CRM avisa quando passar.',
                  error: _errors['nextContactOn'],
                ),
              ),
              TextField(
                controller: _notes,
                minLines: 2,
                maxLines: 4,
                style: style.fieldStyle,
                decoration: style.decoration(label: 'Observações'),
              ),
              if (_saveError != null)
                Text(_saveError!, style: const TextStyle(color: Colors.redAccent)),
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
