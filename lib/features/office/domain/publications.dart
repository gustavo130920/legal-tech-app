import '/core/text/search_text.dart';

import 'html_text.dart';
import 'office_formats.dart';
import 'office_models.dart';

/// Siglas dos estados, para a OAB.
const List<String> brazilianStates = [
  'AC', 'AL', 'AM', 'AP', 'BA', 'CE', 'DF', 'ES', 'GO', 'MA', 'MG', 'MS', 'MT', 'PA', //
  'PB', 'PE', 'PI', 'PR', 'RJ', 'RN', 'RO', 'RR', 'RS', 'SC', 'SE', 'SP', 'TO',
];

/// Inscrição na OAB. [letter] só existe quando faz parte do número, como na
/// inscrição suplementar "1234-A".
class OabRegistration {
  const OabRegistration({required this.number, required this.state, this.letter = ''});

  final String number;
  final String letter;
  final String state;

  /// Como o advogado lê e digita: "123456" ou "1234-A".
  String get display => letter.isEmpty ? number : '$number-$letter';

  /// O CNJ só acha o número escrito igual ao que o tribunal gravou, e cada
  /// sistema grava de um jeito: "123456", "123456N" (eproc do TJSP),
  /// "123456O" (STJ e TJRS) e "123456-D" (Justiça do Trabalho). Todas precisam
  /// ser consultadas, senão faltam publicações sem nenhum aviso.
  List<String> get spellings => letter.isEmpty
      ? [number, '${number}N', '${number}O', '$number-D']
      : ['$number$letter', '$number-$letter'];

  @override
  String toString() => '$display/$state';
}

/// Lê o número como digitado ("123.456", "1234-A"). Nulo quando não parece um
/// número de OAB.
OabRegistration? parseOab(String raw, String state) {
  final text = raw.toUpperCase().replaceAll(RegExp(r'[.\s]'), '');
  final match = RegExp(r'^0*([1-9]\d{0,6})-?([A-Z]?)$').firstMatch(text);
  if (match == null || !brazilianStates.contains(state)) return null;
  // N, O e D só indicam a inscrição principal; o número continua o mesmo.
  final letter = const {'N', 'O', 'D'}.contains(match[2]) ? '' : match[2]!;
  return OabRegistration(number: match[1]!, letter: letter, state: state);
}

/// O que será pesquisado, já conferido.
class PublicationSearch {
  const PublicationSearch({required this.oab, required this.from, required this.to});

  final OabRegistration oab;
  final DateTime from;
  final DateTime to;
}

FormResult<PublicationSearch> parsePublicationSearch({
  required String oab,
  required String? state,
  required String from,
  required String to,
}) {
  final errors = <String, String>{};
  if (state == null) errors['state'] = 'Escolha o estado.';
  // O estado tem o próprio aviso; aqui só o número importa.
  final registration = parseOab(oab, state ?? brazilianStates.first);
  if (registration == null) errors['oab'] = 'Digite só o número da OAB. Ex: 123456';

  final start = parseDate(from);
  final end = parseDate(to);
  if (start == null) errors['from'] = 'Use o formato dd/mm/aaaa.';
  if (end == null) {
    errors['to'] = 'Use o formato dd/mm/aaaa.';
  } else if (start != null && end.isBefore(start)) {
    errors['to'] = 'O fim não pode ser antes do início.';
  }

  if (errors.isNotEmpty) return FormResult.invalid(errors);
  return FormResult.ok(PublicationSearch(oab: registration!, from: start!, to: end!));
}

/// Publicação do Diário de Justiça Eletrônico Nacional (DJEN).
class Publication {
  const Publication({
    required this.id,
    required this.kind,
    required this.text,
    this.availableOn,
    this.court = '',
    this.department = '',
    this.processNumber = '',
    this.documentType = '',
    this.caseClass = '',
    this.lawyers = const [],
    this.parties = const [],
    this.link,
    this.certificate,
    this.isCancelled = false,
  });

  final int id;

  /// Intimação, Citação, Edital...
  final String kind;

  /// Texto puro, já sem marcação.
  final String text;

