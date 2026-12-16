import 'office_formats.dart';
import 'office_models.dart';

/// Tipo de item da agenda.
enum AgendaKind {
  deadline('deadline', 'Prazo'),
  appointment('appointment', 'Compromisso'),
  task('task', 'Tarefa');

  const AgendaKind(this.code, this.label);

  /// Valor gravado no banco.
  final String code;

  /// Nome mostrado na tela.
  final String label;

  static AgendaKind fromCode(String code) =>
      values.firstWhere((kind) => kind.code == code, orElse: () => AgendaKind.task);
}

/// Prazo, compromisso ou tarefa. A data é sempre a que o advogado digitou.
class AgendaItem {
  const AgendaItem({
    required this.id,
    required this.kind,
    required this.title,
    this.dueOn,
    this.time,
    this.processId,
    this.notes,
    this.done = false,
  });

  final int id;
  final AgendaKind kind;
  final String title;

  /// Data final do prazo, dia do compromisso ou data da tarefa (opcional só
  /// na tarefa).
  final DateTime? dueOn;

  /// Hora no formato "HH:mm", quando informada.
  final String? time;
  final int? processId;
  final String? notes;
  final bool done;

  AgendaItem withDone(bool value) => AgendaItem(
        id: id,
        kind: kind,
        title: title,
        dueOn: dueOn,
        time: time,
        processId: processId,
        notes: notes,
        done: value,
      );
}

/// Dados de um item antes de salvar (sem id).
class AgendaItemInput {
  const AgendaItemInput({
    required this.kind,
    required this.title,
    this.dueOn,
    this.time,
    this.processId,
    this.notes,
    this.done = false,
  });

  final AgendaKind kind;
  final String title;
  final DateTime? dueOn;
  final String? time;
  final int? processId;
  final String? notes;
  final bool done;
}

/// Situação do item em relação a hoje.
enum DueStatus { overdue, today, soon, later, noDate, done }

/// Quantos dias à frente contam como "próximos dias".
const int soonDays = 7;

DueStatus dueStatusOf(AgendaItem item, DateTime today) {
  if (item.done) return DueStatus.done;
  final due = item.dueOn;
  if (due == null) return DueStatus.noDate;
  final days = daysBetween(today, due);
  if (days < 0) return DueStatus.overdue;
  if (days == 0) return DueStatus.today;
  if (days <= soonDays) return DueStatus.soon;
  return DueStatus.later;
}

/// Frase curta sobre quando vence: "Vence amanhã", "Venceu há 3 dias".
String describeDue(AgendaItem item, DateTime today) {
  final due = item.dueOn;
  if (due == null) return 'Sem data';
  final days = daysBetween(today, due);
  final appointment = item.kind == AgendaKind.appointment;
  if (days == 0) return 'Hoje';
  if (days == 1) return 'Amanhã';
  if (days == -1) return appointment ? 'Foi ontem' : 'Venceu ontem';
  if (days > 1) return appointment ? 'Em $days dias' : 'Vence em $days dias';
  return appointment ? 'Foi há ${-days} dias' : 'Venceu há ${-days} dias';
}

/// Grupo da lista da agenda.
class AgendaSection {
  const AgendaSection({required this.status, required this.title, required this.items});

  final DueStatus status;
  final String title;
  final List<AgendaItem> items;
}

const _sectionTitles = {
  DueStatus.overdue: 'Atrasados',
  DueStatus.today: 'Hoje',
  DueStatus.soon: 'Próximos $soonDays dias',
  DueStatus.later: 'Mais adiante',
  DueStatus.noDate: 'Tarefas sem data',
  DueStatus.done: 'Concluídos',
};

/// Separa os itens em grupos (atrasados primeiro) e ordena cada grupo por
/// data e hora. Grupos vazios ficam de fora.
List<AgendaSection> groupAgenda(List<AgendaItem> items, DateTime today, {bool showDone = false}) {
  final byStatus = <DueStatus, List<AgendaItem>>{};
  for (final item in items) {
    final status = dueStatusOf(item, today);
    if (status == DueStatus.done && !showDone) continue;
    byStatus.putIfAbsent(status, () => []).add(item);
  }
  return [
    for (final status in DueStatus.values)
      if (byStatus[status] case final list?)
        AgendaSection(
          status: status,
          title: _sectionTitles[status]!,
          // Concluídos: os mais recentes primeiro.
          items: sortAgenda(list, newestFirst: status == DueStatus.done),
        ),
  ];
}

