import 'package:supabase_flutter/supabase_flutter.dart';

import '/features/office/domain/agenda.dart';

/// Acesso a prazos, compromissos e tarefas, separado da tela para poder ser
/// testado sem banco.
abstract class AgendaRepository {
  Future<List<AgendaItem>> load({required String userId});

  Future<void> create({required String userId, required AgendaItemInput input});

  Future<void> update({required int id, required AgendaItemInput input});

  Future<void> setDone({required int id, required bool done});

  Future<void> delete(int id);
}

class SupabaseAgendaRepository implements AgendaRepository {
  SupabaseAgendaRepository(this._client);

  final SupabaseClient _client;

  @override
  Future<List<AgendaItem>> load({required String userId}) async {
    final rows = await _client
        .from('agenda_items')
        .select('id, process_id, kind, title, due_on, due_time, notes, done')
        .eq('user_id', userId)
        .order('due_on', ascending: true, nullsFirst: false);
    return (rows as List).map(agendaItemFromRow).toList();
  }

  @override
  Future<void> create({required String userId, required AgendaItemInput input}) async {
    await _client.from('agenda_items').insert({'user_id': userId, ...agendaItemToRow(input)});
  }

  @override
  Future<void> update({required int id, required AgendaItemInput input}) async {
    await _client.from('agenda_items').update(agendaItemToRow(input)).eq('id', id);
  }

  @override
  Future<void> setDone({required int id, required bool done}) async {
    await _client.from('agenda_items').update({'done': done}).eq('id', id);
  }

  @override
  Future<void> delete(int id) async {
    await _client.from('agenda_items').delete().eq('id', id);
  }
}

AgendaItem agendaItemFromRow(dynamic row) {
  final due = row['due_on'] as String?;
  final time = row['due_time'] as String?;
  return AgendaItem(
    id: row['id'] as int,
    kind: AgendaKind.fromCode(row['kind'].toString()),
    title: row['title'].toString(),
    dueOn: due == null ? null : DateTime.parse(due),
    // O banco devolve "14:30:00"; a tela usa "14:30".
    time: time == null || time.length < 5 ? null : time.substring(0, 5),
    processId: row['process_id'] as int?,
    notes: row['notes'] as String?,
    done: (row['done'] as bool?) ?? false,
  );
}

String _isoDate(DateTime date) =>
    '${date.year.toString().padLeft(4, '0')}-${date.month.toString().padLeft(2, '0')}-${date.day.toString().padLeft(2, '0')}';

Map<String, dynamic> agendaItemToRow(AgendaItemInput input) => {
      'kind': input.kind.code,
      'title': input.title,
      'due_on': input.dueOn == null ? null : _isoDate(input.dueOn!),
      'due_time': input.kind == AgendaKind.task ? null : input.time,
      'process_id': input.processId,
      'notes': input.notes,
      'done': input.done,
    };