  /// Dia em que saiu no diário. Não é o início do prazo, que o advogado conta.
  final DateTime? availableOn;

  /// Sigla do tribunal. Ex: TJSP.
  final String court;

  /// Vara, câmara ou turma.
  final String department;
  final String processNumber;
  final String documentType;
  final String caseClass;

  /// "Nome (OAB 123456/SP)".
  final List<String> lawyers;
  final List<String> parties;

  /// Documento no site do tribunal.
  final Uri? link;

  /// Certidão em PDF, emitida pelo CNJ.
  final Uri? certificate;
  final bool isCancelled;
}

/// Link para abrir no navegador. Só endereços seguros da Justiça passam: o
/// texto vem de fora e poderia apontar para qualquer lugar.
Uri? officialLink(String? raw) {
  final uri = raw == null ? null : Uri.tryParse(raw.trim());
  if (uri == null || uri.scheme != 'https' || uri.userInfo.isNotEmpty) return null;
  return uri.host.toLowerCase().endsWith('.jus.br') ? uri : null;
}

String _text(dynamic value) => value == null ? '' : htmlToPlainText(value.toString());

List<Map> _maps(dynamic value) => value is List ? value.whereType<Map>().toList() : const [];

Publication publicationFromJson(Map json) {
  final hash = _text(json['hash']);
  final masked = _text(json['numeroprocessocommascara']);
  final rawDate = DateTime.tryParse(_text(json['data_disponibilizacao']));
  return Publication(
    id: (json['id'] as num).toInt(),
    kind: switch (_text(json['tipoComunicacao'])) { '' => 'Publicação', final kind => kind },
    text: _text(json['texto']),
    availableOn: rawDate == null ? null : dateOnly(rawDate),
    court: _text(json['siglaTribunal']),
    department: _text(json['nomeOrgao']),
    processNumber: masked.isNotEmpty ? masked : _text(json['numero_processo']),
    documentType: _text(json['tipoDocumento']),
    caseClass: _text(json['nomeClasse']),
    lawyers: [
      for (final item in _maps(json['destinatarioadvogados']))
        if (item['advogado'] case final Map lawyer)
          '${_text(lawyer['nome'])} (OAB ${_text(lawyer['numero_oab'])}/${_text(lawyer['uf_oab'])})',
    ],
    parties: [for (final item in _maps(json['destinatarios'])) _text(item['nome'])],
    link: officialLink(json['link']?.toString()),
    certificate: RegExp(r'^[A-Za-z0-9]+$').hasMatch(hash)
        ? Uri.https('comunicaapi.pje.jus.br', '/api/v1/comunicacao/$hash/certidao')
        : null,
    isCancelled: json['ativo'] == false || json['data_cancelamento'] != null,
  );
}

/// Processo do escritório com o mesmo número da publicação.
LegalCase? caseOfPublication(Publication publication, List<LegalCase> cases) {
  final number = onlyDigits(publication.processNumber);
  if (number.length != 20) return null;
  for (final item in cases) {
    if (onlyDigits(item.cnjNumber ?? '') == number) return item;
  }
  return null;
}

/// Junta as listas sem repetir e põe a mais nova em cima.
List<Publication> mergePublications(Iterable<Publication> items) {
  final byId = {for (final item in items) item.id: item};
  final oldest = DateTime(1900);
  return byId.values.toList()
    ..sort((a, b) {
      final byDate = (b.availableOn ?? oldest).compareTo(a.availableOn ?? oldest);
      return byDate != 0 ? byDate : b.id.compareTo(a.id);
    });
}

/// Descrição sugerida para o prazo. A data fica sempre em branco.
String deadlineTitleFor(Publication publication) =>
    [publication.kind, if (publication.processNumber.isNotEmpty) publication.processNumber].join(' - ');

String deadlineNotesFor(Publication publication) {
  final date = publication.availableOn;
  return [
    'Publicação do DJEN${date == null ? '' : ', disponibilizada em ${formatDate(date)}'}.',
    [publication.court, publication.department].where((part) => part.isNotEmpty).join(' · '),
    if (publication.certificate != null) 'Certidão: ${publication.certificate}',
  ].where((line) => line.isNotEmpty).join('\n');
}
