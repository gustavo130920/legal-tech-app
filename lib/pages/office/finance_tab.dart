import '/core/theme/status_colors.dart';
import '/features/office/domain/agenda.dart' show monthNames;
import '/features/office/domain/finance.dart';
import '/features/office/domain/office_formats.dart';
import '/features/office/domain/office_models.dart';
import '/features/office/ui/finance_view_model.dart';
import '/flutter_flow/flutter_flow_theme.dart';
import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';

import 'finance_cash_flow.dart';

/// Aba Financeiro: recebimentos e despesas por período, por processo e por
/// cliente, com o fluxo de caixa e os honorários sucumbenciais.
class FinanceTab extends StatelessWidget {
  const FinanceTab({
    super.key,
    required this.vm,
    required this.cases,
    required this.clients,
    required this.onOpen,
    required this.onDelete,
  });

  final FinanceViewModel vm;
  final List<LegalCase> cases;
  final List<Client> clients;

  /// Abre o formulário: [entry] nulo cria um novo lançamento.
  final void Function(FinanceEntry? entry) onOpen;
  final void Function(FinanceEntry entry) onDelete;

  LegalCase? _case(int? id) => id == null ? null : cases.where((item) => item.id == id).firstOrNull;
  Client? _client(int? id) => id == null ? null : clients.where((item) => item.id == id).firstOrNull;

  @override
  Widget build(BuildContext context) {
    return Center(
      child: ConstrainedBox(
        constraints: const BoxConstraints(maxWidth: 960.0),
        child: ListView(
          padding: const EdgeInsets.fromLTRB(16.0, 16.0, 16.0, 96.0),
          children: [
            _periodBar(context),
            const SizedBox(height: 12.0),
            _totals(context),
            const SizedBox(height: 16.0),
            _filters(context),
            const SizedBox(height: 12.0),
            _viewChips(context),
            const SizedBox(height: 12.0),
            ...switch (vm.view) {
              FinanceView.entries => _entries(context),
              FinanceView.cashFlow => [FinanceCashFlow(flow: vm.cashFlow(cases), period: vm.period, today: vm.today)],
              FinanceView.byCase => _byCase(context),
              FinanceView.byClient => _byClient(context),
              FinanceView.lossFees => _lossFees(context),
            },
          ],
        ),
      ),
    );
  }

  // ------------------------------------------------------------ Período

