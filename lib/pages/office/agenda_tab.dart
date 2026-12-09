import '/features/office/domain/agenda.dart';
import '/features/office/domain/office_models.dart';
import '/features/office/ui/agenda_view_model.dart';
import '/flutter_flow/flutter_flow_theme.dart';
import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';

import 'agenda_form_dialog.dart';

const Color _overdueColor = Color(0xFFEF4444);
const Color _todayColor = Color(0xFFF97316);
const Color _soonColor = Color(0xFF14B8A6);
const Color _doneColor = Color(0xFF64748B);

Color? _statusColor(DueStatus status) => switch (status) {
      DueStatus.overdue => _overdueColor,
      DueStatus.today => _todayColor,
      DueStatus.soon => _soonColor,
      DueStatus.done => _doneColor,
      _ => null,
    };

IconData _kindIcon(AgendaKind kind) => switch (kind) {
      AgendaKind.deadline => Icons.gavel_rounded,
      AgendaKind.appointment => Icons.event_rounded,
      AgendaKind.task => Icons.task_alt_rounded,
    };

/// Aba Agenda: prazos, compromissos e tarefas em lista ou calendário.
class AgendaTab extends StatelessWidget {
  const AgendaTab({
    super.key,
    required this.vm,
    required this.cases,
    required this.onOpen,
    required this.onDelete,
    required this.onToggle,
  });

  final AgendaViewModel vm;
  final List<LegalCase> cases;

  /// Abre o formulário: [item] nulo cria um novo, em [day] se informado.
  final void Function(AgendaItem? item, {DateTime? day}) onOpen;
  final void Function(AgendaItem item) onDelete;
  final void Function(AgendaItem item) onToggle;

  String? _caseTitle(int? id) {
    if (id == null) return null;
    for (final item in cases) {
      if (item.id == id) return item.title;
    }
    return null;
  }

  @override
  Widget build(BuildContext context) {
    return Center(
      child: ConstrainedBox(
        constraints: const BoxConstraints(maxWidth: 960.0),
        child: ListView(
          padding: const EdgeInsets.fromLTRB(16.0, 16.0, 16.0, 96.0),
          children: [
            _toolbar(context),
            const SizedBox(height: 12.0),
            _summary(context),
            const SizedBox(height: 16.0),
            if (vm.view == AgendaView.list) ..._list(context) else ..._calendar(context),
          ],
        ),
      ),
    );
  }

