import 'package:flutter_test/flutter_test.dart';
import 'package:ipr_mobile/features/catalog/catalog.dart';
import 'package:ipr_mobile/shared/widgets/product_card.dart';
import 'package:material_ui/material_ui.dart';

import '../../../fixtures/catalog/catalog_fixtures.dart';
import '../../../fixtures/catalog/fake_catalog_bff.dart';
import '../../../mocks/fake_http_adapter.dart';
import 'catalog_harness.dart';

/// TC-101 · AC-009-5 · AC-011-6 · RF-009 · RF-011: la tercera página de un
/// listado de 60 productos (`QA-CAT-MIXTA` extendida: 24 + 24 + 12) responde
/// 503. Se conserva lo cargado, el pie ofrece "Reintentar" solo para esa
/// página y, al lograrlo, quedan 60 tarjetas sin repetidos.
const screen = ProductListScreen(categorySlug: 'qa-cat-mixta');

const int perPage = 24;
const int totalProducts = 60;

/// Pantalla alta: se construyen todas las tarjetas cargadas y, como la lista
/// no llena el desplazamiento, se piden solas las páginas siguientes.
const Size tallScreen = Size(360, 16000);

void main() {
  late FakeCatalogBff bff;
  var failPage3 = true;

  setUp(() {
    bff = FakeCatalogBff();
    failPage3 = true;
    bff.on('/products', (o) {
      final page = o.queryParameters['page'] as int;
      if (page == 3 && failPage3) {
        return FakeHttpAdapter.problem(503, 'service_unavailable');
      }
      final count = page < 3 ? perPage : totalProducts - 2 * perPage;
      return FakeHttpAdapter.json(
        productPage(
          products(count, from: (page - 1) * perPage + 1),
          page: page,
          total: totalProducts,
          hasMore: page < 3,
        ),
      );
    });
  });

  List<int> requestedPages() => [
    for (final r in bff.to('/products')) r.queryParameters['page']! as int,
  ];

  /// Número `N` de cada "Producto de prueba N" que hay en pantalla, en orden
  /// de aparición (una entrada por tarjeta).
  List<int> shownNumbers(WidgetTester tester) => [
    for (final card in tester.widgetList<ProductCard>(find.byType(ProductCard)))
      int.parse(card.product.name.replaceFirst('Producto de prueba ', '')),
  ];

  group('TC-101 · AC-009-5 · falla la página 3 de un listado de 60', () {
    testWidgets('conserva las 48 tarjetas, ofrece "Reintentar" y no muestra '
        'error de pantalla completa ni "sin resultados"', (tester) async {
      await pumpCatalog(tester, screen, bff, size: tallScreen);
      await settle(tester);

      // Lo cargado (páginas 1 y 2) sigue visible y en orden.
      expect(shownNumbers(tester), [for (var i = 1; i <= 48; i++) i]);
      expect(find.text('Producto de prueba 1'), findsOneWidget);
      expect(find.text('Producto de prueba 48'), findsOneWidget);
      expect(find.text('Producto de prueba 49'), findsNothing);

      // Pie con el motivo y un único "Reintentar" para esa página.
      expect(
        find.text('La tienda no está disponible en este momento.'),
        findsOneWidget,
      );
      expect(find.text('Reintentar'), findsOneWidget);
      expect(find.text('Sin resultados'), findsNothing);
      expect(find.text('No hay productos en esta categoría'), findsNothing);
      // La lista no se marca como terminada: falta la página 3.
      expect(find.text('Llegaste al final'), findsNothing);

      // Sin tocar "Reintentar" no se vuelve a pedir sola.
      final before = requestedPages().length;
      await settle(tester);
      await settle(tester);
      expect(requestedPages(), hasLength(before));
    });

    testWidgets('"Reintentar" pide solo la página 3 y deja 60 tarjetas únicas '
        'y en orden', (tester) async {
      await pumpCatalog(tester, screen, bff, size: tallScreen);
      await settle(tester);
      expect(find.text('Reintentar'), findsOneWidget);
      final failedAttempts = requestedPages().where((p) => p == 3).length;
      expect(failedAttempts, greaterThan(0));

      failPage3 = false;
      await tester.tap(find.text('Reintentar'));
      await settle(tester);

      // Criterio de aprobación: conteo final = 60 sin repetidos.
      final numbers = shownNumbers(tester);
      expect(numbers, hasLength(totalProducts));
      expect(numbers.toSet(), hasLength(totalProducts));
      expect(numbers, [for (var i = 1; i <= totalProducts; i++) i]);
      expect(find.text('Reintentar'), findsNothing);
      expect(
        find.text('La tienda no está disponible en este momento.'),
        findsNothing,
      );
      expect(find.text('Llegaste al final'), findsOneWidget);

      // Solo se repitió la página 3: la 1 y la 2 se pidieron una vez y nunca
      // hubo una página 4.
      final pages = requestedPages();
      expect(pages.where((p) => p == 1), hasLength(1));
      expect(pages.where((p) => p == 2), hasLength(1));
      expect(pages.where((p) => p == 3), hasLength(failedAttempts + 1));
      expect(pages.where((p) => p > 3), isEmpty);
      expect(tester.takeException(), isNull);
    });

    testWidgets('si el reintento vuelve a fallar, todo se conserva y se puede '
        'volver a reintentar', (tester) async {
      await pumpCatalog(tester, screen, bff, size: tallScreen);
      await settle(tester);

      // Primer "Reintentar": sigue en 503.
      await tester.tap(find.text('Reintentar'));
      await settle(tester);
      expect(find.text('Reintentar'), findsOneWidget);
      expect(
        find.text('La tienda no está disponible en este momento.'),
        findsOneWidget,
      );
      expect(shownNumbers(tester), [for (var i = 1; i <= 48; i++) i]);

      // Segundo "Reintentar": éxito.
      failPage3 = false;
      await tester.tap(find.text('Reintentar'));
      await settle(tester);
      expect(shownNumbers(tester), [
        for (var i = 1; i <= totalProducts; i++) i,
      ]);
      expect(find.text('Reintentar'), findsNothing);
    });
  });
}
