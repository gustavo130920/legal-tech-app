import '/flutter_flow/flutter_flow_theme.dart';
import 'package:flutter/material.dart';

/// Partes da Gestão do escritório, na ordem em que aparecem no menu.
enum OfficeSection {
  dashboard('Painel', Icons.space_dashboard_rounded),
  cases('Processos', Icons.gavel_rounded),
  kanban('Kanban', Icons.view_kanban_rounded),
  agenda('Agenda', Icons.event_note_rounded),
  publications('Publicações', Icons.newspaper_rounded),
  finance('Financeiro', Icons.account_balance_wallet_rounded),
  clients('Clientes', Icons.people_alt_rounded),
  crm('CRM', Icons.handshake_rounded),
  contacts('Contatos', Icons.contacts_rounded);

  const OfficeSection(this.label, this.icon);

  final String label;
  final IconData icon;
}

/// Menu lateral da Gestão. Fica fixo à esquerda na tela larga e abre pelo
/// botão de menu no celular.
class OfficeSideMenu extends StatelessWidget {
  const OfficeSideMenu({
    super.key,
    required this.current,
    required this.onSelected,
    this.counts = const {},
    this.overdue = const {},
  });

  static const double width = 220.0;

  final OfficeSection current;
  final void Function(OfficeSection section) onSelected;

  /// Quantidade mostrada ao lado do nome. Ex: Processos 3.
  final Map<OfficeSection, int> counts;

  /// Atrasados de cada seção, em vermelho.
  final Map<OfficeSection, int> overdue;

  @override
  Widget build(BuildContext context) {
    final theme = FlutterFlowTheme.of(context);
    return Material(
      color: theme.secondaryBackground,
      child: ListView(
        padding: const EdgeInsets.symmetric(horizontal: 12.0, vertical: 16.0),
        children: [for (final section in OfficeSection.values) _item(context, section)],
      ),
    );
  }

  Widget _item(BuildContext context, OfficeSection section) {
    final theme = FlutterFlowTheme.of(context);
    final selected = section == current;
    final count = counts[section];
    final late = overdue[section] ?? 0;
    return Padding(
      padding: const EdgeInsets.only(bottom: 4.0),
      child: Semantics(
        selected: selected,
        button: true,
        child: InkWell(
          borderRadius: BorderRadius.circular(8.0),
          onTap: () => onSelected(section),
          child: Ink(
            padding: const EdgeInsets.symmetric(horizontal: 12.0, vertical: 12.0),
            decoration: BoxDecoration(
              color: selected ? theme.primary.withValues(alpha: 0.12) : null,
              borderRadius: BorderRadius.circular(8.0),
            ),
            child: Row(
              children: [
                Icon(section.icon, size: 20.0, color: selected ? theme.primary : theme.secondaryText),
                const SizedBox(width: 12.0),
                Expanded(
                  child: Text(
                    section.label,
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(
                      color: selected ? theme.primaryText : theme.secondaryText,
                      fontWeight: selected ? FontWeight.bold : FontWeight.w500,
                    ),
                  ),
                ),
                if (count != null) Text('$count', style: TextStyle(color: theme.secondaryText, fontSize: 13.0)),
                if (late > 0)
                  Container(
                    padding: const EdgeInsets.symmetric(horizontal: 6.0, vertical: 1.0),
                    decoration: BoxDecoration(color: theme.error, borderRadius: BorderRadius.circular(10.0)),
                    child: Text(
                      '$late',
                      semanticsLabel: '$late atrasados',
                      style: const TextStyle(color: Colors.white, fontSize: 12.0),
                    ),
                  ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
