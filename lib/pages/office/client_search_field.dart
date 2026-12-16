import '/features/office/domain/client_search.dart';
import '/features/office/domain/office_models.dart';
import 'package:flutter/material.dart';

import 'office_form_helpers.dart';

/// Campo para achar um cliente pelo nome, CPF/CNPJ ou e-mail e escolher na
/// lista. Só vale o cliente escolhido: texto solto não cria ligação.
class ClientSearchField extends StatefulWidget {
  const ClientSearchField({
    super.key,
    required this.clients,
    required this.initialClientId,
    required this.onChanged,
    this.error,
  });

  final List<Client> clients;
  final int? initialClientId;

  /// [unmatched] é verdadeiro quando há texto digitado que não é um cliente.
  final void Function(int? clientId, {required bool unmatched}) onChanged;
  final String? error;

  @override
  State<ClientSearchField> createState() => _ClientSearchFieldState();
}

class _ClientSearchFieldState extends State<ClientSearchField> {
  late final TextEditingController _text;
  final _focus = FocusNode();
  Client? _selected;

  @override
  void initState() {
    super.initState();
    _selected = widget.clients.where((client) => client.id == widget.initialClientId).firstOrNull;
    _text = TextEditingController(text: _selected?.name ?? '');
  }

  @override
  void dispose() {
    _text.dispose();
    _focus.dispose();
    super.dispose();
  }

  void _select(Client? client) {
    setState(() => _selected = client);
    widget.onChanged(client?.id, unmatched: client == null && _text.text.trim().isNotEmpty);
  }

  void _onTyped(String text) {
    if (_selected != null && _selected!.name == text) return;
    _select(exactClient(widget.clients, text));
  }

  void _clear() {
    _text.clear();
    _select(null);
    _focus.requestFocus();
  }

  Iterable<Client> _options(TextEditingValue value) =>
      // Com um cliente já escolhido, abrir o campo mostra a lista toda.
      _selected != null && _selected!.name == value.text ? widget.clients : searchClients(widget.clients, value.text);

  String? get _helper {
    if (widget.clients.isEmpty) return 'Cadastre clientes na aba Clientes.';
    final text = _text.text.trim();
    if (_selected != null) {
      return _selected!.document == null ? 'Cliente vinculado.' : 'Cliente vinculado · ${_selected!.document}';
    }
    if (text.isEmpty) return 'Opcional. Digite o nome para pesquisar.';
    return searchClients(widget.clients, text).isEmpty ? 'Nenhum cliente encontrado.' : 'Escolha um cliente da lista.';
  }

  @override
  Widget build(BuildContext context) {
    final style = OfficeFormStyle(context);
    final theme = style.theme;
    return LayoutBuilder(
      builder: (context, constraints) => RawAutocomplete<Client>(
        textEditingController: _text,
        focusNode: _focus,
        displayStringForOption: (client) => client.name,
        optionsBuilder: _options,
        onSelected: _select,
        fieldViewBuilder: (context, controller, focusNode, onSubmitted) => TextField(
          controller: controller,
          focusNode: focusNode,
          enabled: widget.clients.isNotEmpty,
          style: style.fieldStyle,
          onChanged: _onTyped,
          onSubmitted: (_) => onSubmitted(),
          decoration: style.decoration(
            label: 'Cliente',
            hint: 'Pesquisar cliente',
            helper: _helper,
            error: widget.error,
            suffix: controller.text.isEmpty
                ? Icon(Icons.search_rounded, color: theme.secondaryText)
                : IconButton(
                    tooltip: 'Tirar o cliente',
                    icon: Icon(Icons.close_rounded, color: theme.secondaryText),
                    onPressed: _clear,
                  ),
          ),
        ),
        optionsViewBuilder: (context, onSelected, options) => Align(
          alignment: Alignment.topLeft,
          child: Material(
            color: theme.secondaryBackground,
            elevation: 6.0,
            clipBehavior: Clip.antiAlias,
            shape: RoundedRectangleBorder(
              side: BorderSide(color: theme.alternate),
              borderRadius: BorderRadius.circular(8.0),
            ),
            child: ConstrainedBox(
              constraints: BoxConstraints(maxHeight: 240.0, maxWidth: constraints.maxWidth),
              child: ListView.builder(
                padding: EdgeInsets.zero,
                shrinkWrap: true,
                itemCount: options.length,
                itemBuilder: (context, index) {
                  final client = options.elementAt(index);
                  final detail = client.document ?? client.email ?? client.phone;
                  return InkWell(
                    onTap: () => onSelected(client),
                    child: Container(
                      color: AutocompleteHighlightedOption.of(context) == index
                          ? theme.primary.withValues(alpha: 0.12)
                          : null,
                      padding: const EdgeInsets.symmetric(horizontal: 16.0, vertical: 10.0),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(client.name, style: TextStyle(color: theme.primaryText)),
                          if (detail != null)
                            Text(detail, style: TextStyle(color: theme.secondaryText, fontSize: 12.0)),
                        ],
                      ),
                    ),
                  );
                },
              ),
            ),
          ),
        ),
      ),
    );
  }
}
