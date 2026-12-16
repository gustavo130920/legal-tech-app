import '/core/theme/status_colors.dart';
import '/features/office/domain/dashboard.dart';
import '/features/office/domain/finance.dart';
import '/features/office/domain/office_formats.dart';
import '/features/office/domain/office_models.dart';
import '/features/office/ui/agenda_view_model.dart';
import '/features/office/ui/finance_view_model.dart';
import '/features/office/ui/office_view_model.dart';
import '/flutter_flow/flutter_flow_theme.dart';
import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';

/// Quantos meses o gráfico do financeiro mostra.
const int dashboardMonths = 6;

/// Aba Painel: visão geral do escritório. Os números vêm das funções de
/// `dashboard.dart`; aqui só se monta a tela.
class DashboardTab extends StatelessWidget {
  const DashboardTab({
    super.key,
    required this.office,
    required this.agenda,
    required this.finance,
    required this.filters,
    required this.onOpenCase,
    required this.onOpenAgenda,
  });

  final OfficeViewModel office;
  final AgendaViewModel agenda;
  final FinanceViewModel finance;

  /// Filtro de área (o mesmo das abas Processos e Kanban).
  final Widget filters;
  final void Function(LegalCase item) onOpenCase;
  final VoidCallback onOpenAgenda;

  @override
  Widget build(BuildContext context) {
    final today = office.today;
    final area = office.areaFilter;
    final estimates = estimateEndDates(office.cases, today, area: area);
    final times = caseTimes(office.cases, today, area: area);
    final gain = summarizeExpectedGain(office.cases, finance.entries, area: area);
    final money = financeOverview(finance.entries, finance.lastMonths(count: dashboardMonths));
    final counts = countAgenda(agenda.items, agenda.today);

    return Center(
      child: ConstrainedBox(
        constraints: const BoxConstraints(maxWidth: 960.0),
        child: ListView(
          padding: const EdgeInsets.fromLTRB(16.0, 16.0, 16.0, 48.0),
          children: [
            _section(context, 'Agenda', Icons.event_note_rounded),
            _agenda(context, counts),
            const SizedBox(height: 24.0),
            _section(context, 'Processos', Icons.gavel_rounded),
            filters,
            const SizedBox(height: 12.0),
            if (office.cases.isEmpty)
              _note(context, 'Nenhum processo cadastrado ainda. Cadastre na aba Processos.')
            else if (times.active.isEmpty && times.finished.isEmpty)
              _note(context, 'Nenhum processo nesta área.')
            else ...[
              _subtitle(context, 'Em andamento (${estimates.length})'),
              if (estimates.isEmpty) _note(context, 'Nenhum processo em andamento.'),
              for (final estimate in estimates) _estimateCard(context, estimate),
              const SizedBox(height: 12.0),
              _subtitle(context, 'Finalizados (${times.finished.length})'),
              if (times.finished.isEmpty)
                _note(context, 'Nenhum processo finalizado. A previsão de fim usa a duração dos finalizados.'),
              for (final time in times.finished) _finishedCard(context, time),
            ],
            const SizedBox(height: 24.0),
            _section(context, 'Ganho esperado', Icons.trending_up_rounded),
            _gain(context, gain),
            const SizedBox(height: 24.0),
            _section(context, 'Financeiro', Icons.account_balance_wallet_rounded),
            _finance(context, money),
          ],
        ),
      ),
    );
  }

  // ------------------------------------------------------------ Peças comuns

