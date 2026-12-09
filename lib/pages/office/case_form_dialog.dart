import '/core/errors/user_messages.dart';
import '/core/legal/cnj_number.dart';
import '/features/office/domain/office_formats.dart';
import '/features/office/domain/office_models.dart';
import '/flutter_flow/flutter_flow_util.dart';
import 'package:flutter/material.dart';

import 'office_form_helpers.dart';

/// Formulário de cadastro e edição de processo. Fecha sozinho depois de salvar.
class CaseFormDialog extends StatefulWidget {
  const CaseFormDialog({
    super.key,
    this.legalCase,
    required this.areas,
    required this.clients,
    required this.onSave,
    this.initialArea,
  });

  final LegalCase? legalCase;
  final List<String> areas;
  final List<Client> clients;
  final String? initialArea;
  final Future<void> Function(LegalCaseInput input) onSave;

  @override
  State<CaseFormDialog> createState() => _CaseFormDialogState();
}

class _CaseFormDialogState extends State<CaseFormDialog> {
  late final TextEditingController _title;
  late final TextEditingController _cnj;
  late final TextEditingController _opposing;
  late final TextEditingController _court;
  late final TextEditingController _startedOn;
  late final TextEditingController _finishedOn;
  late final TextEditingController _value;
  late final TextEditingController _percent;
  late final TextEditingController _notes;
  String? _area;
  int? _clientId;
  Map<String, String> _errors = const {};
  String? _saveError;
  bool _saving = false;

  List<TextEditingController> get _controllers =>
      [_title, _cnj, _opposing, _court, _startedOn, _finishedOn, _value, _percent, _notes];

  @override
  void initState() {
    super.initState();
    final item = widget.legalCase;
    _title = TextEditingController(text: item?.title ?? '');
    _cnj = TextEditingController(text: item?.cnjNumber ?? '');
    _opposing = TextEditingController(text: item?.opposingParty ?? '');
    _court = TextEditingController(text: item?.court ?? '');
    _startedOn = TextEditingController(text: formatDate(item?.startedOn ?? DateTime.now()));
    _finishedOn = TextEditingController(text: item?.finishedOn == null ? '' : formatDate(item!.finishedOn!));
    _value = TextEditingController(text: item?.caseValueCents == null ? '' : centsToInput(item!.caseValueCents!));
    _percent = TextEditingController(
      text: item?.successFeePercent == null ? '' : formatPercent(item!.successFeePercent!).replaceAll('%', ''),
    );
    _notes = TextEditingController(text: item?.notes ?? '');

    _area = item?.area ?? widget.initialArea ?? (widget.areas.length == 1 ? widget.areas.first : null);
    _clientId = widget.clients.any((client) => client.id == item?.clientId) ? item?.clientId : null;

    for (final controller in [_cnj, _value, _percent]) {
      controller.addListener(() => setState(() {}));
    }
  }

  @override
  void dispose() {
    for (final controller in _controllers) {
      controller.dispose();
    }
    super.dispose();
  }

  List<String> get _areaOptions {
    final areas = {...widget.areas};
    if (_area != null) areas.add(_area!);
    return areas.toList()..sort();
  }

  String? get _cnjHelper {
    final check = checkCnjNumber(_cnj.text);
    switch (check.status) {
      case CnjStatus.empty:
        return 'Opcional. Padrão NNNNNNN-DD.AAAA.J.TR.OOOO';
      case CnjStatus.incomplete:
        return 'Número incompleto.';
      case CnjStatus.invalid:
        return 'Confira o número: o dígito verificador não confere.';
      case CnjStatus.valid:
        return 'Número válido · ${check.description}';
    }
  }

  String? get _expectedFee {
    final value = parseMoneyToCents(_value.text);
    final percent = parsePercent(_percent.text);
    if (value == null || percent == null) return null;
    return formatCents((value * percent / 100).round());
  }

