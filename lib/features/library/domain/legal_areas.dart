import '/core/text/search_text.dart';

/// Áreas que o app já traz prontas.
const List<String> builtInAreas = [
  'Trabalhista',
  'Civil',
  'Penal',
  'Previdenciário',
  'Tributário',
  'Empresarial',
  'Contratos',
];

const int maxAreaNameLength = 40;

bool isBuiltInArea(String area) => builtInAreas.contains(area);

/// Nome mostrado no menu. As áreas criadas pelo advogado aparecem como ele
/// digitou, porque "Direito" na frente nem sempre combina ("Consumidor").
String areaLabel(String area) => isBuiltInArea(area) && area != 'Contratos' ? 'Direito $area' : area;

String cleanAreaName(String name) => name.trim().replaceAll(RegExp(r'\s+'), ' ');

/// Mensagem de erro do nome da área, ou nulo quando ele pode ser usado.
String? validateNewArea(String name, Iterable<String> existing) {
  final clean = cleanAreaName(name);
  if (clean.isEmpty) return 'Digite o nome da área.';
  if (clean.length > maxAreaNameLength) return 'Use até $maxAreaNameLength letras.';
  final key = _areaKey(clean);
  if (key.isEmpty) return 'Digite o nome completo da área.';
  for (final area in existing) {
    if (_areaKey(area) == key) return 'A área "$area" já está na lista.';
  }
  return null;
}

/// "Direito do Consumidor", "consumidor" e "CONSUMIDOR" são a mesma área.
String _areaKey(String name) =>
    normalizeForSearch(cleanAreaName(name)).replaceFirst(RegExp(r'^direito( (do|da|de|dos|das))?( |$)'), '');