  Widget _toolbar(BuildContext context) {
    final theme = FlutterFlowTheme.of(context);
    final processes = [...cases]..sort((a, b) => a.title.compareTo(b.title));
    return Wrap(
      spacing: 12.0,
      runSpacing: 8.0,
      crossAxisAlignment: WrapCrossAlignment.center,
      children: [
        SegmentedButton<AgendaView>(
          showSelectedIcon: false,
          segments: const [
            ButtonSegment(value: AgendaView.list, label: Text('Lista'), icon: Icon(Icons.view_list_rounded)),
            ButtonSegment(
                value: AgendaView.calendar, label: Text('Calendário'), icon: Icon(Icons.calendar_month_rounded)),
          ],
          selected: {vm.view},
          onSelectionChanged: (selection) => vm.setView(selection.first),
        ),
        FilterChip(
          label: const Text('Mostrar concluídos'),
          selected: vm.showDone,
          onSelected: vm.setShowDone,
          selectedColor: theme.primary.withValues(alpha: 0.2),
          backgroundColor: theme.secondaryBackground,
          labelStyle: TextStyle(color: theme.primaryText),
          side: BorderSide(color: theme.alternate),
        ),
        if (processes.isNotEmpty)
          ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 280.0),
            child: DropdownButton<int?>(
              value: processes.any((item) => item.id == vm.processFilter) ? vm.processFilter : null,
              isExpanded: true,
              dropdownColor: theme.secondaryBackground,
              style: TextStyle(color: theme.primaryText),
              underline: const SizedBox.shrink(),
              items: [
                const DropdownMenuItem<int?>(value: null, child: Text('Todos os processos')),
                for (final item in processes)
                  DropdownMenuItem<int?>(value: item.id, child: Text(item.title, overflow: TextOverflow.ellipsis)),
              ],
              onChanged: vm.setProcessFilter,
            ),
          ),
      ],
    );
  }

  Widget _summary(BuildContext context) {
    final theme = FlutterFlowTheme.of(context);
    Widget pill(String text, int count, Color color) => Container(
          padding: const EdgeInsets.symmetric(horizontal: 10.0, vertical: 6.0),
          decoration: BoxDecoration(
            color: count > 0 ? color.withValues(alpha: 0.12) : theme.secondaryBackground,
            borderRadius: BorderRadius.circular(20.0),
            border: Border.all(color: count > 0 ? color : theme.alternate),
          ),
          child: Text(
            '$text: $count',
            style: TextStyle(
              color: count > 0 ? color : theme.secondaryText,
              fontWeight: FontWeight.w600,
              fontSize: 13.0,
            ),
          ),
        );
    return Wrap(
      spacing: 8.0,
      runSpacing: 8.0,
      children: [
        pill('Atrasados', vm.overdueCount, _overdueColor),
        pill('Hoje', vm.todayCount, _todayColor),
        pill('Próximos $soonDays dias', vm.soonCount, _soonColor),
      ],
    );
  }

  Widget _empty(BuildContext context, String title, String message) {
    final theme = FlutterFlowTheme.of(context);
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 48.0),
      child: Column(
        children: [
          Icon(Icons.event_available_rounded, size: 48.0, color: theme.secondaryText),
          const SizedBox(height: 12.0),
          Text(title, style: TextStyle(color: theme.primaryText, fontWeight: FontWeight.bold, fontSize: 16.0)),
          const SizedBox(height: 4.0),
          Text(message, textAlign: TextAlign.center, style: TextStyle(color: theme.secondaryText)),
        ],
      ),
    );
  }

  List<Widget> _list(BuildContext context) {
    final theme = FlutterFlowTheme.of(context);
    if (vm.items.isEmpty) {
      return [
        _empty(context, 'Agenda vazia', 'Clique em "Novo item" para cadastrar um prazo, compromisso ou tarefa.'),
      ];
    }
    final sections = vm.sections;
    if (sections.isEmpty) {
      return [_empty(context, 'Nada pendente', 'Tudo em dia. Ligue "Mostrar concluídos" para ver o que já foi feito.')];
    }
    return [
      for (final section in sections) ...[
        Padding(
          padding: const EdgeInsets.only(top: 8.0, bottom: 8.0),
          child: Text(
            '${section.title} (${section.items.length})',
            style: theme.titleSmall.override(
              font: GoogleFonts.plusJakartaSans(fontWeight: FontWeight.bold),
              color: _statusColor(section.status) ?? theme.primaryText,
            ),
          ),
        ),
        for (final item in section.items) _itemCard(context, item, showDate: true),
      ],
    ];
  }

  Widget _itemCard(BuildContext context, AgendaItem item, {required bool showDate}) {
    final theme = FlutterFlowTheme.of(context);
    final status = dueStatusOf(item, vm.today);
    final color = _statusColor(status) ?? theme.secondaryText;
    final caseTitle = _caseTitle(item.processId);
    final due = item.dueOn;
    // No calendário os avisos já aparecem uma vez, no título do dia.
    final warnings = item.done || due == null || !showDate ? const <String>[] : dayWarnings(due);

    final when = <String>[
      item.kind.label,
      if (due != null && showDate) formatAgendaDate(due, time: item.time),
      if (due != null && !showDate && item.time != null) 'às ${item.time}',
    ].join(' · ');

    return Card(
      color: theme.secondaryBackground,
      margin: const EdgeInsets.only(bottom: 8.0),
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(12.0),
        side: BorderSide(color: status == DueStatus.overdue ? _overdueColor : theme.alternate),
      ),
      child: InkWell(
        borderRadius: BorderRadius.circular(12.0),
        onTap: () => onOpen(item),
        child: Padding(
          padding: const EdgeInsets.fromLTRB(4.0, 8.0, 4.0, 8.0),
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Checkbox(
                value: item.done,
                activeColor: theme.primary,
                onChanged: (_) => onToggle(item),
              ),
              Expanded(
                child: Padding(
                  padding: const EdgeInsets.only(top: 10.0),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        item.title,
                        style: TextStyle(
                          color: item.done ? theme.secondaryText : theme.primaryText,
                          fontWeight: FontWeight.w600,
                          decoration: item.done ? TextDecoration.lineThrough : null,
                        ),
                      ),
                      const SizedBox(height: 4.0),
                      Wrap(
                        spacing: 8.0,
                        crossAxisAlignment: WrapCrossAlignment.center,
                        children: [
                          Icon(_kindIcon(item.kind), size: 14.0, color: theme.secondaryText),
                          Text(when, style: TextStyle(color: theme.secondaryText, fontSize: 13.0)),
                          if (!item.done && due != null)
                            Text(
                              describeDue(item, vm.today),
                              style: TextStyle(color: color, fontWeight: FontWeight.w600, fontSize: 13.0),
                            ),
                        ],
                      ),
                      if (caseTitle != null)
                        Padding(
                          padding: const EdgeInsets.only(top: 2.0),
                          child: Text('Processo: $caseTitle',
                              style: TextStyle(color: theme.secondaryText, fontSize: 13.0)),
                        ),
                      for (final warning in warnings)
                        Padding(
                          padding: const EdgeInsets.only(top: 2.0),
                          child: Text(warning, style: const TextStyle(color: agendaWarningColor, fontSize: 12.0)),
                        ),
                    ],
                  ),
                ),
              ),
              IconButton(
                tooltip: 'Excluir',
                icon: const Icon(Icons.delete_outline_rounded, color: Colors.redAccent, size: 20.0),
                onPressed: () => onDelete(item),
              ),
            ],
          ),
        ),
      ),
    );
  }

  List<Widget> _calendar(BuildContext context) {
    final theme = FlutterFlowTheme.of(context);
    final days = monthGrid(vm.month);
    final selected = vm.selectedDay;
    final dayItems = vm.itemsOn(selected);
    final warnings = dayWarnings(selected);

    return [
      Row(
        children: [
          IconButton(
            tooltip: 'Mês anterior',
            icon: Icon(Icons.chevron_left_rounded, color: theme.primaryText),
            onPressed: () => vm.changeMonth(-1),
          ),
          Expanded(
            child: Text(
              formatMonth(vm.month),
              textAlign: TextAlign.center,
              style: theme.titleSmall.override(
                font: GoogleFonts.plusJakartaSans(fontWeight: FontWeight.bold),
                color: theme.primaryText,
              ),
            ),
          ),
          IconButton(
            tooltip: 'Próximo mês',
            icon: Icon(Icons.chevron_right_rounded, color: theme.primaryText),
            onPressed: () => vm.changeMonth(1),
          ),
          TextButton(onPressed: vm.goToToday, child: const Text('Hoje')),
        ],
      ),
      Row(
        children: [
          for (final name in weekdayShort)
            Expanded(
              child: Text(name,
                  textAlign: TextAlign.center, style: TextStyle(color: theme.secondaryText, fontSize: 12.0)),
            ),
        ],
      ),
      const SizedBox(height: 4.0),
      for (var week = 0; week < days.length; week += 7)
        Row(children: [for (final day in days.sublist(week, week + 7)) Expanded(child: _dayCell(context, day))]),
      const SizedBox(height: 16.0),
      Text(
        formatAgendaDate(selected),
        style: theme.titleSmall.override(
          font: GoogleFonts.plusJakartaSans(fontWeight: FontWeight.bold),
          color: theme.primaryText,
        ),
      ),
      for (final warning in warnings)
        Padding(
          padding: const EdgeInsets.only(top: 4.0),
          child: Text(warning, style: const TextStyle(color: agendaWarningColor)),
        ),
      const SizedBox(height: 8.0),
      if (dayItems.isEmpty)
        Padding(
          padding: const EdgeInsets.symmetric(vertical: 8.0),
          child: Text('Nada marcado neste dia.', style: TextStyle(color: theme.secondaryText)),
        )
      else
        for (final item in dayItems) _itemCard(context, item, showDate: false),
      Align(
        alignment: Alignment.centerLeft,
        child: TextButton.icon(
          onPressed: () => onOpen(null, day: selected),
          icon: const Icon(Icons.add_rounded),
          label: const Text('Adicionar neste dia'),
        ),
      ),
    ];
  }

  Widget _dayCell(BuildContext context, DateTime day) {
    final theme = FlutterFlowTheme.of(context);
    final inMonth = day.month == vm.month.month;
    final isSelected = day == vm.selectedDay;
    final isToday = day == vm.today;
    final count = vm.itemsOn(day).length;
    final status = vm.statusOn(day);
    final markColor = status == null ? null : (_statusColor(status) ?? theme.secondaryText);
    final nonWorking = isNonWorkingDay(day);
    final holiday = holidayOn(day);

    final textColor = !inMonth
        ? theme.secondaryText.withValues(alpha: 0.4)
        : nonWorking
            ? theme.secondaryText
            : theme.primaryText;

    final cell = InkWell(
      borderRadius: BorderRadius.circular(8.0),
      onTap: () => vm.selectDay(day),
      child: Container(
        height: 52.0,
        margin: const EdgeInsets.all(2.0),
        decoration: BoxDecoration(
          color: isSelected
              ? theme.primary.withValues(alpha: 0.15)
              : (holiday != null && inMonth ? agendaWarningColor.withValues(alpha: 0.08) : null),
          borderRadius: BorderRadius.circular(8.0),
          border: Border.all(
            color: isToday ? theme.primary : (isSelected ? theme.primary.withValues(alpha: 0.5) : Colors.transparent),
            width: isToday ? 1.5 : 1.0,
          ),
        ),
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Text(
              '${day.day}',
              style: TextStyle(color: textColor, fontWeight: isToday ? FontWeight.bold : FontWeight.normal),
            ),
            const SizedBox(height: 2.0),
            if (count > 0)
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 6.0),
                decoration: BoxDecoration(color: markColor, borderRadius: BorderRadius.circular(8.0)),
                child: Text('$count', style: const TextStyle(color: Colors.white, fontSize: 11.0)),
              )
            else
              const SizedBox(height: 14.0),
          ],
        ),
      ),
    );

    return holiday == null ? cell : Tooltip(message: holiday, child: cell);
  }
}