  Future<void> _submit() async {
    if (_saving) return;
    final result = parseCaseForm(
      area: _area ?? '',
      clientId: _clientId,
      title: _title.text,
      cnjNumber: _cnj.text,
      opposingParty: _opposing.text,
      court: _court.text,
      startedOn: _startedOn.text,
      finishedOn: _finishedOn.text,
      caseValue: _value.text,
      successFeePercent: _percent.text,
      notes: _notes.text,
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
    final expectedFee = _expectedFee;

    return AlertDialog(
      backgroundColor: style.theme.secondaryBackground,
      title: style.title(widget.legalCase == null ? 'Novo processo' : 'Editar processo'),
      content: SizedBox(
        width: 640.0,
        child: SingleChildScrollView(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              TextField(
                controller: _title,
                autofocus: true,
                style: style.fieldStyle,
                decoration: style.decoration(
                  label: 'Nome do processo *',
                  hint: 'Ex: Maria Souza x Empresa Alfa',
                  error: _errors['title'],
                ),
              ),
              ResponsivePair(
                first: DropdownButtonFormField<String>(
                  initialValue: _area,
                  isExpanded: true,
                  dropdownColor: style.theme.secondaryBackground,
                  style: style.fieldStyle,
                  decoration: style.decoration(label: 'Área *', error: _errors['area']),
                  items: [
                    for (final area in _areaOptions) DropdownMenuItem(value: area, child: Text(area)),
                  ],
                  onChanged: (value) => setState(() => _area = value),
                ),
                second: DropdownButtonFormField<int?>(
                  initialValue: _clientId,
                  isExpanded: true,
                  dropdownColor: style.theme.secondaryBackground,
                  style: style.fieldStyle,
                  decoration: style.decoration(
                    label: 'Cliente',
                    helper: widget.clients.isEmpty ? 'Cadastre clientes na aba Clientes.' : null,
                  ),
                  items: [
                    const DropdownMenuItem<int?>(value: null, child: Text('Sem cliente')),
                    for (final client in widget.clients)
                      DropdownMenuItem<int?>(
                        value: client.id,
                        child: Text(client.name, overflow: TextOverflow.ellipsis),
                      ),
                  ],
                  onChanged: (value) => setState(() => _clientId = value),
                ),
              ),
              TextField(
                controller: _cnj,
                style: style.fieldStyle,
                decoration: style.decoration(label: 'Número do processo (CNJ)', helper: _cnjHelper),
              ),
              ResponsivePair(
                first: TextField(
                  controller: _opposing,
                  style: style.fieldStyle,
                  decoration: style.decoration(label: 'Parte contrária'),
                ),
                second: TextField(
                  controller: _court,
                  style: style.fieldStyle,
                  decoration: style.decoration(label: 'Vara / tribunal'),
                ),
              ),
              style.section('Datas'),
              ResponsivePair(
                first: style.dateField(
                  controller: _startedOn,
                  label: 'Início *',
                  error: _errors['startedOn'],
                ),
                second: style.dateField(
                  controller: _finishedOn,
                  label: 'Fim',
                  helper: 'Em branco enquanto estiver em andamento.',
                  error: _errors['finishedOn'],
                ),
              ),
              style.section('Valores'),
              ResponsivePair(
                first: TextField(
                  controller: _value,
                  keyboardType: const TextInputType.numberWithOptions(decimal: true),
                  style: style.fieldStyle,
                  decoration: style.decoration(
                    label: 'Valor da causa (R\$)',
                    hint: 'Ex: 15.000,00',
                    error: _errors['caseValue'],
                  ),
                ),
                second: TextField(
                  controller: _percent,
                  keyboardType: const TextInputType.numberWithOptions(decimal: true),
                  style: style.fieldStyle,
                  decoration: style.decoration(
                    label: '% de êxito do contrato',
                    hint: 'Ex: 30',
                    error: _errors['successFeePercent'],
                  ),
                ),
              ),
              if (expectedFee != null)
                Text(
                  'Honorário esperado se ganhar: $expectedFee',
                  style: TextStyle(color: style.theme.primary, fontWeight: FontWeight.w600),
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
