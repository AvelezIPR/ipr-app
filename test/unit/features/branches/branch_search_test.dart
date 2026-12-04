import 'package:flutter_test/flutter_test.dart';
import 'package:ipr_mobile/features/branches/domain/entities/branch.dart';
import 'package:ipr_mobile/features/branches/domain/rules/branch_search.dart';

Branch _b(String slug, String city, String name, {bool upcoming = false}) =>
    Branch(
      slug: slug,
      city: city,
      name: name,
      address: '',
      upcoming: upcoming,
      phones: const [],
    );

void main() {
  final branches = [
    _b('a', 'Medellín', 'Guayabal'),
    _b('b', 'Medellín', 'Centro'),
    _b('c', 'Bogotá', 'Chapinero'),
    _b('d', 'Barranquilla', 'La 43'),
    _b('e', 'Cartagena', 'Centro histórico', upcoming: true),
  ];
  final groups = groupBranchesByCity(branches);

  group('Ciclo 5 · sedes · normalización del buscador', () {
    test('minúsculas y sin tildes ni eñes', () {
      expect(normalizeBranchSearch('  MEDELLÍN '), 'medellin');
      expect(normalizeBranchSearch('Ñandú Ünico'), 'nandu unico');
    });
  });

  group('Ciclo 5 · sedes · searchBranchGroups', () {
    test('término vacío no filtra y cuenta solo sedes abiertas', () {
      final result = searchBranchGroups(groups, '   ');
      expect(result.groups, hasLength(4));
      expect(result.openBranches, 4);
      expect(result.openCities, 3);
    });

    test('coincide por ciudad sin tildes y conserva todas sus sedes', () {
      final result = searchBranchGroups(groups, 'medellin');
      expect(result.groups.single.city, 'Medellín');
      expect(result.groups.single.branches, hasLength(2));
      expect(result.openBranches, 2);
    });

    test('coincide por nombre de sede y deja solo esa sede', () {
      final result = searchBranchGroups(groups, 'guayabal');
      expect(result.groups.single.branches.single.slug, 'a');
      expect(result.openBranches, 1);
    });

    test('«centro» no trae la sede por abrir (solo «ciudad próximamente»)', () {
      final result = searchBranchGroups(groups, 'centro');
      expect(result.groups.single.city, 'Medellín');
      expect(result.groups.single.branches.single.slug, 'b');
    });

    test('«próximamente» muestra la sede por abrir sin contarla', () {
      final result = searchBranchGroups(groups, 'proximamente');
      expect(result.groups.single.city, 'Cartagena');
      expect(result.openBranches, 0);
      expect(result.openCities, 0);
    });

    test('sin coincidencias: lista vacía', () {
      final result = searchBranchGroups(groups, 'zzz');
      expect(result.groups, isEmpty);
      expect(result.openBranches, 0);
    });
  });

  group('Ciclo 5 · sedes · otherBranchesInCity', () {
    test('otras sedes abiertas de la misma ciudad, sin la actual', () {
      final others = otherBranchesInCity(branches[0], branches);
      expect(others.map((b) => b.slug), ['b']);
    });

    test('ignora las sedes por abrir y las de otras ciudades', () {
      expect(otherBranchesInCity(branches[2], branches), isEmpty);
      expect(otherBranchesInCity(branches[4], branches), isEmpty);
    });

    test('compara la ciudad sin tildes ni mayúsculas', () {
      final all = [_b('x', 'Medellin', 'Uno'), _b('y', 'MEDELLÍN', 'Dos')];
      expect(otherBranchesInCity(all[0], all).map((b) => b.slug), ['y']);
    });
  });
}