  Widget _section(BuildContext context, String title, IconData icon) {
    final theme = FlutterFlowTheme.of(context);
    return Padding(
      padding: const EdgeInsets.only(bottom: 12.0),
      child: Row(
        children: [
          Icon(icon, color: theme.primary, size: 22.0),
          const SizedBox(width: 8.0),
          Expanded(
            child: Text(
              title,
              style: theme.titleMedium.override(
                font: GoogleFonts.plusJakartaSans(fontWeight: FontWeight.bold),
                color: theme.primaryText,
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _subtitle(BuildContext context, String text) {
    final theme = FlutterFlowTheme.of(context);
    return Padding(
      padding: const EdgeInsets.only(bottom: 8.0),
      child: Text(text, style: TextStyle(color: theme.primaryText, fontWeight: FontWeight.w600)),
    );
  }

  Widget _note(BuildContext context, String text, {Color? color}) {
    final theme = FlutterFlowTheme.of(context);
    return Padding(
      padding: const EdgeInsets.only(bottom: 8.0),
      child: Text(text, style: TextStyle(color: color ?? theme.secondaryText, fontSize: 13.0)),
    );
  }

  Widget _box(BuildContext context, {Key? key, required Widget child, VoidCallback? onTap, EdgeInsets? margin}) {
    final theme = FlutterFlowTheme.of(context);
    return Card(
      key: key,
      color: theme.secondaryBackground,
      margin: margin ?? const EdgeInsets.only(bottom: 8.0),
      elevation: 0.0,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(12.0),
        side: BorderSide(color: theme.alternate),
      ),
      child: InkWell(
        borderRadius: BorderRadius.circular(12.0),
        onTap: onTap,
        child: Padding(padding: const EdgeInsets.all(14.0), child: child),
      ),
    );
  }

  /// Linhas lado a lado na tela larga e uma embaixo da outra no celular.
  Widget _responsive(List<Widget> children, {double breakpoint = 520.0}) => LayoutBuilder(
        builder: (context, constraints) {
          if (constraints.maxWidth < breakpoint) return Column(children: children);
          return Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              for (var i = 0; i < children.length; i++) ...[
                if (i > 0) const SizedBox(width: 12.0),
                Expanded(child: children[i]),
              ],
            ],
          );
        },
      );

  Widget _stat(BuildContext context, String label, String value, Color color, {IconData? icon, VoidCallback? onTap}) {
    final theme = FlutterFlowTheme.of(context);
    return _box(
      context,
      key: ValueKey('stat-$label'),
      onTap: onTap,
      child: Row(
        children: [
          if (icon != null) ...[Icon(icon, color: color, size: 20.0), const SizedBox(width: 8.0)],
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(label, style: TextStyle(color: theme.secondaryText)),
                // Valor alto encolhe em vez de quebrar a linha.
                FittedBox(
                  fit: BoxFit.scaleDown,
                  child: Text(value, style: TextStyle(color: color, fontWeight: FontWeight.bold, fontSize: 18.0)),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  // ------------------------------------------------------------ Agenda

  Widget _agenda(BuildContext context, AgendaCounts counts) {
    final theme = FlutterFlowTheme.of(context);
    Color tone(int count, Color color) => count > 0 ? color : theme.secondaryText;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        _responsive([
          _stat(context, 'Atrasados', '${counts.overdue}', tone(counts.overdue, StatusColors.of(context).overdue),
              icon: Icons.warning_amber_rounded, onTap: onOpenAgenda),
          _stat(context, 'Hoje', '${counts.today}', tone(counts.today, StatusColors.of(context).today),
              icon: Icons.today_rounded, onTap: onOpenAgenda),
          _stat(context, 'Próximos 7 dias', '${counts.soon}', tone(counts.soon, StatusColors.of(context).soon),
              icon: Icons.date_range_rounded, onTap: onOpenAgenda),
        ]),
        _note(context, 'Prazos, compromissos e tarefas não concluídos. Toque para abrir a Agenda.'),
      ],
    );
  }

  // ------------------------------------------------------------ Processos

  Widget _areaTag(BuildContext context, String area) {
    final theme = FlutterFlowTheme.of(context);
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 8.0, vertical: 2.0),
      decoration: BoxDecoration(
        color: theme.primary.withValues(alpha: 0.12),
        borderRadius: BorderRadius.circular(6.0),
      ),
      child: Text(area, style: TextStyle(color: theme.primary, fontSize: 12.0)),
    );
  }

  Widget _caseHeader(BuildContext context, LegalCase item) {
    final theme = FlutterFlowTheme.of(context);
    return Row(
      children: [
        Expanded(
          child: Text(item.title, style: TextStyle(color: theme.primaryText, fontWeight: FontWeight.bold)),
        ),
        const SizedBox(width: 8.0),
        _areaTag(context, item.area),
      ],
    );
  }

  Widget _estimateCard(BuildContext context, CaseEstimate estimate) {
    final theme = FlutterFlowTheme.of(context);
    final item = estimate.legalCase;
    final headlineColor =
        !estimate.hasHistory ? theme.secondaryText : (estimate.isPastAverage ? StatusColors.of(context).overdue : theme.primaryText);
    final basis = estimate.basis;
    return _box(
      context,
      onTap: () => onOpenCase(item),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          _caseHeader(context, item),
          const SizedBox(height: 4.0),
          Text(
            'Em andamento há ${describeElapsed(item.startedOn, estimate.today)} · início ${formatDate(item.startedOn)}',
            style: TextStyle(color: theme.secondaryText, fontSize: 13.0),
          ),
          const SizedBox(height: 6.0),
          Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Icon(
                estimate.isPastAverage ? Icons.error_outline_rounded : Icons.flag_outlined,
                size: 16.0,
                color: headlineColor,
              ),
              const SizedBox(width: 6.0),
              Expanded(
                child: Text(estimate.headline, style: TextStyle(color: headlineColor, fontWeight: FontWeight.w600)),
              ),
            ],
          ),
          if (basis != null) ...[
            const SizedBox(height: 4.0),
            Text(
              basis,
              style: TextStyle(
                color: estimate.average!.isFewSamples ? StatusColors.of(context).warning : theme.secondaryText,
                fontSize: 12.0,
              ),
            ),
          ],
        ],
      ),
    );
  }

  Widget _finishedCard(BuildContext context, CaseTime time) {
    final theme = FlutterFlowTheme.of(context);
    final item = time.legalCase;
    return _box(
      context,
      onTap: () => onOpenCase(item),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          _caseHeader(context, item),
          const SizedBox(height: 4.0),
          Text(
            'Durou ${time.label} · ${formatDate(item.startedOn)} a ${formatDate(item.finishedOn!)}',
            style: TextStyle(color: theme.secondaryText, fontSize: 13.0),
          ),
        ],
      ),
    );
  }

  // ------------------------------------------------------------ Ganho esperado

  Widget _gain(BuildContext context, ExpectedGain gain) {
    final without = gain.casesWithoutFee;
    final withoutNote = switch (without) {
      0 => null,
      1 => '1 processo em andamento ficou de fora por não ter valor da causa ou % de êxito.',
      _ => '$without processos em andamento ficaram de fora por não ter valor da causa ou % de êxito.',
    };
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        _note(context, 'Valor da causa × % de êxito dos processos em andamento.'),
        if (gain.isEmpty)
          _note(context, 'Nenhum processo em andamento tem valor da causa e % de êxito preenchidos.')
        else ...[
          for (final row in gain.byArea) _gainRow(context, row),
          if (gain.byArea.length > 1) _gainRow(context, gain.total, highlight: true),
        ],
        if (withoutNote != null) _note(context, withoutNote),
      ],
    );
  }

  Widget _gainRow(BuildContext context, GainTotals row, {bool highlight = false}) {
    final theme = FlutterFlowTheme.of(context);
    final count = row.caseCount == 1 ? '1 processo' : '${row.caseCount} processos';
    Widget value(String label, int cents, Color color) => Padding(
          padding: const EdgeInsets.only(top: 6.0),
          child: Row(
            children: [
              Expanded(child: Text(label, style: TextStyle(color: theme.secondaryText, fontSize: 13.0))),
              Text(formatCents(cents), style: TextStyle(color: color, fontWeight: FontWeight.w600)),
            ],
          ),
        );
    return _box(
      context,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Text(
            '${row.label} · $count',
            style: TextStyle(
              color: highlight ? theme.primary : theme.primaryText,
              fontWeight: FontWeight.bold,
            ),
          ),
          _responsive([
            value('Esperado', row.expectedCents, theme.primaryText),
            value('Já recebido', row.receivedCents, StatusColors.of(context).income),
            value('Falta receber', row.remainingCents, theme.primaryText),
          ], breakpoint: 600.0),
        ],
      ),
    );
  }

  // ------------------------------------------------------------ Financeiro

  Widget _finance(BuildContext context, FinanceOverview money) {
    final theme = FlutterFlowTheme.of(context);
    final balance = money.totals.balanceCents;
    final balanceColor = StatusColors.of(context).balance(balance, theme.primaryText);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        _note(context, 'Últimos $dashboardMonths meses (${money.rangeLabel}).'),
        _responsive([
          _stat(context, 'Recebido', formatCents(money.totals.incomeCents), StatusColors.of(context).income,
              icon: Icons.arrow_downward_rounded),
          _stat(context, 'Despesas', formatCents(money.totals.expenseCents), StatusColors.of(context).expense,
              icon: Icons.arrow_upward_rounded),
          _stat(context, 'Saldo', formatCents(balance), balanceColor, icon: Icons.account_balance_wallet_rounded),
        ]),
        const SizedBox(height: 4.0),
        _box(context, child: _MonthBars(overview: money)),
        if (money.topIncome.isNotEmpty || money.topExpenses.isNotEmpty) ...[
          const SizedBox(height: 4.0),
          _responsive([
            _categories(context, 'Mais recebido', money.topIncome, StatusColors.of(context).income),
            _categories(context, 'Mais gasto', money.topExpenses, StatusColors.of(context).expense),
          ]),
        ],
      ],
    );
  }

  Widget _categories(BuildContext context, String title, List<MapEntry<FinanceCategory, int>> items, Color color) {
    final theme = FlutterFlowTheme.of(context);
    return _box(
      context,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Text(title, style: TextStyle(color: theme.primaryText, fontWeight: FontWeight.w600)),
          if (items.isEmpty)
            Padding(
              padding: const EdgeInsets.only(top: 6.0),
              child: Text('Nada no período.', style: TextStyle(color: theme.secondaryText, fontSize: 13.0)),
            ),
          for (final item in items)
            Padding(
              padding: const EdgeInsets.only(top: 6.0),
              child: Row(
                children: [
                  Expanded(
                    child: Text(item.key.label, style: TextStyle(color: theme.secondaryText, fontSize: 13.0)),
                  ),
                  Text(formatCents(item.value), style: TextStyle(color: color, fontWeight: FontWeight.w600)),
                ],
              ),
            ),
        ],
      ),
    );
  }
}

