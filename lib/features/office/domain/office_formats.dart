import 'crm.dart' show CrmStage;
import 'loss_fees.dart';
import 'office_models.dart';

/// Lê um valor em reais como o advogado digita ("1.234,56", "R$ 1500",
/// "1500.50") e devolve centavos. Nulo quando o texto não é um valor válido.
int? parseMoneyToCents(String raw) {
  var text = raw.replaceAll(RegExp(r'R\$|\s'), '');
  if (text.isEmpty || text.startsWith('-')) return null;

  if (text.contains(',')) {
    text = text.replaceAll('.', '').replaceAll(',', '.');
  } else if (RegExp(r'^\d{1,3}(\.\d{3})+$').hasMatch(text)) {
    // Pontos só como separador de milhar: "1.500" é mil e quinhentos.
    text = text.replaceAll('.', '');
  }

  if (!RegExp(r'^\d+(\.\d{1,2})?$').hasMatch(text)) return null;
  final parts = text.split('.');
  final reais = int.parse(parts[0]);
  final cents = parts.length > 1 ? int.parse(parts[1].padRight(2, '0')) : 0;
  return reais * 100 + cents;
}

/// "R$ 1.234,56".
String formatCents(int cents) {
  final negative = cents < 0;
  final absolute = cents.abs();
  final reais = (absolute ~/ 100).toString();
  final rest = (absolute % 100).toString().padLeft(2, '0');

  final grouped = StringBuffer();
  for (var i = 0; i < reais.length; i++) {
    if (i > 0 && (reais.length - i) % 3 == 0) grouped.write('.');
    grouped.write(reais[i]);
  }
  return '${negative ? '-' : ''}R\$ $grouped,$rest';
}

/// Valor para mostrar num campo de edição: "1234,56".
String centsToInput(int cents) =>
    '${cents ~/ 100},${(cents % 100).toString().padLeft(2, '0')}';

/// Lê uma porcentagem de 0 a 100 ("30", "12,5", "20%").
double? parsePercent(String raw) {
  final text = raw.replaceAll(RegExp(r'%|\s'), '').replaceAll(',', '.');
  if (!RegExp(r'^\d+(\.\d{1,2})?$').hasMatch(text)) return null;
  final value = double.parse(text);
  return value > 100 ? null : value;
}

/// "12,5%" ou "30%".
String formatPercent(double value) {
  final text = value == value.roundToDouble()
      ? value.toInt().toString()
      : value.toStringAsFixed(2).replaceAll(RegExp(r'0$'), '').replaceAll('.', ',');
  return '$text%';
}

/// Lê "dd/mm/aaaa". Nulo quando a data não existe (ex: 31/02/2026).
DateTime? parseDate(String raw) {
  final match = RegExp(r'^(\d{1,2})/(\d{1,2})/(\d{4})$').firstMatch(raw.trim());
  if (match == null) return null;
  final day = int.parse(match.group(1)!);
  final month = int.parse(match.group(2)!);
  final year = int.parse(match.group(3)!);
  final date = DateTime(year, month, day);
  if (date.year != year || date.month != month || date.day != day) return null;
  return date;
}

/// "dd/mm/aaaa".
String formatDate(DateTime date) =>
    '${date.day.toString().padLeft(2, '0')}/${date.month.toString().padLeft(2, '0')}/${date.year}';

/// Tempo entre duas datas em anos, meses e dias de calendário.
/// Ex: "1 ano e 2 meses", "3 meses e 5 dias", "12 dias", "menos de 1 dia".
String describeElapsed(DateTime from, DateTime to) {
  final start = dateOnly(from);
  final end = dateOnly(to);
  if (!end.isAfter(start)) return 'menos de 1 dia';

  // Meses cheios: o maior número que, somado ao início, não passa do fim.
  var totalMonths = (end.year - start.year) * 12 + end.month - start.month;
  if (_addMonths(start, totalMonths).isAfter(end)) totalMonths -= 1;
  final years = totalMonths ~/ 12;
  final months = totalMonths % 12;
  final days = daysBetween(_addMonths(start, totalMonths), end);

  String unit(int value, String singular, String plural) =>
      '$value ${value == 1 ? singular : plural}';

  final parts = <String>[
    if (years > 0) unit(years, 'ano', 'anos'),
    if (months > 0) unit(months, 'mês', 'meses'),
    if (days > 0 && years == 0) unit(days, 'dia', 'dias'),
  ];
  if (parts.isEmpty) return unit(years, 'ano', 'anos');
  return parts.length == 1 ? parts.first : '${parts.first} e ${parts.last}';
}

