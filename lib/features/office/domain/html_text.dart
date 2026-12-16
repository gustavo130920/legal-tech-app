/// Transforma em texto puro o conteúdo que os tribunais mandam com HTML.
/// Nada aqui vira HTML de novo: o resultado só é mostrado como texto.
String htmlToPlainText(String source) {
  // Com marcação de página, a quebra de linha do código-fonte não vale nada;
  // num texto simples ela separa os parágrafos.
  final isPage = RegExp(r'<(html|body|p|div|table|section)[\s>]', caseSensitive: false).hasMatch(source);

  var text = source
      .replaceAll(RegExp(r'<!--.*?-->', dotAll: true), '')
      .replaceAll(RegExp(r'<(style|script|head|title)(\s[^<>]*)?>.*?</\1\s*>', caseSensitive: false, dotAll: true), '')
      .replaceAll('\r\n', '\n')
      .replaceAll('\r', '\n');
  if (isPage) text = text.replaceAll('\n', ' ');

  text = text
      .replaceAll(RegExp(r'<!doctype[^<>]*>', caseSensitive: false), '')
      .replaceAll(
        RegExp(
          r'</?br\s*/?>|<hr(\s[^<>]*)?/?>|</(p|div|tr|li|table|section|article|header|footer|center|h[1-6])\s*>',
          caseSensitive: false,
        ),
        '\n',
      )
      .replaceAll(RegExp(r'</t[dh]\s*>', caseSensitive: false), ' ')
      // Só o que tem cara de marcação: "valor < 10" e "<nome@site>" ficam.
      .replaceAll(RegExp(r'</?[a-zA-Z][a-zA-Z0-9:]*(\s[^<>]*)?/?>'), '');

  return _decodeEntities(text)
      .replaceAll(RegExp('[ \\t\\u00A0\\u2003]+'), ' ')
      .replaceAll(RegExp(r' *\n *'), '\n')
      .replaceAll(RegExp(r'\n{3,}'), '\n\n')
      .trim();
}

/// Letras acentuadas e símbolos na ordem da tabela Latin-1, a partir do 160.
const _latin1 = 'nbsp iexcl cent pound curren yen brvbar sect uml copy ordf laquo not shy reg macr '
    'deg plusmn sup2 sup3 acute micro para middot cedil sup1 ordm raquo frac14 frac12 frac34 iquest '
    'Agrave Aacute Acirc Atilde Auml Aring AElig Ccedil Egrave Eacute Ecirc Euml Igrave Iacute Icirc Iuml '
    'ETH Ntilde Ograve Oacute Ocirc Otilde Ouml times Oslash Ugrave Uacute Ucirc Uuml Yacute THORN szlig '
    'agrave aacute acirc atilde auml aring aelig ccedil egrave eacute ecirc euml igrave iacute icirc iuml '
    'eth ntilde ograve oacute ocirc otilde ouml divide oslash ugrave uacute ucirc uuml yacute thorn yuml';

final Map<String, int> _entities = {
  for (final (index, name) in _latin1.split(' ').indexed) name: 160 + index,
  'amp': 0x26,
  'lt': 0x3C,
  'gt': 0x3E,
  'quot': 0x22,
  'apos': 0x27,
  'ndash': 0x2013,
  'mdash': 0x2014,
  'lsquo': 0x2018,
  'rsquo': 0x2019,
  'sbquo': 0x201A,
  'ldquo': 0x201C,
  'rdquo': 0x201D,
  'bdquo': 0x201E,
  'bull': 0x2022,
  'hellip': 0x2026,
  'frasl': 0x2044,
  'euro': 0x20AC,
  'trade': 0x2122,
  'ensp': 0x20,
  'emsp': 0x20,
  'thinsp': 0x20,
};

/// Decodifica uma vez só: "&amp;lt;" vira "&lt;", como no original.
String _decodeEntities(String text) =>
    text.replaceAllMapped(RegExp(r'&(?:#(\d{1,7})|#[xX]([0-9a-fA-F]{1,6})|([a-zA-Z][a-zA-Z0-9]*));'), (match) {
      final code = match[1] != null
          ? int.parse(match[1]!)
          : match[2] != null
              ? int.parse(match[2]!, radix: 16)
              : _entities[match[3]];
      final valid = code != null && code > 0 && code <= 0x10FFFF && (code < 0xD800 || code > 0xDFFF);
      return valid ? String.fromCharCode(code) : match[0]!;
    });
