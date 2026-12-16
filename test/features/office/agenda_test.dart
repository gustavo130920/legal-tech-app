import 'package:flutter_test/flutter_test.dart';
import 'package:legal_flow/features/office/data/agenda_repository.dart';
import 'package:legal_flow/features/office/domain/agenda.dart';

final today = DateTime(2026, 12, 9);

AgendaItem agendaItem(
  int id, {
  AgendaKind kind = AgendaKind.deadline,
  DateTime? due,
  String? time,
  bool done = false,
  int? processId,
  String? title,
}) =>
    AgendaItem(
      id: id,
      kind: kind,
      title: title ?? 'Item $id',
      dueOn: due,
      time: time,
      done: done,
      processId: processId,
    );

void main() {
  group('situação do item', () {
    test('separa atrasado, hoje, próximos dias, mais adiante e sem data', () {
      expect(dueStatusOf(agendaItem(1, due: DateTime(2026, 12, 8)), today), DueStatus.overdue);
      expect(dueStatusOf(agendaItem(1, due: DateTime(2026, 12, 9)), today), DueStatus.today);
      expect(dueStatusOf(agendaItem(1, due: DateTime(2026, 12, 16)), today), DueStatus.soon);
      expect(dueStatusOf(agendaItem(1, due: DateTime(2026, 12, 17)), today), DueStatus.later);
      expect(dueStatusOf(agendaItem(1, kind: AgendaKind.task), today), DueStatus.noDate);
      expect(dueStatusOf(agendaItem(1, due: DateTime(2026, 1, 1), done: true), today), DueStatus.done);
    });

    test('descreve quando vence em português simples', () {
      expect(describeDue(agendaItem(1, due: DateTime(2026, 12, 9)), today), 'Hoje');
      expect(describeDue(agendaItem(1, due: DateTime(2026, 12, 10)), today), 'Amanhã');
      expect(describeDue(agendaItem(1, due: DateTime(2026, 12, 14)), today), 'Vence em 5 dias');
      expect(describeDue(agendaItem(1, due: DateTime(2026, 12, 8)), today), 'Venceu ontem');
      expect(describeDue(agendaItem(1, due: DateTime(2026, 12, 6)), today), 'Venceu há 3 dias');
      expect(describeDue(agendaItem(1, kind: AgendaKind.appointment, due: DateTime(2026, 12, 6)), today),
          'Foi há 3 dias');
      expect(describeDue(agendaItem(1, kind: AgendaKind.task), today), 'Sem data');
    });

    test('agrupa com atrasados primeiro e esconde concluídos por padrão', () {
      final items = [
        agendaItem(1, due: DateTime(2026, 12, 20)),
        agendaItem(2, due: DateTime(2026, 12, 9), time: '14:00'),
        agendaItem(3, due: DateTime(2026, 12, 9)),
        agendaItem(4, due: DateTime(2026, 12, 1)),
        agendaItem(5, kind: AgendaKind.task),
        agendaItem(6, due: DateTime(2026, 12, 2), done: true),
      ];

      final sections = groupAgenda(items, today);
      expect(sections.map((s) => s.title), ['Atrasados', 'Hoje', 'Mais adiante', 'Tarefas sem data']);
      // Sem hora vem antes (vale o dia todo).
      expect(sections[1].items.map((i) => i.id), [3, 2]);

      final withDone = groupAgenda(items, today, showDone: true);
      expect(withDone.last.title, 'Concluídos');
      expect(withDone.last.items.single.id, 6);
    });
  });

  group('feriados e recesso (só avisos)', () {
    test('calcula a Páscoa e os feriados móveis', () {
      expect(easterSunday(2026), DateTime(2026, 4, 5));
      expect(easterSunday(2027), DateTime(2027, 3, 28));
      expect(holidayOn(DateTime(2026, 4, 3)), 'Sexta-feira Santa');
      expect(holidayOn(DateTime(2026, 2, 16)), 'Carnaval');
      expect(holidayOn(DateTime(2026, 2, 17)), 'Carnaval');
      expect(holidayOn(DateTime(2026, 6, 4)), 'Corpus Christi');
    });

    test('reconhece feriados fixos e dias comuns', () {
      expect(holidayOn(DateTime(2026, 12, 25)), 'Natal');
      expect(holidayOn(DateTime(2026, 11, 20)), 'Dia Nacional de Zumbi e da Consciência Negra');
      expect(holidayOn(DateTime(2026, 12, 9, 15, 30)), isNull);
    });

    test('avisa feriado, fim de semana e recesso, sem mudar a data', () {
      expect(dayWarnings(DateTime(2026, 12, 25)), [
        'Feriado nacional: Natal.',
        'Recesso forense (20/12 a 20/01): prazos processuais ficam suspensos.',
      ]);
      expect(dayWarnings(DateTime(2026, 12, 12)), ['Este dia é sábado.']);
      expect(dayWarnings(DateTime(2027, 1, 20)).last, contains('Recesso forense'));
      expect(dayWarnings(DateTime(2027, 1, 21)), isEmpty);
      expect(dayWarnings(DateTime(2026, 12, 9)), isEmpty);
    });
  });

  group('calendário', () {
    test('a grade do mês começa na segunda e termina no domingo', () {
      final grid = monthGrid(DateTime(2026, 12));
      expect(grid.first, DateTime(2026, 11, 30));
      expect(grid.last, DateTime(2027, 1, 3));
      expect(grid.length % 7, 0);
      expect(grid.length, 35);
    });

    test('formata datas e meses em português', () {
      expect(formatAgendaDate(DateTime(2026, 12, 10)), 'qui, 10/12/2026');
      expect(formatAgendaDate(DateTime(2026, 12, 10), time: '14:30'), 'qui, 10/12/2026 às 14:30');
      expect(formatMonth(DateTime(2026, 3)), 'Março de 2026');
    });
  });

  group('formulário', () {
    test('prazo exige descrição e data', () {
      final result = parseAgendaForm(kind: AgendaKind.deadline, title: ' ', date: '');
      expect(result.errors, {'title': 'Descreva o prazo.', 'date': 'Informe a data.'});
    });

    test('tarefa pode ficar sem data e nunca guarda hora', () {
      final result = parseAgendaForm(kind: AgendaKind.task, title: 'Ligar para o cliente', time: '10:00');
      expect(result.isValid, isTrue);
      expect(result.value!.dueOn, isNull);
      expect(result.value!.time, isNull);
    });

    test('aceita a data digitada mesmo em feriado e lê a hora', () {
      final result = parseAgendaForm(
        kind: AgendaKind.appointment,
        title: '  Audiência  ',
        date: '25/12/2026',
        time: '9h',
        processId: 7,
        notes: ' ',
      );
      expect(result.isValid, isTrue);
      final input = result.value!;
      expect(input.title, 'Audiência');
      expect(input.dueOn, DateTime(2026, 12, 25));
      expect(input.time, '09:00');
      expect(input.processId, 7);
      expect(input.notes, isNull);
    });

    test('recusa data e hora inválidas', () {
      final result = parseAgendaForm(kind: AgendaKind.deadline, title: 'X', date: '31/02/2026', time: '25:00');
      expect(result.errors.keys, containsAll(['date', 'time']));
      expect(parseTime('14:30'), '14:30');
      expect(parseTime('9h30'), '09:30');
      expect(parseTime('1430'), isNull);
    });
  });

  group('conversão do banco', () {
    test('lê e grava as linhas da tabela agenda_items', () {
      final item = agendaItemFromRow({
        'id': 3,
        'process_id': 7,
        'kind': 'appointment',
        'title': 'Audiência',
        'due_on': '2026-12-10',
        'due_time': '14:30:00',
        'notes': null,
        'done': false,
      });
      expect(item.kind, AgendaKind.appointment);
      expect(item.dueOn, DateTime(2026, 12, 10));
      expect(item.time, '14:30');

      final row = agendaItemToRow(AgendaItemInput(
        kind: AgendaKind.task,
        title: 'Ligar',
        dueOn: DateTime(2026, 1, 5),
        time: '10:00',
      ));
      expect(row['kind'], 'task');
      expect(row['due_on'], '2026-01-05');
      expect(row['due_time'], isNull);
    });
  });

  test('agendaOfCase separa os pendentes e os concluídos só daquele processo', () {
    final agenda = agendaOfCase([
      agendaItem(1, title: 'Depois', due: DateTime(2026, 12, 20), processId: 10),
      agendaItem(2, title: 'Antes', due: DateTime(2026, 12, 1), processId: 10),
      agendaItem(3, title: 'Outro processo', due: DateTime(2026, 12, 2), processId: 11),
      agendaItem(4, title: 'Sem processo', due: DateTime(2026, 12, 2)),
      agendaItem(5, title: 'Feito', due: DateTime(2026, 11, 1), processId: 10).withDone(true),
    ], 10);
    expect(agenda.pending.map((item) => item.title), ['Antes', 'Depois']);
    expect(agenda.done.map((item) => item.title), ['Feito']);
  });
}
