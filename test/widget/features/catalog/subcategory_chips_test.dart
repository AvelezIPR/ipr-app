import 'package:flutter_test/flutter_test.dart';
import 'package:ipr_mobile/features/catalog/catalog.dart';
import 'package:ipr_mobile/features/catalog/domain/entities/category_node.dart';
import 'package:ipr_mobile/features/catalog/presentation/widgets/subcategory_chips.dart';
import 'package:ipr_mobile/shared/widgets/product_card.dart';
import 'package:material_ui/material_ui.dart';

import '../../../fixtures/catalog/catalog_fixtures.dart';
import '../../../fixtures/catalog/fake_catalog_bff.dart';
import '../../../mocks/fake_http_adapter.dart';
import '../../../mocks/pump_app.dart';
import 'catalog_harness.dart';

const _root = ProductListScreen(categorySlug: 'aire-acondicionado');

Finder _chip(String name) => find.widgetWithText(OutlinedButton, name);

void main() {
  late FakeCatalogBff bff;

  setUp(() {
    bff = FakeCatalogBff()
      ..on(
        '/products',
        (_) => FakeHttpAdapter.json(productPage(products(6), total: 6)),
      );
  });

  group(
    'Listado de categoría · chips de subcategorías (paridad con la web)',
    () {
      testWidgets('una categoría con hijos y productos los muestra arriba', (
        tester,
      ) async {
        await pumpCatalog(tester, _root, bff);

        expect(find.byType(ProductCard), findsWidgets);
        expect(_chip('Minisplit'), findsOneWidget);
        expect(_chip('Cassette'), findsOneWidget);
        // Arriba del listado: antes de «Filtros» y de las tarjetas.
        final chipY = tester.getTopLeft(_chip('Minisplit')).dy;
        expect(chipY, lessThan(tester.getTopLeft(find.text('Filtros')).dy));
        expect(
          chipY,
          lessThan(tester.getTopLeft(find.byType(ProductCard).first).dy),
        );
        // Solo hijos directos.
        expect(find.text('Cassette inverter'), findsNothing);
      });

      testWidgets('cada chip mide al menos 48 dp y navega a su categoría', (
        tester,
      ) async {
        final visited = <String>[];
        await pumpCatalog(tester, _root, bff, visited: visited);

        for (final name in ['Minisplit', 'Cassette']) {
          final size = tester.getSize(_chip(name));
          expect(size.height, greaterThanOrEqualTo(48), reason: name);
          expect(size.width, greaterThanOrEqualTo(48), reason: name);
        }
        await tester.tap(_chip('Minisplit'));
        await settle(tester);
        expect(visited, ['/catalog/list?category=minisplit']);
      });

      testWidgets(
        'la fila anuncia «Subcategorías» y se desplaza en horizontal',
        (tester) async {
          final handle = tester.ensureSemantics();
          await pumpCatalog(tester, _root, bff);
          expect(find.bySemanticsLabel('Subcategorías'), findsOneWidget);
          final scroll = tester.widget<SingleChildScrollView>(
            find.descendant(
              of: find.byType(SubcategoryChips),
              matching: find.byType(SingleChildScrollView),
            ),
          );
          expect(scroll.scrollDirection, Axis.horizontal);
          handle.dispose();
        },
      );

      testWidgets('una categoría hoja no muestra la fila', (tester) async {
        await pumpCatalog(
          tester,
          const ProductListScreen(categorySlug: 'minisplit'),
          bff,
        );
        expect(find.byType(SubcategoryChips), findsNothing);
      });

      testWidgets(
        'la categoría vacía no repite los chips (los trae su tarjeta)',
        (tester) async {
          bff.on('/products', (_) => FakeHttpAdapter.json(productPage([])));
          await pumpCatalog(tester, _root, bff);
          expect(find.byType(SubcategoryChips), findsNothing);
          expect(find.text('Subcategorías disponibles'), findsOneWidget);
          expect(find.text('Minisplit'), findsOneWidget);
        },
      );

      testWidgets('al 200 % en 320x568 no desborda y se llega a todos', (
        tester,
      ) async {
        await pumpCatalog(
          tester,
          _root,
          bff,
          textScale: 2,
          size: const Size(320, 568),
        );
        expect(tester.takeException(), isNull);
        expect(_chip('Minisplit'), findsOneWidget);
        await tester.scrollUntilVisible(
          _chip('Cassette'),
          100,
          scrollable: find
              .descendant(
                of: find.byType(SubcategoryChips),
                matching: find.byType(Scrollable),
              )
              .first,
        );
        expect(tester.takeException(), isNull);
        expect(_chip('Cassette'), findsOneWidget);
      });
    },
  );

  group('SubcategoryChips · lectura tolerante', () {
    Future<void> pumpChips(WidgetTester tester, List<CategoryNode> nodes) =>
        pumpApp(tester, SubcategoryChips(subcategories: nodes));

    testWidgets('descarta nodos sin nombre o sin slug', (tester) async {
      await pumpChips(tester, const [
        CategoryNode(id: 1, slug: '', name: 'Sin slug'),
        CategoryNode(id: 2, slug: 'sin-nombre', name: '  '),
        CategoryNode(id: 3, slug: 'ok', name: 'Válida'),
      ]);
      expect(find.byType(OutlinedButton), findsOneWidget);
      expect(find.text('Válida'), findsOneWidget);
    });

    testWidgets('sin ningún nodo válido no pinta nada', (tester) async {
      await pumpChips(tester, const [
        CategoryNode(id: 1, slug: '', name: 'Sin slug'),
      ]);
      expect(find.byType(OutlinedButton), findsNothing);
      expect(find.byType(SingleChildScrollView), findsNothing);
    });
  });
}