  Widget _periodBar(BuildContext context) {
    final theme = FlutterFlowTheme.of(context);
    final yearly = vm.period.isYear;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Row(
          children: [
            IconButton(
              tooltip: yearly ? 'Ano anterior' : 'Mês anterior',
              icon: Icon(Icons.chevron_left_rounded, color: theme.primaryText),
              onPressed: () => vm.shiftPeriod(-1),
            ),
            Expanded(
              child: TextButton(
                onPressed: () async {
                  final picked = await showFinancePeriodPicker(context, vm.period);
                  if (picked != null) vm.setPeriod(picked);
                },
                child: Text(
                  vm.period.label,
                  textAlign: TextAlign.center,
                  style: theme.titleSmall.override(
                    font: GoogleFonts.plusJakartaSans(fontWeight: FontWeight.bold),
                    color: theme.primaryText,
                  ),
                ),
              ),
            ),
            IconButton(
              tooltip: yearly ? 'Próximo ano' : 'Próximo mês',
              icon: Icon(Icons.chevron_right_rounded, color: theme.primaryText),
              onPressed: () => vm.shiftPeriod(1),
            ),
          ],
        ),
        Wrap(
          alignment: WrapAlignment.center,
          spacing: 8.0,
          runSpacing: 8.0,
          crossAxisAlignment: WrapCrossAlignment.center,
          children: [
            _choice(context, 'Mês', !yearly, () => vm.setYearly(false)),
            _choice(context, 'Ano', yearly, () => vm.setYearly(true)),
            if (!vm.isCurrentPeriod || yearly)
              TextButton(onPressed: vm.goToCurrentMonth, child: const Text('Mês atual')),
          ],
        ),
      ],
    );
  }

  Widget _totals(BuildContext context) {
    final theme = FlutterFlowTheme.of(context);
    final totals = vm.periodTotals(cases);
    final filtered = !vm.filter.isEmpty;
    final cards = [
      _totalCard(context, 'Recebido', totals.incomeCents, StatusColors.of(context).income, Icons.arrow_downward_rounded),
      _totalCard(context, 'Despesas', totals.expenseCents, StatusColors.of(context).expense, Icons.arrow_upward_rounded),
      _totalCard(context, vm.view == FinanceView.cashFlow ? 'Saldo do período' : 'Saldo', totals.balanceCents, StatusColors.of(context).balance(totals.balanceCents, theme.primaryText),
          Icons.account_balance_wallet_rounded),
    ];
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        LayoutBuilder(builder: (context, constraints) {
          if (constraints.maxWidth < 520) {
            return Column(children: [
              for (final card in cards) Padding(padding: const EdgeInsets.only(bottom: 8.0), child: card),
            ]);
          }
          return Row(children: [
            for (var i = 0; i < cards.length; i++) ...[
              if (i > 0) const SizedBox(width: 12.0),
              Expanded(child: cards[i]),
            ],
          ]);
        }),
        if (filtered)
          Text('Totais com os filtros aplicados.', style: TextStyle(color: theme.secondaryText, fontSize: 12.0)),
      ],
    );
  }

  Widget _totalCard(BuildContext context, String label, int cents, Color color, IconData icon) {
    final theme = FlutterFlowTheme.of(context);
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 14.0, vertical: 12.0),
      decoration: BoxDecoration(
        color: theme.secondaryBackground,
        borderRadius: BorderRadius.circular(12.0),
        border: Border.all(color: theme.alternate),
      ),
      child: Row(
        children: [
          Icon(icon, color: color, size: 20.0),
          const SizedBox(width: 8.0),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(label, style: TextStyle(color: theme.secondaryText)),
                // Valor alto encolhe em vez de quebrar a linha.
                FittedBox(
                  fit: BoxFit.scaleDown,
                  child: Text(formatCents(cents), style: TextStyle(color: color, fontWeight: FontWeight.bold, fontSize: 16.0)),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  // ------------------------------------------------------------ Filtros

  Widget _choice(BuildContext context, String label, bool selected, VoidCallback onTap) {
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

  Widget _dropdown<T>(
    BuildContext context, {
    required T? value,
    required String allLabel,
    required List<(T, String)> options,
    required ValueChanged<T?> onChanged,
  }) {
    final theme = FlutterFlowTheme.of(context);
    return ConstrainedBox(
      constraints: const BoxConstraints(maxWidth: 280.0),
      child: DropdownButton<T?>(
        value: options.any((option) => option.$1 == value) ? value : null,
        isExpanded: true,
        dropdownColor: theme.secondaryBackground,
        style: TextStyle(color: theme.primaryText),
        underline: const SizedBox.shrink(),
        items: [
          DropdownMenuItem<T?>(value: null, child: Text(allLabel)),
          for (final option in options)
            DropdownMenuItem<T?>(value: option.$1, child: Text(option.$2, overflow: TextOverflow.ellipsis)),
        ],
        onChanged: onChanged,
      ),
    );
  }

  Widget _filters(BuildContext context) {
    final filter = vm.filter;
    final processes = [...cases]..sort((a, b) => a.title.compareTo(b.title));
    final sortedClients = [...clients]..sort((a, b) => a.name.compareTo(b.name));
    return Wrap(
      spacing: 8.0,
      runSpacing: 8.0,
      crossAxisAlignment: WrapCrossAlignment.center,
      children: [
        if (vm.hasKindFilter) ...[
          _choice(context, 'Tudo', filter.kind == null, () => vm.setKindFilter(null)),
          _choice(context, 'Recebimentos', filter.kind == FinanceKind.income, () => vm.setKindFilter(FinanceKind.income)),
          _choice(context, 'Despesas', filter.kind == FinanceKind.expense, () => vm.setKindFilter(FinanceKind.expense)),
        ],
        if (processes.isNotEmpty)
          _dropdown<int>(
            context,
            value: filter.processId,
            allLabel: 'Todos os processos',
            options: [for (final item in processes) (item.id, item.title)],
            onChanged: vm.setProcessFilter,
          ),
        if (sortedClients.isNotEmpty)
          _dropdown<int>(
            context,
            value: filter.clientId,
            allLabel: 'Todos os clientes',
            options: [for (final client in sortedClients) (client.id, client.name)],
            onChanged: vm.setClientFilter,
          ),
        if (!filter.isEmpty) TextButton(onPressed: vm.clearFilters, child: const Text('Limpar filtros')),
      ],
    );
  }

  Widget _viewChips(BuildContext context) => Wrap(
        spacing: 8.0,
        runSpacing: 8.0,
        children: [
          _choice(context, 'Lançamentos', vm.view == FinanceView.entries, () => vm.setView(FinanceView.entries)),
          _choice(context, 'Fluxo de caixa', vm.view == FinanceView.cashFlow, () => vm.setView(FinanceView.cashFlow)),
          _choice(context, 'Por processo', vm.view == FinanceView.byCase, () => vm.setView(FinanceView.byCase)),
          _choice(context, 'Por cliente', vm.view == FinanceView.byClient, () => vm.setView(FinanceView.byClient)),
          _choice(context, 'Sucumbenciais', vm.view == FinanceView.lossFees, () => vm.setView(FinanceView.lossFees)),
        ],
      );

  // ------------------------------------------------------------ Listas

  Widget _empty(BuildContext context, String title, String message) {
    final theme = FlutterFlowTheme.of(context);
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 40.0),
      child: Column(
        children: [
          Icon(Icons.account_balance_wallet_outlined, size: 48.0, color: theme.secondaryText),
          const SizedBox(height: 12.0),
          Text(title,
              textAlign: TextAlign.center,
              style: TextStyle(color: theme.primaryText, fontWeight: FontWeight.bold, fontSize: 16.0)),
          const SizedBox(height: 4.0),
          Text(message, textAlign: TextAlign.center, style: TextStyle(color: theme.secondaryText)),
        ],
      ),
    );
  }

  Widget _card(BuildContext context, {required Widget child, VoidCallback? onTap}) {
    final theme = FlutterFlowTheme.of(context);
    return Card(
      color: theme.secondaryBackground,
      margin: const EdgeInsets.only(bottom: 8.0),
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(12.0),
        side: BorderSide(color: theme.alternate),
      ),
      child: InkWell(
        borderRadius: BorderRadius.circular(12.0),
        onTap: onTap,
        child: Padding(padding: const EdgeInsets.fromLTRB(14.0, 10.0, 4.0, 10.0), child: child),
      ),
    );
  }

  List<Widget> _entries(BuildContext context) {
    if (vm.entries.isEmpty) {
      return [
        _empty(context, 'Nenhum lançamento',
            'Clique em "Novo lançamento" para registrar um pagamento do cliente ou uma despesa.'),
      ];
    }
    final list = vm.visibleEntries(cases);
    if (list.isEmpty) {
      return [_empty(context, 'Nada neste período', 'Mude o mês, o ano ou os filtros.')];
    }
    return [for (final entry in list) _entryCard(context, entry)];
  }

  Widget _entryCard(BuildContext context, FinanceEntry entry) {
    final theme = FlutterFlowTheme.of(context);
    final color = entry.isIncome ? StatusColors.of(context).income : StatusColors.of(context).expense;
    final legalCase = _case(entry.processId);
    final client = _client(entry.clientId ?? legalCase?.clientId);
    final details = <String>[
      entry.category.label,
      formatDate(entry.date),
      if (legalCase != null) 'Processo: ${legalCase.title}',
      if (client != null) 'Cliente: ${client.name}',
    ];

    return _card(
      context,
      onTap: () => onOpen(entry),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Padding(
            padding: const EdgeInsets.only(top: 2.0, right: 10.0),
            child: Icon(
              entry.isIncome ? Icons.arrow_downward_rounded : Icons.arrow_upward_rounded,
              color: color,
              size: 20.0,
              semanticLabel: entry.kind.label,
            ),
          ),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(entry.description, style: TextStyle(color: theme.primaryText, fontWeight: FontWeight.w600)),
                const SizedBox(height: 2.0),
                Text(
                  '${entry.isIncome ? '+' : '-'} ${formatCents(entry.amountCents)}',
                  style: TextStyle(color: color, fontWeight: FontWeight.bold),
                ),
                const SizedBox(height: 2.0),
                Text(details.join('  ·  '), style: TextStyle(color: theme.secondaryText, fontSize: 13.0)),
              ],
            ),
          ),
          IconButton(
            tooltip: 'Excluir lançamento',
            icon: const Icon(Icons.delete_outline_rounded, color: Colors.redAccent, size: 20.0),
            onPressed: () => onDelete(entry),
          ),
        ],
      ),
    );
  }

  Widget _figures(BuildContext context, List<(String, String, Color?)> figures) {
    final theme = FlutterFlowTheme.of(context);
    return Wrap(
      spacing: 16.0,
      runSpacing: 4.0,
      children: [
        for (final (label, value, color) in figures)
          Text.rich(TextSpan(children: [
            TextSpan(text: '$label: ', style: TextStyle(color: theme.secondaryText, fontSize: 13.0)),
            TextSpan(
              text: value,
              style: TextStyle(color: color ?? theme.primaryText, fontWeight: FontWeight.w600, fontSize: 13.0),
            ),
          ])),
      ],
    );
  }

  Widget _summaryTitle(BuildContext context, String text) {
    final theme = FlutterFlowTheme.of(context);
    return Text(text, style: TextStyle(color: theme.primaryText, fontWeight: FontWeight.w600));
  }

  Widget _allTimeNote(BuildContext context) {
    final theme = FlutterFlowTheme.of(context);
    return Padding(
      padding: const EdgeInsets.only(bottom: 8.0),
      child: Text(
        'Soma de todos os lançamentos, desde o primeiro (não só do período).',
        style: TextStyle(color: theme.secondaryText, fontSize: 12.0),
      ),
    );
  }

  List<Widget> _byCase(BuildContext context) {
    final theme = FlutterFlowTheme.of(context);
    final list = vm.caseSummaries(cases);
    if (list.isEmpty) {
      return [
        _empty(context, 'Nenhum processo com valores',
            'Ligue lançamentos a um processo, ou informe valor da causa e % de êxito no processo.'),
      ];
    }
    return [
      _allTimeNote(context),
      for (final summary in list)
        _card(
          context,
          child: Padding(
            padding: const EdgeInsets.only(right: 10.0),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                _summaryTitle(context, summary.legalCase.title),
                const SizedBox(height: 4.0),
                _figures(context, [
                  ('Recebido', formatCents(summary.receivedCents), StatusColors.of(context).income),
                  ('Gasto', formatCents(summary.spentCents), StatusColors.of(context).expense),
                  ('Saldo', formatCents(summary.balanceCents), StatusColors.of(context).balance(summary.balanceCents, theme.primaryText)),
                  if (summary.expectedFeeCents != null)
                    ('Honorário esperado', formatCents(summary.expectedFeeCents!), null),
                  if (summary.feeRemainingCents case final rest? when rest > 0)
                    ('Falta receber', formatCents(rest), null),
                ]),
              ],
            ),
          ),
        ),
    ];
  }

  List<Widget> _lossFees(BuildContext context) {
    final colors = StatusColors.of(context);
    final summary = vm.lossFees(cases);
    if (summary.isEmpty) {
      return [
        _empty(context, 'Nenhum honorário sucumbencial',
            'Abra o processo e informe o valor usado na conta e a porcentagem, de 5% a 15%.'),
      ];
    }
    List<(String, String, Color?)> figures(int? expected, int received, int remaining) => [
          if (expected != null) ('Esperado', formatCents(expected), null),
          ('Recebido', formatCents(received), colors.income),
          if (remaining > 0) ('Falta receber', formatCents(remaining), null),
        ];
    Widget card(String title, String? detail, List<(String, String, Color?)> values) => _card(
          context,
          child: Padding(
            padding: const EdgeInsets.only(right: 10.0),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                _summaryTitle(context, title),
                if (detail != null)
                  Text(detail,
                      style: TextStyle(color: FlutterFlowTheme.of(context).secondaryText, fontSize: 13.0)),
                const SizedBox(height: 4.0),
                _figures(context, values),
              ],
            ),
          ),
        );
    return [
      _allTimeNote(context),
      card('Total', null, figures(summary.expectedCents, summary.receivedCents, summary.remainingCents)),
      for (final item in summary.items)
        card(
          item.legalCase.title,
          item.expectedCents == null
              ? 'Sem valor e porcentagem no processo'
              : '${formatPercent(item.legalCase.lossFeePercent!)} de ${formatCents(item.legalCase.lossFeeBaseCents!)}',
          figures(item.expectedCents, item.receivedCents, item.remainingCents),
        ),
      if (summary.unlinkedCents > 0)
        card('Sem processo vinculado', null, figures(null, summary.unlinkedCents, 0)),
    ];
  }

  List<Widget> _byClient(BuildContext context) {
    final theme = FlutterFlowTheme.of(context);
    final list = vm.clientSummaries(cases, clients);
    if (list.isEmpty) {
      return [
        _empty(context, 'Nenhum cliente com valores', 'Ligue lançamentos a um cliente ou a um processo dele.'),
      ];
    }
    return [
      _allTimeNote(context),
      for (final summary in list)
        _card(
          context,
          child: Padding(
            padding: const EdgeInsets.only(right: 10.0),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                _summaryTitle(context, summary.client.name),
                const SizedBox(height: 4.0),
                _figures(context, [
                  ('Recebido', formatCents(summary.totals.incomeCents), StatusColors.of(context).income),
                  ('Gasto', formatCents(summary.totals.expenseCents), StatusColors.of(context).expense),
                  ('Saldo', formatCents(summary.totals.balanceCents),
                      StatusColors.of(context).balance(summary.totals.balanceCents, theme.primaryText)),
                  if (summary.expectedFeeCents != null)
                    ('Honorário esperado', formatCents(summary.expectedFeeCents!), null),
                ]),
              ],
            ),
          ),
        ),
    ];
  }
}

