import 'package:ipr_mobile/features/branches/domain/entities/branch.dart';

/// Minúsculas y sin tildes, para comparar «Bogotá» con «bogota». Reproduce la
/// normalización de la web (`SedesExplorador`: NFD sin marcas diacríticas).
String normalizeBranchSearch(String value) {
  final buffer = StringBuffer();
  for (final rune in value.toLowerCase().runes) {
    final char = String.fromCharCode(rune);
    buffer.write(_unaccented[char] ?? char);
  }
  return buffer.toString().trim();
}

const _unaccented = {
  'á': 'a',
  'à': 'a',
  'ä': 'a',
  'â': 'a',
  'é': 'e',
  'è': 'e',
  'ë': 'e',
  'ê': 'e',
  'í': 'i',
  'ì': 'i',
  'ï': 'i',
  'î': 'i',
  'ó': 'o',
  'ò': 'o',
  'ö': 'o',
  'ô': 'o',
  'ú': 'u',
  'ù': 'u',
  'ü': 'u',
  'û': 'u',
  'ñ': 'n',
};

/// Resultado del filtro de sedes: los grupos que quedan y cuántas sedes
/// abiertas (no «próximamente») coinciden.
class BranchSearchResult {
  const new({required this.groups, required this.openBranches});

  final List<CityBranchGroup> groups;
  final int openBranches;

  /// Ciudades con al menos una sede abierta.
  int get openCities => groups
      .where((group) => group.branches.any((branch) => !branch.upcoming))
      .length;
}

/// Filtra [groups] por [query] (nombre de sede o ciudad), como la web:
/// - si coincide la ciudad, se conservan todas sus sedes;
/// - si no, solo las sedes cuyo «ciudad nombre» contiene el término;
/// - una sede por abrir solo entra si «ciudad próximamente» lo contiene.
/// Un término vacío no filtra nada.
BranchSearchResult searchBranchGroups(
  List<CityBranchGroup> groups,
  String query,
) {
  final term = normalizeBranchSearch(query);
  final result = <CityBranchGroup>[];
  for (final group in groups) {
    if (term.isEmpty || normalizeBranchSearch(group.city).contains(term)) {
      result.add(group);
      continue;
    }
    final matches = [
      for (final branch in group.branches)
        if (_branchMatches(branch, term)) branch,
    ];
    if (matches.isNotEmpty) {
      result.add(CityBranchGroup(city: group.city, branches: matches));
    }
  }
  final open = result.fold<int>(
    0,
    (sum, group) => sum + group.branches.where((b) => !b.upcoming).length,
  );
  return BranchSearchResult(groups: result, openBranches: open);
}

bool _branchMatches(Branch branch, String term) {
  final text = branch.upcoming
      ? '${branch.city} próximamente'
      : '${branch.city} ${branch.name}';
  return normalizeBranchSearch(text).contains(term);
}

/// Otras sedes abiertas de la misma ciudad que [current] (sin ella misma).
List<Branch> otherBranchesInCity(Branch current, List<Branch> all) {
  final city = normalizeBranchSearch(current.city);
  if (city.isEmpty) return const [];
  return [
    for (final branch in all)
      if (!branch.upcoming &&
          branch.slug != current.slug &&
          normalizeBranchSearch(branch.city) == city)
        branch,
  ];
}
