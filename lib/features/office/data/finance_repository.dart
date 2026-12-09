import 'package:supabase_flutter/supabase_flutter.dart';

import '/features/office/domain/finance.dart';

/// Acesso aos lançamentos financeiros, separado da tela para poder ser
/// testado sem banco.
abstract class FinanceRepository {
  Future<List<FinanceEntry>> load({required String userId});

  Future<void> create({required String userId, required FinanceEntryInput input});

  Future<void> update({required int id, required FinanceEntryInput input});

  Future<void> delete(int id);
}

class SupabaseFinanceRepository implements FinanceRepository {
  SupabaseFinanceRepository(this._client);

  final SupabaseClient _client;

  @override
  Future<List<FinanceEntry>> load({required String userId}) async {
    final rows = await _client
        .from('finance_entries')
        .select('id, kind, category, amount, occurred_on, description, process_id, client_id, notes')
        .eq('user_id', userId)
        .order('occurred_on', ascending: false)
        .order('id', ascending: false);
    return (rows as List).map(financeEntryFromRow).toList();
  }

  @override
  Future<void> create({required String userId, required FinanceEntryInput input}) async {
    await _client.from('finance_entries').insert({'user_id': userId, ...financeEntryToRow(input)});
  }

  @override
  Future<void> update({required int id, required FinanceEntryInput input}) async {
    await _client.from('finance_entries').update(financeEntryToRow(input)).eq('id', id);
  }

  @override
  Future<void> delete(int id) async {
    await _client.from('finance_entries').delete().eq('id', id);
  }
}

/// O banco devolve numeric como número ("1500.5") ou texto; vira centavos
/// sem erro de arredondamento.
int amountToCents(Object? value) {
  final text = value.toString();
  final parts = text.split('.');
  final reais = int.parse(parts[0]);
  final cents = parts.length > 1 ? int.parse(parts[1].padRight(2, '0').substring(0, 2)) : 0;
  return reais * 100 + cents;
}

/// Centavos para o banco, como texto exato: 150050 vira "1500.50".
String centsToAmount(int cents) => '${cents ~/ 100}.${(cents % 100).toString().padLeft(2, '0')}';

FinanceEntry financeEntryFromRow(dynamic row) => FinanceEntry(
      id: row['id'] as int,
      category: FinanceCategory.fromCode(row['category'].toString()),
      amountCents: amountToCents(row['amount']),
      date: DateTime.parse(row['occurred_on'] as String),
      description: row['description'].toString(),
      processId: row['process_id'] as int?,
      clientId: row['client_id'] as int?,
      notes: row['notes'] as String?,
    );

String _isoDate(DateTime date) =>
    '${date.year.toString().padLeft(4, '0')}-${date.month.toString().padLeft(2, '0')}-${date.day.toString().padLeft(2, '0')}';

Map<String, dynamic> financeEntryToRow(FinanceEntryInput input) => {
      'kind': input.kind.code,
      'category': input.category.code,
      'amount': centsToAmount(input.amountCents),
      'occurred_on': _isoDate(input.date),
      'description': input.description,
      'process_id': input.processId,
      'client_id': input.clientId,
      'notes': input.notes,
    };