/// Escolha de mês e ano (ou do ano todo).
Future<FinancePeriod?> showFinancePeriodPicker(BuildContext context, FinancePeriod current) {
  return showDialog<FinancePeriod>(
    context: context,
    builder: (_) => _PeriodPicker(current: current),
  );
}

class _PeriodPicker extends StatefulWidget {
  const _PeriodPicker({required this.current});

  final FinancePeriod current;

  @override
  State<_PeriodPicker> createState() => _PeriodPickerState();
}

class _PeriodPickerState extends State<_PeriodPicker> {
  late int _year = widget.current.year;

  @override
  Widget build(BuildContext context) {
    final theme = FlutterFlowTheme.of(context);
    return AlertDialog(
      backgroundColor: theme.secondaryBackground,
      title: Row(
        children: [
          IconButton(
            tooltip: 'Ano anterior',
            icon: Icon(Icons.chevron_left_rounded, color: theme.primaryText),
            onPressed: () => setState(() => _year--),
          ),
          Expanded(
            child: Text('$_year',
                textAlign: TextAlign.center,
                style: TextStyle(color: theme.primaryText, fontWeight: FontWeight.bold)),
          ),
          IconButton(
            tooltip: 'Próximo ano',
            icon: Icon(Icons.chevron_right_rounded, color: theme.primaryText),
            onPressed: () => setState(() => _year++),
          ),
        ],
      ),
      content: SizedBox(
        width: 320.0,
        child: Wrap(
          spacing: 8.0,
          runSpacing: 8.0,
          alignment: WrapAlignment.center,
          children: [
            for (var month = 1; month <= 12; month++)
              ChoiceChip(
                label: Text(monthNames[month - 1].substring(0, 3)),
                selected: !widget.current.isYear && widget.current.year == _year && widget.current.month == month,
                onSelected: (_) => Navigator.pop(context, FinancePeriod.month(_year, month)),
              ),
          ],
        ),
      ),
      actions: [
        TextButton(onPressed: () => Navigator.pop(context), child: const Text('Cancelar')),
        TextButton(
          onPressed: () => Navigator.pop(context, FinancePeriod.year(_year)),
          child: Text('Ano todo de $_year'),
        ),
      ],
    );
  }
}
