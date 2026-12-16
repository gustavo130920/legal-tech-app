import '/core/theme/status_colors.dart';
import '/features/office/domain/agenda.dart' show monthNames;
import '/features/office/domain/cash_flow.dart';
import '/features/office/domain/finance.dart';
import '/features/office/domain/office_formats.dart';
import '/flutter_flow/flutter_flow_theme.dart';
import 'package:flutter/material.dart';

/// Fluxo de caixa do período: saldo anterior, cada dia (ou mês) com
/// movimento e saldo final. Na tela estreita cada linha vira um bloco.
class FinanceCashFlow extends StatelessWidget {
  const FinanceCashFlow({super.key, required this.flow, required this.period, required this.today});

  final CashFlow flow;
  final FinancePeriod period;
  final DateTime today;

  String _dateLabel(DateTime date) {
    if (!period.isYear) return formatDate(date);
    final name = monthNames[date.month - 1];
    return '${name[0].toUpperCase()}${name.substring(1)}';
  }

  @override
  Widget build(BuildContext context) {
    final theme = FlutterFlowTheme.of(context);
    final small = TextStyle(color: theme.secondaryText, fontSize: 12.0);
    final hasFuture = flow.rows.any((row) => row.date.isAfter(today));
    return LayoutBuilder(builder: (context, constraints) {
      final wide = constraints.maxWidth >= 600;
      return Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Container(
            decoration: BoxDecoration(
              color: theme.secondaryBackground,
              borderRadius: BorderRadius.circular(12.0),
              border: Border.all(color: theme.alternate),
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                _edgeRow(context, 'Saldo anterior', flow.openingCents),
                Divider(height: 1.0, color: theme.alternate),
                if (flow.rows.isEmpty)
                  Padding(
                    padding: const EdgeInsets.all(20.0),
                    child: Text('Nenhuma entrada ou saída neste período.',
                        textAlign: TextAlign.center, style: TextStyle(color: theme.secondaryText)),
                  )
                else if (wide)
                  _line(context, [
                    for (final title in [period.isYear ? 'Mês' : 'Dia', 'Entradas', 'Saídas', 'Saldo']) Text(title, style: small),
                  ]),
                for (final row in flow.rows) wide ? _wideRow(context, row) : _narrowRow(context, row),
                Divider(height: 1.0, color: theme.alternate),
                _edgeRow(context, 'Saldo final', flow.closingCents),
              ],
            ),
          ),
          const SizedBox(height: 8.0),
          Text(
            'O saldo anterior soma tudo o que foi lançado antes do período.'
            '${hasFuture ? ' Lançamentos com data futura já entram na conta.' : ''}',
            style: small,
          ),
        ],
      );
    });
  }

  Widget _money(int cents, Color color, {bool bold = false}) => Text(
        formatCents(cents),
        style: TextStyle(color: color, fontWeight: bold ? FontWeight.bold : FontWeight.w500),
      );

  Color _balanceColor(BuildContext context, int cents) =>
      StatusColors.of(context).balance(cents, FlutterFlowTheme.of(context).primaryText);

  Widget _edgeRow(BuildContext context, String label, int cents) {
    final theme = FlutterFlowTheme.of(context);
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 14.0, vertical: 12.0),
      child: Row(
        children: [
          Text(label, style: TextStyle(color: theme.primaryText, fontWeight: FontWeight.w600)),
          const SizedBox(width: 12.0),
          Expanded(
            child: FittedBox(
              fit: BoxFit.scaleDown,
              alignment: Alignment.centerRight,
              child: _money(cents, _balanceColor(context, cents), bold: true),
            ),
          ),
        ],
      ),
    );
  }

  /// Linha em quatro colunas; a primeira à esquerda e os valores à direita.
  Widget _line(BuildContext context, List<Widget> cells) => Padding(
        padding: const EdgeInsets.symmetric(horizontal: 14.0, vertical: 8.0),
        child: Row(
          children: [
            for (var i = 0; i < cells.length; i++)
              Expanded(
                child: FittedBox(
                  fit: BoxFit.scaleDown,
                  alignment: i == 0 ? Alignment.centerLeft : Alignment.centerRight,
                  child: cells[i],
                ),
              ),
          ],
        ),
      );

  Widget _wideRow(BuildContext context, CashFlowRow row) {
    final theme = FlutterFlowTheme.of(context);
    final colors = StatusColors.of(context);
    Widget amount(int cents, Color color) =>
        cents == 0 ? Text('-', style: TextStyle(color: theme.secondaryText)) : _money(cents, color);
    return _line(context, [
      Text(_dateLabel(row.date), style: TextStyle(color: theme.primaryText)),
      amount(row.totals.incomeCents, colors.income),
      amount(row.totals.expenseCents, colors.expense),
      _money(row.balanceCents, _balanceColor(context, row.balanceCents), bold: true),
    ]);
  }

  Widget _narrowRow(BuildContext context, CashFlowRow row) {
    final theme = FlutterFlowTheme.of(context);
    final colors = StatusColors.of(context);
    final label = TextStyle(color: theme.secondaryText, fontSize: 13.0);
    Widget figure(String name, int cents, Color color) => Wrap(
          children: [Text('$name: ', style: label), _money(cents, color)],
        );
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 14.0, vertical: 8.0),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(_dateLabel(row.date), style: TextStyle(color: theme.primaryText, fontWeight: FontWeight.w600)),
          const SizedBox(height: 2.0),
          Wrap(
            spacing: 14.0,
            runSpacing: 2.0,
            children: [
              if (row.totals.incomeCents > 0) figure('Entradas', row.totals.incomeCents, colors.income),
              if (row.totals.expenseCents > 0) figure('Saídas', row.totals.expenseCents, colors.expense),
              figure('Saldo', row.balanceCents, _balanceColor(context, row.balanceCents)),
            ],
          ),
        ],
      ),
    );
  }
}
