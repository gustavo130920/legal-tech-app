/// Minúsculas, sem acento e sem espaço sobrando, para comparar e buscar.
String normalizeForSearch(String value) {
  const from = 'áàâãäéèêëíìîïóòôõöúùûüç';
  const to = 'aaaaaeeeeiiiiooooouuuuc';
  final buffer = StringBuffer();
  for (final char in value.toLowerCase().trim().split('')) {
    final index = from.indexOf(char);
    buffer.write(index >= 0 ? to[index] : char);
  }
  return buffer.toString();
}

/// Só os números do texto. Ex: "123.456-7" vira "1234567".
String onlyDigits(String value) => value.replaceAll(RegExp(r'\D'), '');
