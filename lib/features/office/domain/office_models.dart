import 'crm.dart' show CrmStage;
import 'loss_fees.dart' show lossFeeCents;

/// Cliente do escritório.
class Client {
  const Client({
    required this.id,
    required this.name,
    this.document,
    this.email,
    this.phone,
    this.notes,
    this.stage = CrmStage.client,
    this.nextContactOn,
  });

  final int id;
  final String name;

  /// CPF ou CNPJ, como o advogado digitou.
  final String? document;
  final String? email;
  final String? phone;
  final String? notes;

  /// Etapa do atendimento (CRM). Quem já fechou contrato é [CrmStage.client].
  final CrmStage stage;

  /// Dia combinado para falar de novo com a pessoa.
  final DateTime? nextContactOn;

  /// Mesmos dados, prontos para salvar, com outra etapa ou outra data.
  ClientInput toInput({CrmStage? stage, DateTime? nextContactOn}) => ClientInput(
        name: name,
        document: document,
        email: email,
        phone: phone,
        notes: notes,
        stage: stage ?? this.stage,
        nextContactOn: nextContactOn ?? this.nextContactOn,
      );
}

/// Dados de um cliente antes de salvar (sem id).
class ClientInput {
  const ClientInput({
    required this.name,
    this.document,
    this.email,
    this.phone,
    this.notes,
    this.stage = CrmStage.client,
    this.nextContactOn,
  });

  final String name;
  final String? document;
  final String? email;
  final String? phone;
  final String? notes;
  final CrmStage stage;
  final DateTime? nextContactOn;
}

/// Processo acompanhado pelo escritório.
class LegalCase {
  const LegalCase({
    required this.id,
    required this.area,
    required this.title,
    required this.startedOn,
    this.clientId,
    this.cnjNumber,
    this.opposingParty,
    this.court,
    this.caseValueCents,
    this.successFeePercent,
    this.lossFeeBaseCents,
    this.lossFeePercent,
    this.finishedOn,
    this.notes,
    this.kanbanColumnId,
    this.kanbanPosition = 0,
  });

  final int id;
  final int? clientId;
  final String area;

  /// Nome curto para reconhecer o processo. Ex: "Maria x Empresa Alfa".
  final String title;
  final String? cnjNumber;
  final String? opposingParty;
  final String? court;

  /// Valor da causa (da inicial), em centavos.
  final int? caseValueCents;

  /// Porcentagem de êxito combinada no contrato de honorários.
  final double? successFeePercent;

  /// Honorários sucumbenciais: valor usado na conta e porcentagem.
  /// Os dois vêm preenchidos, ou nenhum.
  final int? lossFeeBaseCents;
  final double? lossFeePercent;
  final DateTime startedOn;

  /// Nulo enquanto o processo está em andamento.
  final DateTime? finishedOn;
  final String? notes;

  /// Coluna do Kanban; nulo quando o cartão está em "Sem coluna".
  final int? kanbanColumnId;

  /// Ordem do cartão dentro da coluna (menor fica em cima).
  final int kanbanPosition;

  bool get isFinished => finishedOn != null;

  /// Mesmo processo em outro lugar do Kanban.
  LegalCase placedAt(int? columnId, int position) => LegalCase(
        id: id,
        clientId: clientId,
        area: area,
        title: title,
        startedOn: startedOn,
        cnjNumber: cnjNumber,
        opposingParty: opposingParty,
        court: court,
        caseValueCents: caseValueCents,
        successFeePercent: successFeePercent,
        lossFeeBaseCents: lossFeeBaseCents,
        lossFeePercent: lossFeePercent,
        finishedOn: finishedOn,
        notes: notes,
        kanbanColumnId: columnId,
        kanbanPosition: position,
      );

  /// Dias desde o início até o fim (ou até hoje, se ainda está em andamento).
  int elapsedDays(DateTime today) {
    return daysBetween(startedOn, finishedOn ?? today);
  }

  /// Honorário esperado se o processo for ganho: valor da causa x % de êxito.
  int? get expectedFeeCents {
    final value = caseValueCents;
    final percent = successFeePercent;
    if (value == null || percent == null) return null;
    return (value * percent / 100).round();
  }

  /// Honorário sucumbencial esperado, pago pela parte perdedora.
  int? get expectedLossFeeCents {
    final base = lossFeeBaseCents;
    final percent = lossFeePercent;
    if (base == null || percent == null) return null;
    return lossFeeCents(base, percent);
  }
}

/// Dados de um processo antes de salvar (sem id).
class LegalCaseInput {
  const LegalCaseInput({
    required this.area,
    required this.title,
    required this.startedOn,
    this.clientId,
    this.cnjNumber,
    this.opposingParty,
    this.court,
    this.caseValueCents,
    this.successFeePercent,
    this.lossFeeBaseCents,
    this.lossFeePercent,
    this.finishedOn,
    this.notes,
  });

  final int? clientId;
  final String area;
  final String title;
  final String? cnjNumber;
  final String? opposingParty;
  final String? court;
  final int? caseValueCents;
  final double? successFeePercent;
  final int? lossFeeBaseCents;
  final double? lossFeePercent;
  final DateTime startedOn;
  final DateTime? finishedOn;
  final String? notes;
}

class OfficeData {
  const OfficeData({required this.clients, required this.cases, this.columns = const []});

  final List<Client> clients;
  final List<LegalCase> cases;

  /// Colunas do Kanban, na ordem em que aparecem.
  final List<KanbanColumn> columns;
}

/// Coluna do Kanban criada pelo advogado.
class KanbanColumn {
  const KanbanColumn({required this.id, required this.name, required this.position});

  final int id;
  final String name;
  final int position;
}

DateTime dateOnly(DateTime value) => DateTime(value.year, value.month, value.day);

/// Dias de calendário entre duas datas, sem erro de horário de verão.
int daysBetween(DateTime from, DateTime to) => DateTime.utc(to.year, to.month, to.day)
    .difference(DateTime.utc(from.year, from.month, from.day))
    .inDays;
