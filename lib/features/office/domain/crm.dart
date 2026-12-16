import 'office_formats.dart';
import 'office_models.dart';

/// Etapa do atendimento, de quem procurou o escritório até fechar contrato.
enum CrmStage {
  lead('lead', 'Novo contato'),
  meeting('meeting', 'Reunião'),
  proposal('proposal', 'Proposta'),
  client('client', 'Cliente'),
  lost('lost', 'Não fechou');

  const CrmStage(this.code, this.label);

  /// Valor gravado no banco.
  final String code;
  final String label;

  /// Ainda em negociação: nem fechou, nem desistiu.
  bool get isOpen => this != client && this != lost;

  static CrmStage fromCode(String? code) =>
      values.firstWhere((stage) => stage.code == code, orElse: () => CrmStage.client);
}

/// Como foi a conversa com a pessoa.
enum InteractionKind {
  call('call', 'Ligação'),
  message('message', 'Mensagem'),
  email('email', 'E-mail'),
  meeting('meeting', 'Reunião'),
  other('other', 'Outro');

  const InteractionKind(this.code, this.label);

  final String code;
  final String label;

  static InteractionKind fromCode(String code) =>
      values.firstWhere((kind) => kind.code == code, orElse: () => InteractionKind.other);
}

/// Conversa registrada no histórico de um cliente.
class Interaction {
  const Interaction({
    required this.id,
    required this.clientId,
    required this.kind,
    required this.date,
    required this.summary,
  });

  final int id;
  final int clientId;
  final InteractionKind kind;
  final DateTime date;
  final String summary;
}

/// Dados de uma conversa antes de salvar (sem id).
class InteractionInput {
  const InteractionInput({required this.clientId, required this.kind, required this.date, required this.summary});

  final int clientId;
  final InteractionKind kind;
  final DateTime date;
  final String summary;
}

FormResult<InteractionInput> parseInteractionForm({
  required int clientId,
  required InteractionKind kind,
  required String date,
  required String summary,
  required DateTime today,
}) {
  final errors = <String, String>{};
  final day = parseDate(date);
  if (day == null) {
    errors['date'] = 'Use o formato dd/mm/aaaa.';
  } else if (day.isAfter(today)) {
    errors['date'] = 'A conversa já aconteceu: use hoje ou antes.';
  }
  final clean = summary.trim();
  if (clean.isEmpty) {
    errors['summary'] = 'Conte em poucas palavras o que foi conversado.';
  } else if (clean.length > 1000) {
    errors['summary'] = 'Use no máximo 1000 caracteres.';
  }
  if (errors.isNotEmpty) return FormResult.invalid(errors);
  return FormResult.ok(InteractionInput(clientId: clientId, kind: kind, date: day!, summary: clean));
}

/// Conversas de um cliente, das mais novas para as mais antigas.
List<Interaction> interactionsOf(Iterable<Interaction> interactions, int clientId) =>
    interactions.where((item) => item.clientId == clientId).toList()
      ..sort((a, b) {
        final byDate = b.date.compareTo(a.date);
        return byDate != 0 ? byDate : b.id.compareTo(a.id);
      });

/// Próximo contato passou da data. Quem não fechou não é cobrado.
bool isContactOverdue(Client client, DateTime today) {
  final date = client.nextContactOn;
  return date != null && client.stage != CrmStage.lost && date.isBefore(today);
}

int countOverdueContacts(Iterable<Client> clients, DateTime today) =>
    clients.where((client) => isContactOverdue(client, today)).length;

/// Pessoas de uma etapa; [stage] nulo mostra quem está em negociação. Quem
/// tem contato marcado vem primeiro, do mais antigo para o mais novo.
List<Client> clientsInStage(Iterable<Client> clients, CrmStage? stage) =>
    clients.where((client) => stage == null ? client.stage.isOpen : client.stage == stage).toList()
      ..sort((a, b) {
        final first = a.nextContactOn;
        final second = b.nextContactOn;
        if (first != null && second != null && first != second) return first.compareTo(second);
        if ((first == null) != (second == null)) return first == null ? 1 : -1;
        return a.name.toLowerCase().compareTo(b.name.toLowerCase());
      });
