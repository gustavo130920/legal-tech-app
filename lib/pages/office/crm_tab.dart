import '/core/theme/status_colors.dart';
import '/features/office/domain/crm.dart';
import '/features/office/domain/office_formats.dart';
import '/features/office/domain/office_models.dart';
import '/features/office/ui/crm_view_model.dart';
import '/flutter_flow/flutter_flow_theme.dart';
import 'package:flutter/material.dart';

/// CRM: quem procurou o escritório, em que etapa está e quando falar de novo.
/// Usa o mesmo cadastro de clientes, sem repetir dados.
class CrmTab extends StatelessWidget {
  const CrmTab({
    super.key,
    required this.vm,
    required this.clients,
    required this.onEdit,
    required this.onHistory,
    required this.onStage,
    required this.onNextContact,
    required this.onDelete,
  });

  final CrmViewModel vm;
  final List<Client> clients;
  final void Function(Client client) onEdit;
  final void Function(Client client) onHistory;
  final void Function(Client client, CrmStage stage) onStage;
  final void Function(Client client, DateTime date) onNextContact;
  final void Function(Client client) onDelete;

  @override
  Widget build(BuildContext context) {
    final theme = FlutterFlowTheme.of(context);
    final list = clientsInStage(clients, vm.stage);
    return Center(
      child: ConstrainedBox(
        constraints: const BoxConstraints(maxWidth: 960.0),
        child: ListView(
          padding: const EdgeInsets.fromLTRB(16.0, 16.0, 16.0, 96.0),
          children: [
            Wrap(
              spacing: 8.0,
              runSpacing: 8.0,
              children: [
                for (final stage in <CrmStage?>[null, ...CrmStage.values])
                  _chip(context, '${stage?.label ?? 'Em negociação'} (${clientsInStage(clients, stage).length})',
                      vm.stage == stage, () => vm.setStage(stage)),
              ],
            ),
            const SizedBox(height: 16.0),
            if (list.isEmpty)
              Padding(
                padding: const EdgeInsets.symmetric(vertical: 40.0),
                child: Column(
                  children: [
                    Icon(Icons.handshake_outlined, size: 48.0, color: theme.secondaryText),
                    const SizedBox(height: 12.0),
                    Text(
                      vm.stage == null ? 'Ninguém em negociação' : 'Ninguém nesta etapa',
                      style: TextStyle(color: theme.primaryText, fontWeight: FontWeight.bold, fontSize: 16.0),
                    ),
                    const SizedBox(height: 4.0),
                    Text(
                      'Clique em "Novo atendimento" quando alguém procurar o escritório.',
                      textAlign: TextAlign.center,
                      style: TextStyle(color: theme.secondaryText),
                    ),
                  ],
                ),
              )
            else
              for (final client in list) _card(context, client),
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

  Widget _card(BuildContext context, Client client) {
    final theme = FlutterFlowTheme.of(context);
    final history = vm.interactionsOf(client.id);
    final last = history.firstOrNull;
    final details = [if (client.phone != null) client.phone!, if (client.email != null) client.email!];
    return Card(
      color: theme.secondaryBackground,
      margin: const EdgeInsets.only(bottom: 12.0),
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(12.0),
        side: BorderSide(color: theme.alternate),
      ),
      child: InkWell(
        borderRadius: BorderRadius.circular(12.0),
        onTap: () => onEdit(client),
        child: Padding(
          padding: const EdgeInsets.fromLTRB(16.0, 10.0, 6.0, 8.0),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                children: [
                  Expanded(
                    child: Text(client.name, style: TextStyle(color: theme.primaryText, fontWeight: FontWeight.w600)),
                  ),
                  IconButton(
                    tooltip: 'Excluir ${client.name}',
                    icon: const Icon(Icons.delete_outline_rounded, color: Colors.redAccent, size: 20.0),
                    onPressed: () => onDelete(client),
                  ),
                ],
              ),
              if (details.isNotEmpty)
                Text(details.join('  ·  '), style: TextStyle(color: theme.secondaryText, fontSize: 13.0)),
              if (last != null)
                Padding(
                  padding: const EdgeInsets.only(top: 4.0, right: 10.0),
                  child: Text(
                    'Última conversa: ${last.kind.label}, ${formatDate(last.date)} · ${last.summary}',
                    maxLines: 2,
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(color: theme.secondaryText, fontSize: 13.0),
                  ),
                ),
              const SizedBox(height: 4.0),
              Wrap(
                spacing: 4.0,
                crossAxisAlignment: WrapCrossAlignment.center,
                children: [
                  _stageMenu(context, client),
                  _nextContact(context, client),
                  TextButton.icon(
                    icon: const Icon(Icons.forum_outlined, size: 18.0),
                    label: Text(history.isEmpty ? 'Registrar conversa' : 'Conversas (${history.length})'),
                    onPressed: () => onHistory(client),
                  ),
                ],
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _stageMenu(BuildContext context, Client client) {
    final theme = FlutterFlowTheme.of(context);
    return PopupMenuButton<CrmStage>(
      tooltip: 'Mudar a etapa de ${client.name}',
      enabled: !vm.isSaving,
      color: theme.secondaryBackground,
      initialValue: client.stage,
      onSelected: (stage) {
        if (stage != client.stage) onStage(client, stage);
      },
      itemBuilder: (_) => [
        for (final stage in CrmStage.values)
          PopupMenuItem(value: stage, child: Text(stage.label, style: TextStyle(color: theme.primaryText))),
      ],
      child: Container(
        padding: const EdgeInsets.fromLTRB(10.0, 6.0, 4.0, 6.0),
        decoration: BoxDecoration(
          color: theme.primary.withValues(alpha: 0.12),
          borderRadius: BorderRadius.circular(8.0),
        ),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            Text(client.stage.label, style: TextStyle(color: theme.primaryText, fontWeight: FontWeight.w600)),
            Icon(Icons.arrow_drop_down_rounded, color: theme.primaryText),
          ],
        ),
      ),
    );
  }

  Widget _nextContact(BuildContext context, Client client) {
    final theme = FlutterFlowTheme.of(context);
    final colors = StatusColors.of(context);
    final date = client.nextContactOn;
    final (String label, Color color) = switch (date) {
      null => ('Marcar próximo contato', theme.primary),
      _ when isContactOverdue(client, vm.today) => ('Contato atrasado: ${formatDate(date)}', colors.overdue),
      _ when date == vm.today => ('Falar hoje', colors.today),
      _ => ('Próximo contato: ${formatDate(date)}', theme.secondaryText),
    };
    return TextButton.icon(
      style: TextButton.styleFrom(foregroundColor: color),
      icon: const Icon(Icons.event_rounded, size: 18.0),
      label: Text(label),
      onPressed: () async {
        final picked = await showDatePicker(
          context: context,
          initialDate: date ?? vm.today,
          firstDate: DateTime(2000),
          lastDate: DateTime(2100),
          locale: const Locale('pt', 'BR'),
        );
        if (picked != null && picked != date) onNextContact(client, picked);
      },
    );
  }
}
