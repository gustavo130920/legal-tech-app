import '/core/text/search_text.dart';
import 'office_formats.dart';
import 'office_models.dart';

/// O que a pessoa é para o escritório. Cliente não entra aqui: ele já tem o
/// próprio cadastro.
enum ContactRole {
  lawyer('lawyer', 'Advogado(a)'),
  opposingParty('opposing_party', 'Parte contrária'),
  expert('expert', 'Perito(a)'),
  witness('witness', 'Testemunha'),
  court('court', 'Cartório / vara'),
  partner('partner', 'Parceiro(a)'),
  other('other', 'Outro');

  const ContactRole(this.code, this.label);

  /// Valor gravado no banco.
  final String code;
  final String label;

  static ContactRole fromCode(String code) =>
      values.firstWhere((role) => role.code == code, orElse: () => ContactRole.other);
}

/// Contato do escritório que não é cliente.
class Contact {
  const Contact({
    required this.id,
    required this.name,
    required this.role,
    this.organization,
    this.phone,
    this.email,
    this.notes,
    this.processId,
  });

  final int id;
  final String name;
  final ContactRole role;
  final String? organization;
  final String? phone;
  final String? email;
  final String? notes;
  final int? processId;
}

/// Dados de um contato antes de salvar (sem id).
class ContactInput {
  const ContactInput({
    required this.name,
    required this.role,
    this.organization,
    this.phone,
    this.email,
    this.notes,
    this.processId,
  });

  final String name;
  final ContactRole role;
  final String? organization;
  final String? phone;
  final String? email;
  final String? notes;
  final int? processId;
}

FormResult<ContactInput> parseContactForm({
  required String name,
  required ContactRole role,
  String organization = '',
  String phone = '',
  String email = '',
  String notes = '',
  int? processId,
}) {
  final errors = <String, String>{};
  String? read(String key, String raw, int max) {
    final text = raw.trim();
    if (text.length > max) errors[key] = 'Use no máximo $max caracteres.';
    return text.isEmpty ? null : text;
  }

  final cleanName = read('name', name, 200);
  if (cleanName == null) errors['name'] = 'Informe o nome do contato.';
  final cleanOrganization = read('organization', organization, 200);
  final cleanPhone = read('phone', phone, 40);
  final cleanEmail = read('email', email, 254);
  if (cleanEmail != null && !isEmail(cleanEmail)) errors['email'] = 'E-mail inválido.';
  final cleanNotes = read('notes', notes, 2000);

  if (errors.isNotEmpty) return FormResult.invalid(errors);
  return FormResult.ok(ContactInput(
    name: cleanName!,
    role: role,
    organization: cleanOrganization,
    phone: cleanPhone,
    email: cleanEmail,
    notes: cleanNotes,
    processId: processId,
  ));
}

/// Linha da agenda de contatos: um cliente ou um contato, nunca os dois.
class DirectoryEntry {
  const DirectoryEntry.client(Client this.client) : contact = null;
  const DirectoryEntry.contact(Contact this.contact) : client = null;

  final Client? client;
  final Contact? contact;

  String get name => client?.name ?? contact!.name;
  String? get phone => client != null ? client!.phone : contact!.phone;
  String? get email => client != null ? client!.email : contact!.email;
}

/// Filtro da agenda de contatos.
enum DirectoryFilter { all, clients, others }

/// Clientes e contatos juntos, em ordem alfabética, com busca por nome,
/// e-mail, telefone ou empresa.
List<DirectoryEntry> buildDirectory({
  required Iterable<Client> clients,
  required Iterable<Contact> contacts,
  DirectoryFilter filter = DirectoryFilter.all,
  ContactRole? role,
  String query = '',
}) {
  final text = normalizeForSearch(query);
  final digits = onlyDigits(text);
  bool matches(DirectoryEntry entry) {
    if (text.isEmpty) return true;
    final haystack = [entry.name, entry.email ?? '', entry.contact?.organization ?? ''].map(normalizeForSearch).join(' ');
    return haystack.contains(text) || (digits.isNotEmpty && onlyDigits(entry.phone ?? '').contains(digits));
  }

  final entries = [
    if (filter != DirectoryFilter.others)
      for (final client in clients) DirectoryEntry.client(client),
    if (filter != DirectoryFilter.clients)
      for (final contact in contacts)
        if (role == null || contact.role == role) DirectoryEntry.contact(contact),
  ].where(matches).toList();
  return entries..sort((a, b) => normalizeForSearch(a.name).compareTo(normalizeForSearch(b.name)));
}