/// Ordena por data e hora; itens sem data vão para o fim.
List<AgendaItem> sortAgenda(List<AgendaItem> items, {bool newestFirst = false}) {
  int compare(AgendaItem a, AgendaItem b) {
    final da = a.dueOn;
    final db = b.dueOn;
    if (da == null || db == null) {
      if (da == null && db == null) return a.title.compareTo(b.title);
      return da == null ? 1 : -1;
    }
    final byDate = newestFirst ? db.compareTo(da) : da.compareTo(db);
    if (byDate != 0) return byDate;
    // Sem hora fica antes (vale o dia todo).
    final byTime = (a.time ?? '').compareTo(b.time ?? '');
    if (byTime != 0) return byTime;
    return a.title.compareTo(b.title);
  }

  return [...items]..sort(compare);
}

/// Itens ligados ao processo: pendentes (o mais antigo primeiro) e
/// concluídos (o mais recente primeiro).
({List<AgendaItem> pending, List<AgendaItem> done}) agendaOfCase(List<AgendaItem> items, int caseId) {
  final linked = items.where((item) => item.processId == caseId);
  return (
    pending: sortAgenda(linked.where((item) => !item.done).toList()),
    done: sortAgenda(linked.where((item) => item.done).toList(), newestFirst: true),
  );
}

// ---------------------------------------------------------------- Feriados

/// Domingo de Páscoa (algoritmo de Meeus/Jones/Butcher).
DateTime easterSunday(int year) {
  final a = year % 19;
  final b = year ~/ 100;
  final c = year % 100;
  final d = b ~/ 4;
  final e = b % 4;
  final f = (b + 8) ~/ 25;
  final g = (b - f + 1) ~/ 3;
  final h = (19 * a + b - d - g + 15) % 30;
  final i = c ~/ 4;
  final k = c % 4;
  final l = (32 + 2 * e + 2 * i - h - k) % 7;
  final m = (a + 11 * h + 22 * l) ~/ 451;
  final month = (h + l - 7 * m + 114) ~/ 31;
  final day = (h + l - 7 * m + 114) % 31 + 1;
  return DateTime(year, month, day);
}

/// Feriados nacionais e datas sem expediente forense em todo o país.
/// Não inclui feriados estaduais e municipais.
Map<DateTime, String> nationalHolidays(int year) {
  final easter = easterSunday(year);
  DateTime fromEaster(int days) => DateTime(easter.year, easter.month, easter.day + days);
  return {
    DateTime(year, 1, 1): 'Confraternização Universal',
    fromEaster(-48): 'Carnaval',
    fromEaster(-47): 'Carnaval',
    fromEaster(-2): 'Sexta-feira Santa',
    DateTime(year, 4, 21): 'Tiradentes',
    DateTime(year, 5, 1): 'Dia do Trabalho',
    fromEaster(60): 'Corpus Christi',
    DateTime(year, 9, 7): 'Independência do Brasil',
    DateTime(year, 10, 12): 'Nossa Senhora Aparecida',
    DateTime(year, 11, 2): 'Finados',
    DateTime(year, 11, 15): 'Proclamação da República',
    DateTime(year, 11, 20): 'Dia Nacional de Zumbi e da Consciência Negra',
    DateTime(year, 12, 25): 'Natal',
  };
}

/// Nome do feriado nacional do dia, ou nulo.
String? holidayOn(DateTime day) => nationalHolidays(day.year)[dateOnly(day)];

/// Recesso forense de 20/12 a 20/01 (art. 220 do CPC): os prazos ficam
/// suspensos.
bool isForensicRecess(DateTime day) =>
    (day.month == 12 && day.day >= 20) || (day.month == 1 && day.day <= 20);

