import 'dart:convert';

import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:legal_flow/features/office/data/publications_repository.dart';
import 'package:legal_flow/features/office/domain/html_text.dart';
import 'package:legal_flow/features/office/domain/office_models.dart';
import 'package:legal_flow/features/office/domain/publications.dart';

/// Resposta no formato da API do CNJ, com dados inventados.
Map<String, dynamic> cnjItem({int id = 1, Map<String, dynamic> changes = const {}}) => {
      'id': id,
      'data_disponibilizacao': '2026-12-10',
      'siglaTribunal': 'TJSP',
      'tipoComunicacao': 'Intimação',
      'nomeOrgao': '2ª Vara Cível',
      'texto': '<p>Intime-se a parte autora.</p>',
      'numero_processo': '00000015820268260100',
      'numeroprocessocommascara': '0000001-58.2026.8.26.0100',
      'link': 'https://esaj.tjsp.jus.br/documento?id=1',
      'tipoDocumento': 'Despacho',
      'nomeClasse': 'PROCEDIMENTO COMUM',
      'ativo': true,
      'hash': 'abcDEF123',
      'data_cancelamento': null,
      'destinatarios': [
        {'nome': 'PARTE FICTÍCIA', 'polo': 'A'},
      ],
      'destinatarioadvogados': [
        {
          'advogado': {'nome': 'ADVOGADA FICTÍCIA', 'numero_oab': '999999N', 'uf_oab': 'SP'},
        },
      ],
      ...changes,
    };

final _search = PublicationSearch(
  oab: const OabRegistration(number: '999999', state: 'SP'),
  from: DateTime(2026, 12, 1),
  to: DateTime(2026, 12, 15),
);

