import '/core/errors/user_messages.dart';
import '/features/office/domain/contacts.dart';
import '/features/office/domain/office_models.dart';
import '/flutter_flow/flutter_flow_util.dart';
import 'package:flutter/material.dart';

import 'office_form_helpers.dart';

/// Formulário de contato que não é cliente. Fecha sozinho depois de salvar.
class ContactFormDialog extends StatefulWidget {
  const ContactFormDialog({super.key, this.contact, required this.cases, required this.onSave});

  final Contact? contact;
  final List<LegalCase> cases;
  final Future<void> Function(ContactInput input) onSave;

  @override
  State<ContactFormDialog> createState() => _ContactFormDialogState();
}

class _ContactFormDialogState extends State<ContactFormDialog> {
  late final TextEditingController _name;
  late final TextEditingController _organization;
  late final TextEditingController _phone;
  late final TextEditingController _email;
  late final TextEditingController _notes;
  late ContactRole _role;
  int? _processId;
  Map<String, String> _errors = const {};
  String? _saveError;
  bool _saving = false;

  @override
  void initState() {
    super.initState();
    final contact = widget.contact;
    _name = TextEditingController(text: contact?.name ?? '');
    _organization = TextEditingController(text: contact?.organization ?? '');
    _phone = TextEditingController(text: contact?.phone ?? '');
    _email = TextEditingController(text: contact?.email ?? '');
    _notes = TextEditingController(text: contact?.notes ?? '');
    _role = contact?.role ?? ContactRole.lawyer;
    _processId = widget.cases.any((item) => item.id == contact?.processId) ? contact?.processId : null;
  }

  @override
  void dispose() {
    for (final controller in [_name, _organization, _phone, _email, _notes]) {
      controller.dispose();
    }
    super.dispose();
  }

  Future<void> _submit() async {
    if (_saving) return;
    final result = parseContactForm(
      name: _name.text,
      role: _role,
      organization: _organization.text,
      phone: _phone.text,
      email: _email.text,
      notes: _notes.text,
      processId: _processId,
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
    final cases = [...widget.cases]..sort((a, b) => a.title.compareTo(b.title));
    return AlertDialog(
      backgroundColor: style.theme.secondaryBackground,
      title: style.title(widget.contact == null ? 'Novo contato' : 'Editar contato'),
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
                decoration: style.decoration(label: 'Nome *', error: _errors['name']),
              ),
              ResponsivePair(
                first: DropdownButtonFormField<ContactRole>(
                  initialValue: _role,
                  isExpanded: true,
                  dropdownColor: style.theme.secondaryBackground,
                  style: style.fieldStyle,
                  decoration: style.decoration(label: 'Tipo'),
                  items: [
                    for (final role in ContactRole.values) DropdownMenuItem(value: role, child: Text(role.label)),
                  ],
                  onChanged: (role) => setState(() => _role = role ?? _role),
                ),
                second: TextField(
                  controller: _organization,
                  style: style.fieldStyle,
                  decoration: style.decoration(label: 'Empresa, escritório ou vara', error: _errors['organization']),
                ),
              ),
              ResponsivePair(
                first: TextField(
                  controller: _phone,
                  keyboardType: TextInputType.phone,
                  style: style.fieldStyle,
                  decoration: style.decoration(label: 'Telefone', error: _errors['phone']),
                ),
                second: TextField(
                  controller: _email,
                  keyboardType: TextInputType.emailAddress,
                  style: style.fieldStyle,
                  decoration: style.decoration(label: 'E-mail', error: _errors['email']),
                ),
              ),
              DropdownButtonFormField<int?>(
                initialValue: _processId,
                isExpanded: true,
                dropdownColor: style.theme.secondaryBackground,
                style: style.fieldStyle,
                decoration: style.decoration(label: 'Processo'),
                items: [
                  const DropdownMenuItem<int?>(value: null, child: Text('Nenhum')),
                  for (final item in cases)
                    DropdownMenuItem<int?>(value: item.id, child: Text(item.title, overflow: TextOverflow.ellipsis)),
                ],
                onChanged: (id) => setState(() => _processId = id),
              ),
              TextField(
                controller: _notes,
                minLines: 2,
                maxLines: 4,
                style: style.fieldStyle,
                decoration: style.decoration(label: 'Observações', error: _errors['notes']),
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
