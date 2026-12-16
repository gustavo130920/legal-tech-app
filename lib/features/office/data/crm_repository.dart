import 'package:supabase_flutter/supabase_flutter.dart';

import '/features/office/domain/contacts.dart';
import '/features/office/domain/crm.dart';

class CrmData {
  const CrmData({this.interactions = const [], this.contacts = const []});

  final List<Interaction> interactions;
  final List<Contact> contacts;
}

/// Acesso ao histórico de conversas e aos contatos, separado da tela para
/// poder ser testado sem banco. A etapa do atendimento fica no cliente.
abstract class CrmRepository {
  Future<CrmData> load({required String userId});

  Future<void> createInteraction({required String userId, required InteractionInput input});

  Future<void> deleteInteraction(int id);

  Future<void> createContact({required String userId, required ContactInput input});

  Future<void> updateContact({required int id, required ContactInput input});

  Future<void> deleteContact(int id);
}

class SupabaseCrmRepository implements CrmRepository {
  SupabaseCrmRepository(this._client);

  final SupabaseClient _client;

  @override
  Future<CrmData> load({required String userId}) async {
    final interactions = await _client
        .from('client_interactions')
        .select('id, client_id, kind, happened_on, summary')
        .eq('user_id', userId)
        .order('happened_on', ascending: false)
        .order('id', ascending: false);
    final contacts = await _client
        .from('contacts')
        .select('id, name, role, organization, phone, email, notes, process_id')
        .eq('user_id', userId)
        .order('name', ascending: true);
    return CrmData(
      interactions: (interactions as List).map(interactionFromRow).toList(),
      contacts: (contacts as List).map(contactFromRow).toList(),
    );
  }

  @override
  Future<void> createInteraction({required String userId, required InteractionInput input}) async {
    await _client.from('client_interactions').insert({'user_id': userId, ...interactionToRow(input)});
  }

  @override
  Future<void> deleteInteraction(int id) async {
    await _client.from('client_interactions').delete().eq('id', id);
  }

  @override
  Future<void> createContact({required String userId, required ContactInput input}) async {
    await _client.from('contacts').insert({'user_id': userId, ...contactToRow(input)});
  }

  @override
  Future<void> updateContact({required int id, required ContactInput input}) async {
    await _client.from('contacts').update(contactToRow(input)).eq('id', id);
  }

  @override
  Future<void> deleteContact(int id) async {
    await _client.from('contacts').delete().eq('id', id);
  }
}

String _isoDate(DateTime date) =>
    '${date.year.toString().padLeft(4, '0')}-${date.month.toString().padLeft(2, '0')}-${date.day.toString().padLeft(2, '0')}';

Interaction interactionFromRow(dynamic row) => Interaction(
      id: row['id'] as int,
      clientId: row['client_id'] as int,
      kind: InteractionKind.fromCode(row['kind'].toString()),
      date: DateTime.parse(row['happened_on'] as String),
      summary: row['summary'].toString(),
    );

Map<String, dynamic> interactionToRow(InteractionInput input) => {
      'client_id': input.clientId,
      'kind': input.kind.code,
      'happened_on': _isoDate(input.date),
      'summary': input.summary,
    };

Contact contactFromRow(dynamic row) => Contact(
      id: row['id'] as int,
      name: row['name'].toString(),
      role: ContactRole.fromCode(row['role'].toString()),
      organization: row['organization'] as String?,
      phone: row['phone'] as String?,
      email: row['email'] as String?,
      notes: row['notes'] as String?,
      processId: row['process_id'] as int?,
    );

Map<String, dynamic> contactToRow(ContactInput input) => {
      'name': input.name,
      'role': input.role.code,
      'organization': input.organization,
      'phone': input.phone,
      'email': input.email,
      'notes': input.notes,
      'process_id': input.processId,
    };
