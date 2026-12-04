import 'package:flutter_test/flutter_test.dart';
import 'package:ipr_mobile/features/catalog/domain/entities/category_node.dart';
import 'package:ipr_mobile/features/catalog/presentation/widgets/category_tree.dart';
import 'package:ipr_mobile/l10n/app_localizations.dart';
import 'package:ipr_mobile/l10n/app_localizations_es.dart';
import 'package:ipr_mobile/shared/design_system/ipr_localizations.dart';
import 'package:ipr_mobile/shared/design_system/ipr_theme.dart';
import 'package:material_ui/material_ui.dart';

const _roots = [
  CategoryNode(
    id: 1,
    slug: 'aire',
    name: 'Aire',
    children: [
      CategoryNode(
        id: 11,
        slug: 'split',
        name: 'Split',
        children: [CategoryNode(id: 111, slug: 'inverter', name: 'Inverter')],
      ),
      CategoryNode(id: 12, slug: 'ducto', name: 'Ducto'),
    ],
  ),
  CategoryNode(
    id: 2,
    slug: 'refri',
    name: 'Refri',
    children: [CategoryNode(id: 21, slug: 'camaras', name: 'Cámaras')],
  ),
];

/// Dos ramas hermanas con hijos, para probar el acordeón en un nivel interno.
const _twinBranches = [
  CategoryNode(
    id: 1,
    slug: 'aire',
    name: 'Aire',
    children: [
      CategoryNode(
        id: 11,
        slug: 'split',
        name: 'Split',
        children: [CategoryNode(id: 111, slug: 'inverter', name: 'Inverter')],
      ),
      CategoryNode(
        id: 12,
        slug: 'ducto',
        name: 'Ducto',
        children: [CategoryNode(id: 121, slug: 'piso', name: 'Piso')],
      ),
    ],
  ),
];

Future<void> _pump(
  WidgetTester tester, {
  List<CategoryNode> roots = _roots,
  bool disableAnimations = false,
}) => tester.pumpWidget(
  MaterialApp(
    theme: IprTheme.light(),
    localizationsDelegates: iprLocalizationsDelegates,
    supportedLocales: AppLocalizations.supportedLocales,
    builder: (context, child) => MediaQuery(
      data: MediaQuery.of(context)
          .copyWith(disableAnimations: disableAnimations),
      child: child!,
    ),
    home: Scaffold(
      body: SingleChildScrollView(child: CategoryTree(roots: roots)),
    ),
  ),
);

Finder _toggle(String slug) => find.byKey(ValueKey('category-toggle-$slug'));