/// Gráfico de barras simples: recebido (verde) e despesas (vermelho) por mês.
class _MonthBars extends StatelessWidget {
  const _MonthBars({required this.overview});

  final FinanceOverview overview;

  static const double _height = 120.0;

  @override
  Widget build(BuildContext context) {
    final theme = FlutterFlowTheme.of(context);
    final max = overview.maxMonthCents;
    if (max == 0) {
      return Text('Nenhum lançamento nesses meses.', style: TextStyle(color: theme.secondaryText, fontSize: 13.0));
    }

    Widget bar(int cents, Color color) => Flexible(
          child: Container(
            constraints: const BoxConstraints(maxWidth: 18.0),
            height: cents == 0 ? 0.0 : (cents / max * _height).clamp(2.0, _height),
            decoration: BoxDecoration(
              color: color,
              borderRadius: const BorderRadius.vertical(top: Radius.circular(3.0)),
            ),
          ),
        );

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Row(
          crossAxisAlignment: CrossAxisAlignment.end,
          children: [
            for (final month in overview.months)
              Expanded(
                child: Tooltip(
                  message: '${FinanceOverview.shortMonth(month.month)}: '
                      'recebido ${formatCents(month.totals.incomeCents)}, '
                      'despesas ${formatCents(month.totals.expenseCents)}',
                  child: Column(
                    children: [
                      SizedBox(
                        height: _height,
                        child: Row(
                          mainAxisAlignment: MainAxisAlignment.center,
                          crossAxisAlignment: CrossAxisAlignment.end,
                          children: [
                            bar(month.totals.incomeCents, StatusColors.of(context).income),
                            const SizedBox(width: 3.0),
                            bar(month.totals.expenseCents, StatusColors.of(context).expense),
                          ],
                        ),
                      ),
                      const SizedBox(height: 4.0),
                      Text(
                        FinanceOverview.shortMonth(month.month),
                        style: TextStyle(color: theme.secondaryText, fontSize: 12.0),
                      ),
                    ],
                  ),
                ),
              ),
          ],
        ),
        const SizedBox(height: 8.0),
        Wrap(
          spacing: 16.0,
          runSpacing: 4.0,
          children: [
            _legend(theme, 'Recebido', StatusColors.of(context).income),
            _legend(theme, 'Despesas', StatusColors.of(context).expense),
          ],
        ),
      ],
    );
  }

  Widget _legend(FlutterFlowTheme theme, String label, Color color) => Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Container(
              width: 10.0,
              height: 10.0,
              decoration: BoxDecoration(color: color, borderRadius: BorderRadius.circular(2.0))),
          const SizedBox(width: 6.0),
          Text(label, style: TextStyle(color: theme.secondaryText, fontSize: 12.0)),
        ],
      );
}