/// Soma meses mantendo o dia; se o mês não tem esse dia, usa o último (31/01 + 1 = 28/02).
DateTime _addMonths(DateTime date, int months) {
  final monthIndex = date.month - 1 + months;
  final year = date.year + monthIndex ~/ 12;
  final month = monthIndex % 12 + 1;
  final lastDay = DateTime(year, month + 1, 0).day;
  return DateTime(year, month, date.day > lastDay ? lastDay : date.day);
}

/// Confere só o formato do e-mail.
bool isEmail(String text) => RegExp(r'^[^@\s]+@[^@\s]+\.[^@\s]+$').hasMatch(text);

String? _clean(String value) {
  final trimmed = value.trim();
  return trimmed.isEmpty ? null : trimmed;
}

/// Resultado da leitura de um formulário: os dados prontos ou os erros por campo.
class FormResult<T> {
  const FormResult.ok(T this.value) : errors = const {};
  const FormResult.invalid(this.errors) : value = null;

  final T? value;
  final Map<String, String> errors;

  bool get isValid => errors.isEmpty;
}

ClientFormResult parseClientForm({
  required String name,
  String document = '',
  String email = '',
  String phone = '',
  String notes = '',
  CrmStage stage = CrmStage.client,
  String nextContactOn = '',
}) {
  final errors = <String, String>{};
  if (_clean(name) == null) errors['name'] = 'Informe o nome do cliente.';

  final cleanEmail = _clean(email);
  if (cleanEmail != null && !isEmail(cleanEmail)) {
    errors['email'] = 'E-mail inválido.';
  }

  final cleanDocument = _clean(document);
  if (cleanDocument != null) {
    final digits = cleanDocument.replaceAll(RegExp(r'\D'), '').length;
    if (digits != 11 && digits != 14) {
      errors['document'] = 'CPF tem 11 dígitos e CNPJ tem 14.';
    }
  }

  DateTime? nextContact;
  if (_clean(nextContactOn) != null) {
    nextContact = parseDate(nextContactOn);
    if (nextContact == null) errors['nextContactOn'] = 'Use o formato dd/mm/aaaa.';
  }

  if (errors.isNotEmpty) return ClientFormResult.invalid(errors);
  return ClientFormResult.ok(ClientInput(
    name: name.trim(),
    document: cleanDocument,
    email: cleanEmail,
    phone: _clean(phone),
    notes: _clean(notes),
    stage: stage,
    nextContactOn: nextContact,
  ));
}

typedef ClientFormResult = FormResult<ClientInput>;
typedef CaseFormResult = FormResult<LegalCaseInput>;

CaseFormResult parseCaseForm({
  required String area,
  required String title,
  required String startedOn,
  int? clientId,
  String finishedOn = '',
  String cnjNumber = '',
  String opposingParty = '',
  String court = '',
  String caseValue = '',
  String successFeePercent = '',
  String lossFeeBase = '',
  String lossFeePercent = '',
  String notes = '',
}) {
  final errors = <String, String>{};
  if (_clean(area) == null) errors['area'] = 'Escolha a área do processo.';
  if (_clean(title) == null) errors['title'] = 'Dê um nome para reconhecer o processo.';

  final start = parseDate(startedOn);
  if (start == null) errors['startedOn'] = 'Use o formato dd/mm/aaaa.';

  DateTime? finish;
  if (_clean(finishedOn) != null) {
    finish = parseDate(finishedOn);
    if (finish == null) {
      errors['finishedOn'] = 'Use o formato dd/mm/aaaa.';
    } else if (start != null && finish.isBefore(start)) {
      errors['finishedOn'] = 'O fim não pode ser antes do início.';
    }
  }

  int? value;
  if (_clean(caseValue) != null) {
    value = parseMoneyToCents(caseValue);
    if (value == null) errors['caseValue'] = 'Valor inválido. Ex: 15.000,00';
  }

  double? percent;
  if (_clean(successFeePercent) != null) {
    percent = parsePercent(successFeePercent);
    if (percent == null) errors['successFeePercent'] = 'Use um número de 0 a 100.';
  }

  final lossFee = parseLossFee(base: lossFeeBase, percent: lossFeePercent);
  errors.addAll(lossFee.errors);

  if (errors.isNotEmpty) return CaseFormResult.invalid(errors);
  return CaseFormResult.ok(LegalCaseInput(
    clientId: clientId,
    area: area.trim(),
    title: title.trim(),
    cnjNumber: _clean(cnjNumber),
    opposingParty: _clean(opposingParty),
    court: _clean(court),
    caseValueCents: value,
    successFeePercent: percent,
    lossFeeBaseCents: lossFee.value?.baseCents,
    lossFeePercent: lossFee.value?.percent,
    startedOn: start!,
    finishedOn: finish,
    notes: _clean(notes),
  ));
}