void main() {
  group('CategoryTree · acordeón', () {
    testWidgets('abrir otra rama cierra la anterior (una sola abierta)', (
      tester,
    ) async {
      await _pump(tester);
      await tester.tap(_toggle('aire'));
      await tester.pumpAndSettle();
      expect(find.text('Split'), findsOneWidget);

      await tester.tap(_toggle('refri'));
      await tester.pumpAndSettle();
      expect(find.text('Cámaras'), findsOneWidget);
      expect(find.text('Split'), findsNothing);
      expect(find.text('Ducto'), findsNothing);
    });

    testWidgets('abrir un hermano en un nivel interno cierra al anterior', (
      tester,
    ) async {
      await _pump(tester, roots: _twinBranches);
      await tester.tap(_toggle('aire'));
      await tester.pumpAndSettle();
      await tester.tap(_toggle('split'));
      await tester.pumpAndSettle();
      expect(find.text('Inverter'), findsOneWidget);

      await tester.tap(_toggle('ducto'));
      await tester.pumpAndSettle();
      expect(find.text('Piso'), findsOneWidget);
      expect(find.text('Inverter'), findsNothing);
      // La raíz sigue abierta.
      expect(find.text('Split'), findsOneWidget);
    });

    testWidgets('una hoja no tiene botón de desplegar', (tester) async {
      await _pump(tester);
      await tester.tap(_toggle('aire'));
      await tester.pumpAndSettle();
      expect(_toggle('ducto'), findsNothing);
      expect(_toggle('split'), findsOneWidget);
    });

    testWidgets('con movimiento reducido el cambio es inmediato', (
      tester,
    ) async {
      await _pump(tester, disableAnimations: true);
      await tester.tap(_toggle('aire'));
      await tester.pump();
      expect(find.text('Split'), findsOneWidget);
    });

    testWidgets('texto al 200 % sin desbordar con ramas abiertas', (
      tester,
    ) async {
      tester.platformDispatcher.textScaleFactorTestValue = 2;
      addTearDown(tester.platformDispatcher.clearAllTestValues);
      await _pump(tester);
      await tester.tap(_toggle('aire'));
      await tester.pumpAndSettle();
      await tester.tap(_toggle('split'));
      await tester.pumpAndSettle();
      expect(tester.takeException(), isNull);
      expect(find.text('Inverter'), findsOneWidget);
    });

    testWidgets(
      'como la web, al expandir una rama NO se agrega la fila "Ver todo en"',
      (tester) async {
        await _pump(tester);
        await tester.tap(_toggle('aire'));
        await tester.pumpAndSettle();
        expect(find.textContaining('Ver todo en'), findsNothing);
        // Los hijos van directamente bajo la rama, en el orden del servidor.
        final splitY = tester.getTopLeft(find.text('Split')).dy;
        final ductoY = tester.getTopLeft(find.text('Ducto')).dy;
        expect(splitY, lessThan(ductoY));
      },
    );

    testWidgets('la sangría crece por nivel como la web (16, 26, 38 px)', (
      tester,
    ) async {
      await _pump(tester);
      await tester.tap(_toggle('aire'));
      await tester.pumpAndSettle();
      await tester.tap(_toggle('split'));
      await tester.pumpAndSettle();
      double left(String t) => tester.getTopLeft(find.text(t)).dx;
      // Raíz con ícono (16 + 20 + 8); los demás niveles, sin ícono.
      expect(left('Split') - left('Inverter'), -12);
    });
  });

  group('withMenuShortcuts · acceso directo «Equipos Mini Split»', () {
    final l10n = AppLocalizationsEs();
    const aire = CategoryNode(
      id: 1,
      slug: 'aire-acondicionado',
      name: 'Aire Acondicionado',
      children: [
        CategoryNode(
          id: 11,
          slug: 'equipos',
          name: 'Equipos de Aire Acondicionado',
          children: [
            CategoryNode(id: 111, slug: 'mini-splits', name: 'Mini Splits'),
          ],
        ),
        CategoryNode(id: 12, slug: 'tuberia', name: 'Tubería'),
      ],
    );

    test('va primero en Aire y abre el listado de la categoría real', () {
      final roots = withMenuShortcuts(const [aire], l10n);
      final first = roots.single.children.first;
      expect(first.name, 'Equipos Mini Split');
      expect(first.slug, 'mini-splits');
      expect(first.isLeaf, isTrue);
      expect(first.id, isNot(111), reason: 'no choca con la categoría real');
      expect(roots.single.children.length, aire.children.length + 1);
      expect(roots.single.children[1].slug, 'equipos');
    });

    test('sin la categoría destino no se muestra', () {
      const sinDestino = CategoryNode(
        id: 1,
        slug: 'aire-acondicionado',
        name: 'Aire Acondicionado',
        children: [CategoryNode(id: 12, slug: 'tuberia', name: 'Tubería')],
      );
      expect(withMenuShortcuts(const [sinDestino], l10n), const [sinDestino]);
    });

    test('otras divisiones no reciben el acceso directo', () {
      const refri = CategoryNode(
        id: 2,
        slug: 'refrigeracion',
        name: 'Refrigeración',
        children: [
          CategoryNode(id: 21, slug: 'mini-splits', name: 'Mini Splits'),
        ],
      );
      expect(withMenuShortcuts(const [refri], l10n), const [refri]);
    });
  });
}
