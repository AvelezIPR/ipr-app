import 'package:dio/dio.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:ipr_mobile/features/catalog/catalog.dart';
import 'package:ipr_mobile/shared/widgets/product_card.dart';
import 'package:material_ui/material_ui.dart';

import '../../../fixtures/catalog/catalog_fixtures.dart';
import '../../../fixtures/catalog/fake_catalog_bff.dart';
import '../../../mocks/fake_http_adapter.dart';
import 'catalog_harness.dart';

const _name = 'Válvula de expansión sin precio';

/// TC-053 · AC-012-2/3 · AC-030-1 · RF-012: un producto sin precio nunca
/// muestra una cifra (ni «$ 0»), no ofrece «Añadir al carrito» y sí «Más
/// información». Esta prueba cubre las dos listas que faltaban (marca y
/// Liquidaciones); inicio, listado, búsqueda, carrito y ficha ya tienen la
/// suya (`home_screen_test`, `product_list_screen_test`, `search_screen_test`,
/// `cart_screen_test`, `product_detail_screen_test`).
void main() {
  late FakeCatalogBff bff;

  setUp(() {
    ResponseBody page(RequestOptions _) => FakeHttpAdapter.json(
      productPage([
        product(1, name: _name, base: 'ProductSummary.on-request.json'),
        product(2, name: 'Producto con precio'),
      ], total: 2),
    );
    // La marca lista con `/products`; Liquidaciones, con `/liquidaciones`.
    bff = FakeCatalogBff()
      ..on('/products', page)
      ..on('/liquidaciones', page);
  });

  final lists = <String, Widget>{
    'landing de marca': const BrandLandingScreen(slug: 'elitech'),
    'Liquidaciones': const SaleScreen(),
  };

  for (final entry in lists.entries) {
    group('TC-053 · ${entry.key}', () {
      Finder onRequestCard() => find.ancestor(
        of: find.text(_name),
        matching: find.byType(ProductCard),
      );

      testWidgets('sin cifra de precio y con «Más información»', (
        tester,
      ) async {
        await pumpCatalog(tester, entry.value, bff);

        expect(onRequestCard(), findsOneWidget);
        // Solo la tarjeta sin precio ofrece «Más información».
        expect(find.text('Más información'), findsOneWidget);
        expect(
          find.descendant(
            of: onRequestCard(),
            matching: find.text('Más información'),
          ),
          findsOneWidget,
        );
        // Ninguna cifra en esa tarjeta: ni «$ 1.000» ni «$ 0».
        expect(
          find.descendant(
            of: onRequestCard(),
            matching: find.textContaining(r'$'),
          ),
          findsNothing,
        );
        expect(find.textContaining(RegExp(r'\$\s?0(?!\d|\.)')), findsNothing);
      });

      testWidgets('sin acción de añadir al carrito ni selector', (
        tester,
      ) async {
        await pumpCatalog(tester, entry.value, bff);
        expect(
          find.descendant(
            of: onRequestCard(),
            matching: find.byType(FilledButton),
          ),
          findsNothing,
        );
        expect(find.textContaining('Agregar'), findsNothing);
        expect(find.textContaining('Añadir'), findsNothing);
      });

      testWidgets('el producto con precio de la misma lista sí lo muestra', (
        tester,
      ) async {
        await pumpCatalog(tester, entry.value, bff);
        final priced = find.ancestor(
          of: find.text('Producto con precio'),
          matching: find.byType(ProductCard),
        );
        expect(
          find.descendant(of: priced, matching: find.textContaining(r'$')),
          findsWidgets,
        );
      });

      testWidgets('tocar la tarjeta abre su ficha, sin sesión', (tester) async {
        final visited = <String>[];
        await pumpCatalog(tester, entry.value, bff, visited: visited);
        await tester.tap(find.text(_name));
        await settle(tester);
        expect(visited.last, '/product/producto-1');
        // Visitante: ninguna solicitud lleva Authorization.
        expect(
          bff.requests.every((r) => !r.headers.containsKey('Authorization')),
          isTrue,
        );
      });
    });
  }
}