void main() {
  group('htmlToPlainText', () {
    test('tira a marcação, decodifica os acentos e separa os parágrafos', () {
      expect(
        htmlToPlainText(
            '<html><head><style>p{color:red}</style></head><body>\n<p>CITA&Ccedil;&Atilde;O&nbsp;N&ordm; 1</p>\n'
            '<table><tr><td>AUTOR</td><td>: Jo&#227;o</td></tr></table></body></html>'),
        'CITAÇÃO Nº 1\nAUTOR : João',
      );
    });

    test('não deixa código nem endereço escondido', () {
      expect(
        htmlToPlainText(
            '<p>Antes</p><script>alert("x")</script><img src=x onerror="alert(1)"><a href="javascript:x">aqui</a>'),
        'Antes\naqui',
      );
    });

    test('mantém as linhas do texto simples e sinais que não são marcação', () {
      expect(htmlToPlainText('R. Hoje.\r\n\r\nValor < 10 e > 5 <nome@tribunal.jus.br>'),
          'R. Hoje.\n\nValor < 10 e > 5 <nome@tribunal.jus.br>');
      expect(htmlToPlainText('Linha 1<br />Linha 2'), 'Linha 1\nLinha 2');
    });

    test('decodifica uma vez só e ignora código inválido', () {
      expect(htmlToPlainText('&amp;lt;b&amp;gt; &#x2011; &#xD800; &inventado; &#9999999;'),
          '&lt;b&gt; ‑ &#xD800; &inventado; &#9999999;');
    });
  });

  group('OAB', () {
    test('lê o número como o advogado digita', () {
      expect(parseOab(' 123.456 ', 'SP').toString(), '123456/SP');
      expect(parseOab('001234', 'RJ')?.number, '1234');
      expect(parseOab('1234-a', 'MG')?.display, '1234-A');
      // N, O e D marcam a inscrição principal, não outra inscrição.
      expect(parseOab('123456N', 'SP')?.display, '123456');
      for (final invalid in ['', '0', 'abc', 'SP123456', '123456/SP', '12345678', '123AB']) {
        expect(parseOab(invalid, 'SP'), isNull, reason: invalid);
      }
      expect(parseOab('123456', 'XX'), isNull);
    });

    test('consulta todas as formas em que os tribunais gravam o número', () {
      expect(parseOab('123456', 'SP')!.spellings, ['123456', '123456N', '123456O', '123456-D']);
      expect(parseOab('1234A', 'SP')!.spellings, ['1234A', '1234-A']);
    });
  });

  test('o formulário aponta cada erro', () {
    final empty = parsePublicationSearch(oab: '', state: null, from: '', to: '31/02/2026');
    expect(empty.errors.keys, unorderedEquals(['oab', 'state', 'from', 'to']));
    final reversed = parsePublicationSearch(oab: '1', state: 'SP', from: '10/12/2026', to: '09/12/2026');
    expect(reversed.errors, {'to': 'O fim não pode ser antes do início.'});
    final valid = parsePublicationSearch(oab: '1', state: 'SP', from: '10/12/2026', to: '10/12/2026');
    expect(valid.value!.from, DateTime(2026, 12, 10));
  });

  group('publicationFromJson', () {
    test('converte a resposta do CNJ', () {
      final item = publicationFromJson(cnjItem());
      expect(item.kind, 'Intimação');
      expect(item.text, 'Intime-se a parte autora.');
      expect(item.availableOn, DateTime(2026, 12, 10));
      expect(item.lawyers, ['ADVOGADA FICTÍCIA (OAB 999999N/SP)']);
      expect(item.parties, ['PARTE FICTÍCIA']);
      expect(item.link?.host, 'esaj.tjsp.jus.br');
      expect(item.certificate.toString(), 'https://comunicaapi.pje.jus.br/api/v1/comunicacao/abcDEF123/certidao');
      expect(item.isCancelled, isFalse);
    });

    test('aceita campos vazios e marca a cancelada', () {
      final item = publicationFromJson({'id': 5, 'ativo': false, 'hash': '../x', 'link': null});
      expect(item.kind, 'Publicação');
      expect(item.availableOn, isNull);
      expect(item.certificate, isNull);
      expect(item.isCancelled, isTrue);
    });
  });

  test('só abre endereço seguro da Justiça', () {
    expect(officialLink('https://pje1g.trf3.jus.br:443/pje/x?y=1'), isNotNull);
    for (final bad in [
      null,
      '',
      'javascript:alert(1)',
      'http://esaj.tjsp.jus.br/x',
      'https://site.com/jus.br',
      'https://falsojus.br/x',
      'https://tjsp.jus.br@site.com/x',
      'https://tjsp.jus.br.site.com',
    ]) {
      expect(officialLink(bad), isNull, reason: '$bad');
    }
  });

  test('liga a publicação ao processo pelo número, com ou sem pontuação', () {
    LegalCase legalCase(int id, String? number) =>
        LegalCase(id: id, area: 'Civil', title: 'Caso $id', startedOn: DateTime(2026), cnjNumber: number);
    final publication = publicationFromJson(cnjItem());
    expect(caseOfPublication(publication, [legalCase(1, null), legalCase(2, '00000015820268260100')])?.id, 2);
    expect(caseOfPublication(publication, [legalCase(3, '0000001-58.2026.8.26.0100')])?.id, 3);
    expect(caseOfPublication(publication, [legalCase(4, '0000002-58.2026.8.26.0100')]), isNull);
    final unnumbered = publicationFromJson(cnjItem(changes: {'numero_processo': '', 'numeroprocessocommascara': ''}));
    expect(caseOfPublication(unnumbered, [legalCase(1, null), legalCase(2, '')]), isNull);
  });

  test('o prazo sugerido leva a referência, e nenhuma data final', () {
    final publication = publicationFromJson(cnjItem());
    expect(deadlineTitleFor(publication), 'Intimação - 0000001-58.2026.8.26.0100');
    expect(deadlineNotesFor(publication), contains('disponibilizada em 10/12/2026'));
    expect(deadlineNotesFor(publication), contains('TJSP · 2ª Vara Cível'));
  });

  group('CnjPublicationsRepository', () {
    Future<PublicationPage> fetch(http.Response response, {void Function(http.Request)? onRequest}) =>
        CnjPublicationsRepository(client: MockClient((request) async {
          onRequest?.call(request);
          return response;
        })).fetch(_search, spelling: '999999-D', page: 2);

    test('monta o endereço com OAB, estado, datas e página', () async {
      late Uri uri;
      final body = jsonEncode({
        'status': 'success',
        'count': 101,
        'items': [cnjItem()],
      });
      final page = await fetch(
        http.Response.bytes(utf8.encode(body), 200),
        onRequest: (request) {
          uri = request.url;
          // Sem cabeçalho extra, o navegador não precisa pedir licença antes.
          expect(request.headers, isEmpty);
        },
      );
      expect(uri.host, 'comunicaapi.pje.jus.br');
      expect(uri.queryParameters, {
        'numeroOab': '999999-D',
        'ufOab': 'SP',
        'dataDisponibilizacaoInicio': '2026-12-01',
        'dataDisponibilizacaoFim': '2026-12-15',
        'itensPorPagina': '100',
        'pagina': '2',
      });
      expect(page.total, 101);
      expect(page.items.single.kind, 'Intimação');
    });

    test('explica cada falha e nunca devolve lista vazia por engano', () async {
      Matcher fails(String text) =>
          throwsA(isA<PublicationsException>().having((e) => e.message, 'message', contains(text)));
      await expectLater(fetch(http.Response('', 429)), fails('1 minuto'));
      await expectLater(fetch(http.Response('', 422)), fails('Confira o número'));
      await expectLater(fetch(http.Response('', 503)), fails('fora do ar'));
      await expectLater(fetch(http.Response('<html>', 200)), fails('inesperado'));
      await expectLater(fetch(http.Response('{"status":"success","count":3}', 200)), fails('inesperado'));
      final offline = CnjPublicationsRepository(client: MockClient((_) async => throw http.ClientException('x')));
      await expectLater(offline.fetch(_search, spelling: '1', page: 1), fails('internet'));
    });
  });
}