/// Avisos sobre o dia. Só informam: a data digitada nunca é alterada.
List<String> dayWarnings(DateTime day) {
  final holiday = holidayOn(day);
  return [
    if (holiday != null) 'Feriado nacional: $holiday.',
    if (day.weekday == DateTime.saturday) 'Este dia é sábado.',
    if (day.weekday == DateTime.sunday) 'Este dia é domingo.',
    if (isForensicRecess(day)) 'Recesso forense (20/12 a 20/01): prazos processuais ficam suspensos.',
  ];
}

/// Dia que merece destaque no calendário (fim de semana ou feriado).
bool isNonWorkingDay(DateTime day) =>
    day.weekday == DateTime.saturday || day.weekday == DateTime.sunday || holidayOn(day) != null;

// ---------------------------------------------------------------- Calendário

const weekdayShort = ['seg', 'ter', 'qua', 'qui', 'sex', 'sáb', 'dom'];
const monthNames = [
  'janeiro', 'fevereiro', 'março', 'abril', 'maio', 'junho',
  'julho', 'agosto', 'setembro', 'outubro', 'novembro', 'dezembro',
];

/// "qui, 10/12/2026" ou "qui, 10/12/2026 às 14:00".
String formatAgendaDate(DateTime day, {String? time}) {
  final base = '${weekdayShort[day.weekday - 1]}, ${formatDate(day)}';
  return time == null ? base : '$base às $time';
}

/// "Dezembro de 2026".
String formatMonth(DateTime month) {
  final name = monthNames[month.month - 1];
  return '${name[0].toUpperCase()}${name.substring(1)} de ${month.year}';
}

/// Dias que aparecem na grade do mês: semanas completas, de segunda a
/// domingo, incluindo as pontas dos meses vizinhos.
List<DateTime> monthGrid(DateTime month) {
  final first = DateTime(month.year, month.month, 1);
  final last = DateTime(month.year, month.month + 1, 0);
  final start = DateTime(first.year, first.month, first.day - (first.weekday - 1));
  final end = DateTime(last.year, last.month, last.day + (7 - last.weekday));
  final count = daysBetween(start, end) + 1;
  return [for (var i = 0; i < count; i++) DateTime(start.year, start.month, start.day + i)];
}

// ---------------------------------------------------------------- Formulário

/// Lê a hora como o advogado digita ("14:30", "9h", "9h30") e devolve
/// "HH:mm". Nulo quando inválida.
String? parseTime(String raw) {
  final match = RegExp(r'^(\d{1,2})(?::|h)(\d{2})?$').firstMatch(raw.trim().toLowerCase());
  if (match == null) return null;
  final hour = int.parse(match.group(1)!);
  final minute = int.parse(match.group(2) ?? '0');
  if (hour > 23 || minute > 59) return null;
  return '${hour.toString().padLeft(2, '0')}:${minute.toString().padLeft(2, '0')}';
}

FormResult<AgendaItemInput> parseAgendaForm({
  required AgendaKind kind,
  required String title,
  String date = '',
  String time = '',
  int? processId,
  String notes = '',
  bool done = false,
}) {
  final errors = <String, String>{};
  final cleanTitle = title.trim();
  if (cleanTitle.isEmpty) {
    errors['title'] = 'Descreva o ${kind.label.toLowerCase()}.';
  } else if (cleanTitle.length > 200) {
    errors['title'] = 'Use no máximo 200 caracteres.';
  }

  DateTime? dueOn;
  if (date.trim().isEmpty) {
    if (kind != AgendaKind.task) errors['date'] = 'Informe a data.';
  } else {
    dueOn = parseDate(date);
    if (dueOn == null) errors['date'] = 'Use o formato dd/mm/aaaa.';
  }

  String? cleanTime;
  if (kind != AgendaKind.task && time.trim().isNotEmpty) {
    cleanTime = parseTime(time);
    if (cleanTime == null) errors['time'] = 'Use o formato hh:mm. Ex: 14:30';
  }

  if (errors.isNotEmpty) return FormResult.invalid(errors);
  final cleanNotes = notes.trim();
  return FormResult.ok(AgendaItemInput(
    kind: kind,
    title: cleanTitle,
    dueOn: dueOn,
    time: cleanTime,
    processId: processId,
    notes: cleanNotes.isEmpty ? null : cleanNotes,
    done: done,
  ));
}
