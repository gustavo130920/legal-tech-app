import '/core/text/search_text.dart';
import 'office_models.dart';

/// Clientes cujo nome, e-mail ou CPF/CNPJ combina com a busca, sem ligar para
/// acentos e maiúsculas. Busca vazia devolve todos.
List<Client> searchClients(List<Client> clients, String text) {
  final query = normalizeForSearch(text);
  if (query.isEmpty) return clients;
  final digits = onlyDigits(query);
  return clients
      .where((client) =>
          normalizeForSearch(client.name).contains(query) ||
          normalizeForSearch(client.email ?? '').contains(query) ||
          (digits.isNotEmpty && onlyDigits(client.document ?? '').contains(digits)))
      .toList();
}

/// Cliente com exatamente esse nome. Nulo se não houver ou se houver mais de
/// um, porque aí só o advogado sabe qual é.
Client? exactClient(List<Client> clients, String name) {
  final query = normalizeForSearch(name);
  if (query.isEmpty) return null;
  final matches = clients.where((client) => normalizeForSearch(client.name) == query).toList();
  return matches.length == 1 ? matches.first : null;
}
