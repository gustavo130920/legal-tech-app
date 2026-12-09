import 'package:supabase_flutter/supabase_flutter.dart';

import '/features/office/domain/office_models.dart';

/// Acesso a clientes e processos, separado da tela para poder ser testado sem
/// banco.
abstract class OfficeRepository {
  Future<OfficeData> load({required String userId});

  Future<void> createClient({required String userId, required ClientInput input});

  Future<void> updateClient({required int id, required ClientInput input});

  Future<void> deleteClient(int id);

  Future<void> createCase({required String userId, required LegalCaseInput input});

  Future<void> updateCase({required int id, required LegalCaseInput input});

  Future<void> deleteCase(int id);
}

class SupabaseOfficeRepository implements OfficeRepository {
  SupabaseOfficeRepository(this._client);

  final SupabaseClient _client;

  @override
  Future<OfficeData> load({required String userId}) async {
    final clients = await _client
        .from('clients')
        .select('id, name, document, email, phone, notes')
        .eq('user_id', userId)
        .order('name', ascending: true);

    final cases = await _client
        .from('processes')
        .select('id, client_id, area_name, title, cnj_number, opposing_party, court, '
            'case_value, success_fee_percent, started_on, finished_on, notes')
        .eq('user_id', userId)
        .order('started_on', ascending: false);

    return OfficeData(
      clients: (clients as List).map(clientFromRow).toList(),
      cases: (cases as List).map(caseFromRow).toList(),
    );
  }

  @override
  Future<void> createClient({required String userId, required ClientInput input}) async {
    await _client.from('clients').insert({'user_id': userId, ...clientToRow(input)});
  }

  @override
  Future<void> updateClient({required int id, required ClientInput input}) async {
    await _client.from('clients').update(clientToRow(input)).eq('id', id);
  }

  @override
  Future<void> deleteClient(int id) async {
    await _client.from('clients').delete().eq('id', id);
  }

  @override
  Future<void> createCase({required String userId, required LegalCaseInput input}) async {
    await _client.from('processes').insert({'user_id': userId, ...caseToRow(input)});
  }

  @override
  Future<void> updateCase({required int id, required LegalCaseInput input}) async {
    await _client.from('processes').update(caseToRow(input)).eq('id', id);
  }

  @override
  Future<void> deleteCase(int id) async {
    await _client.from('processes').delete().eq('id', id);
  }
}

Client clientFromRow(dynamic row) => Client(
      id: row['id'] as int,
      name: row['name'].toString(),
      document: row['document'] as String?,
      email: row['email'] as String?,
      phone: row['phone'] as String?,
      notes: row['notes'] as String?,
    );

Map<String, dynamic> clientToRow(ClientInput input) => {
      'name': input.name,
      'document': input.document,
      'email': input.email,
      'phone': input.phone,
      'notes': input.notes,
    };

LegalCase caseFromRow(dynamic row) {
  final value = row['case_value'] as num?;
  final percent = row['success_fee_percent'] as num?;
  final finished = row['finished_on'] as String?;
  return LegalCase(
    id: row['id'] as int,
    clientId: row['client_id'] as int?,
    area: row['area_name'].toString(),
    title: row['title'].toString(),
    cnjNumber: row['cnj_number'] as String?,
    opposingParty: row['opposing_party'] as String?,
    court: row['court'] as String?,
    caseValueCents: value == null ? null : (value * 100).round(),
    successFeePercent: percent?.toDouble(),
    startedOn: DateTime.parse(row['started_on'] as String),
    finishedOn: finished == null ? null : DateTime.parse(finished),
    notes: row['notes'] as String?,
  );
}

String _isoDate(DateTime date) =>
    '${date.year.toString().padLeft(4, '0')}-${date.month.toString().padLeft(2, '0')}-${date.day.toString().padLeft(2, '0')}';

Map<String, dynamic> caseToRow(LegalCaseInput input) => {
      'client_id': input.clientId,
      'area_name': input.area,
      'title': input.title,
      'cnj_number': input.cnjNumber,
      'opposing_party': input.opposingParty,
      'court': input.court,
      'case_value': input.caseValueCents == null ? null : input.caseValueCents! / 100,
      'success_fee_percent': input.successFeePercent,
      'started_on': _isoDate(input.startedOn),
      'finished_on': input.finishedOn == null ? null : _isoDate(input.finishedOn!),
      'notes': input.notes,
    };
