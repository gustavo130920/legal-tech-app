/// Cliente do escritório.
class Client {
  const Client({
    required this.id,
    required this.name,
    this.document,
    this.email,
    this.phone,
    this.notes,
  });

  final int id;
  final String name;

  /// CPF ou CNPJ, como o advogado digitou.
  final String? document;
  final String? email;
  final String? phone;
  final String? notes;
}

/// Dados de um cliente antes de salvar (sem id).
class ClientInput {
  const ClientInput({
    required this.name,
    this.document,
    this.email,
    this.phone,
    this.notes,
  });

  final String name;
  final String? document;
  final String? email;
  final String? phone;
  final String? notes;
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
    this.finishedOn,
    this.notes,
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
  final DateTime startedOn;

  /// Nulo enquanto o processo está em andamento.
  final DateTime? finishedOn;
  final String? notes;

  bool get isFinished => finishedOn != null;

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
  final DateTime startedOn;
  final DateTime? finishedOn;
  final String? notes;
}

class OfficeData {
  const OfficeData({required this.clients, required this.cases});

  final List<Client> clients;
  final List<LegalCase> cases;
}

DateTime dateOnly(DateTime value) => DateTime(value.year, value.month, value.day);

/// Dias de calendário entre duas datas, sem erro de horário de verão.
int daysBetween(DateTime from, DateTime to) => DateTime.utc(to.year, to.month, to.day)
    .difference(DateTime.utc(from.year, from.month, from.day))
    .inDays;
