import '/features/office/domain/contacts.dart';
import '/features/office/domain/office_models.dart';
import '/features/office/ui/crm_view_model.dart';
import '/flutter_flow/flutter_flow_theme.dart';
import 'package:flutter/material.dart';

/// Contatos: clientes e as outras pessoas do escritório em uma lista só. O
/// cliente abre o próprio cadastro; nada é copiado.
class ContactsTab extends StatelessWidget {
  const ContactsTab({
    super.key,
    required this.vm,
    required this.clients,
    required this.cases,
    required this.searchField,
    required this.onOpenClient,
    required this.onOpenContact,
    required this.onDelete,
  });

  final CrmViewModel vm;
  final List<Client> clients;
  final List<LegalCase> cases;
  final Widget searchField;
  final void Function(Client client) onOpenClient;
  final void Function(Contact contact) onOpenContact;
  final void Function(Contact contact) onDelete;

  @override
  Widget build(BuildContext context) {
    final theme = FlutterFlowTheme.of(context);
    final list = vm.directory(clients);
    // Só mostra os tipos que existem, para a fileira não ficar comprida.
    final roles = ContactRole.values.where((role) => vm.contacts.any((contact) => contact.role == role));
    final empty = clients.isEmpty && vm.contacts.isEmpty;
    return Center(
      child: ConstrainedBox(
        constraints: const BoxConstraints(maxWidth: 960.0),
        child: ListView(
          padding: const EdgeInsets.fromLTRB(16.0, 16.0, 16.0, 96.0),
          children: [
            searchField,
            const SizedBox(height: 12.0),
            Wrap(
              spacing: 8.0,
              runSpacing: 8.0,
              children: [
                _chip(context, 'Todos', vm.filter == DirectoryFilter.all, () => vm.setFilter(DirectoryFilter.all)),
                _chip(context, 'Clientes e atendimentos', vm.filter == DirectoryFilter.clients,
                    () => vm.setFilter(DirectoryFilter.clients)),
                for (final role in roles)
                  _chip(context, role.label, vm.filter == DirectoryFilter.others && vm.role == role,
                      () => vm.setFilter(DirectoryFilter.others, role: role)),
              ],
            ),
            const SizedBox(height: 16.0),
            if (list.isEmpty)
              Padding(
                padding: const EdgeInsets.symmetric(vertical: 40.0),
                child: Column(
                  children: [
                    Icon(Icons.contacts_outlined, size: 48.0, color: theme.secondaryText),
                    const SizedBox(height: 12.0),
                    Text(empty ? 'Nenhum contato' : 'Nenhum contato encontrado',
                        style: TextStyle(color: theme.primaryText, fontWeight: FontWeight.bold, fontSize: 16.0)),
                    const SizedBox(height: 4.0),
                    Text(
                      empty
                          ? 'Clique em "Novo contato" para guardar peritos, testemunhas e outros advogados.'
                          : 'Mude a busca ou o filtro.',
                      textAlign: TextAlign.center,
                      style: TextStyle(color: theme.secondaryText),
                    ),
                  ],
                ),
              )
            else
              for (final entry in list) _card(context, entry),
          ],
        ),
      ),
    );
  }

  Widget _chip(BuildContext context, String label, bool selected, VoidCallback onTap) {
    final theme = FlutterFlowTheme.of(context);
    return ChoiceChip(
      label: Text(label),
      selected: selected,
      onSelected: (_) => onTap(),
      selectedColor: theme.primary,
      backgroundColor: theme.secondaryBackground,
      labelStyle: TextStyle(color: selected ? Colors.white : theme.primaryText),
      side: BorderSide(color: selected ? theme.primary : theme.alternate),
    );
  }

  Widget _card(BuildContext context, DirectoryEntry entry) {
    final theme = FlutterFlowTheme.of(context);
    final contact = entry.contact;
    final client = entry.client;
    final legalCase =
        contact?.processId == null ? null : cases.where((item) => item.id == contact!.processId).firstOrNull;
    final details = [
      if (client != null) client.stage.isOpen ? 'Em negociação' : client.stage.label,
      if (contact != null) contact.role.label,
      if (contact?.organization != null) contact!.organization!,
      if (entry.phone != null) entry.phone!,
      if (entry.email != null) entry.email!,
      if (legalCase != null) 'Processo: ${legalCase.title}',
    ];
    return Card(
      color: theme.secondaryBackground,
      margin: const EdgeInsets.only(bottom: 8.0),
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(12.0),
        side: BorderSide(color: theme.alternate),
      ),
      child: ListTile(
        onTap: () => client != null ? onOpenClient(client) : onOpenContact(contact!),
        leading: CircleAvatar(
          backgroundColor: theme.primary.withValues(alpha: 0.15),
          child: Text(
            entry.name.trim().isEmpty ? '?' : entry.name.trim()[0].toUpperCase(),
            style: TextStyle(color: theme.primary, fontWeight: FontWeight.bold),
          ),
        ),
        title: Text(entry.name, style: TextStyle(color: theme.primaryText, fontWeight: FontWeight.w600)),
        subtitle: Text(details.join('  ·  '), style: TextStyle(color: theme.secondaryText)),
        trailing: contact == null
            ? null
            : IconButton(
                tooltip: 'Excluir contato',
                icon: const Icon(Icons.delete_outline_rounded, color: Colors.redAccent, size: 20.0),
                onPressed: () => onDelete(contact),
              ),
      ),
    );
  }
}
