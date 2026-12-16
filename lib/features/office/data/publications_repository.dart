import 'dart:async';
import 'dart:convert';

import 'package:http/http.dart' as http;
import 'package:shared_preferences/shared_preferences.dart';

import '/features/office/domain/publications.dart';

/// Falha na consulta, com a mensagem já pronta para o advogado.
class PublicationsException implements Exception {
  const PublicationsException(this.message);

  final String message;

  @override
  String toString() => message;
}

class PublicationPage {
  const PublicationPage({required this.items, required this.total});

  final List<Publication> items;

  /// Total encontrado pelo CNJ, somando todas as páginas.
  final int total;
}

/// Consulta ao diário, separada da tela para poder ser testada sem internet.
abstract class PublicationsRepository {
  /// [spelling] é uma das formas de escrever a OAB.
  Future<PublicationPage> fetch(PublicationSearch search, {required String spelling, required int page});
}

/// API pública "Comunica" do CNJ. Não pede senha e aceita chamada direta do
/// navegador. Limite: 20 consultas por minuto.
/// Documentação: https://comunicaapi.pje.jus.br/swagger/index.html
class CnjPublicationsRepository implements PublicationsRepository {
  CnjPublicationsRepository({http.Client? client}) : _client = client ?? http.Client();

  /// A API só aceita páginas de 5 ou de 100.
  static const int pageSize = 100;
  static const _timeout = Duration(seconds: 40);

  final http.Client _client;

  @override
  Future<PublicationPage> fetch(PublicationSearch search, {required String spelling, required int page}) async {
    final uri = Uri.https('comunicaapi.pje.jus.br', '/api/v1/comunicacao', {
      'numeroOab': spelling,
      'ufOab': search.oab.state,
      'dataDisponibilizacaoInicio': _isoDate(search.from),
      'dataDisponibilizacaoFim': _isoDate(search.to),
      'itensPorPagina': '$pageSize',
      'pagina': '$page',
    });

    final http.Response response;
    try {
      response = await _client.get(uri).timeout(_timeout);
    } on TimeoutException {
      throw const PublicationsException('O CNJ demorou demais para responder. Tente de novo ou diminua o período.');
    } on http.ClientException {
      throw const PublicationsException(
          'Não foi possível falar com o CNJ. Confira sua internet. Se você fez várias buscas seguidas, espere 1 minuto.');
    }

    switch (response.statusCode) {
      case 200:
        break;
      case 429:
        throw const PublicationsException('Muitas buscas seguidas. O CNJ pede para esperar 1 minuto.');
      case 422:
        throw const PublicationsException('O CNJ não aceitou esta busca. Confira o número da OAB e o período.');
      default:
        throw const PublicationsException('O serviço do CNJ está fora do ar agora. Tente de novo mais tarde.');
    }
    return publicationPageFromBody(utf8.decode(response.bodyBytes, allowMalformed: true));
  }
}

/// Uma resposta fora do formato vira erro: uma lista vazia por engano faria o
/// advogado achar que não há publicação.
PublicationPage publicationPageFromBody(String body) {
  try {
    final json = jsonDecode(body) as Map;
    final items = [for (final item in json['items'] as List) publicationFromJson(item as Map)];
    return PublicationPage(items: items, total: (json['count'] as num).toInt());
  } catch (_) {
    throw const PublicationsException('O CNJ respondeu de um jeito inesperado. Confira direto no diário oficial.');
  }
}

String _isoDate(DateTime date) =>
    '${date.year.toString().padLeft(4, '0')}-${date.month.toString().padLeft(2, '0')}-${date.day.toString().padLeft(2, '0')}';

/// Lembra a OAB da última busca.
abstract class OabStore {
  Future<OabRegistration?> read(String userId);

  Future<void> write(String userId, OabRegistration oab);
}

/// Guarda só neste navegador, separada por conta. Nada vai para o banco.
class BrowserOabStore implements OabStore {
  String _key(String userId) => 'publications_oab_$userId';

  @override
  Future<OabRegistration?> read(String userId) async {
    final saved = (await SharedPreferences.getInstance()).getString(_key(userId))?.split('/');
    return saved == null || saved.length != 2 ? null : parseOab(saved.first, saved.last);
  }

  @override
  Future<void> write(String userId, OabRegistration oab) async {
    await (await SharedPreferences.getInstance()).setString(_key(userId), oab.toString());
  }
}
