import 'package:flutter_test/flutter_test.dart';
import 'package:ipr_mobile/features/catalog/catalog.dart';
import 'package:material_ui/material_ui.dart';

import '../../../fixtures/catalog/catalog_fixtures.dart';
import '../../../fixtures/catalog/fake_catalog_bff.dart';
import '../../../mocks/fake_http_adapter.dart';
import 'catalog_harness.dart';

const _slug = 'elitech';

Map<String, dynamic> _landing() => {
  'data': {
    'slug': _slug,
    'blocks': [
      {
        'type': 'text',
        'title': 'Sobre la marca',
        'body': 'Contenido editorial de la marca.',
      },
    ],
  },
};

void main() {
  late FakeCatalogBff bff;

  setUp(() => bff = FakeCatalogBff());

  group('M4 · la tarjeta Liquidaciones se anuncia como un botón', () {
    testWidgets('rol de botón, etiqueta completa y una sola acción', (
      tester,
    ) async {
      final handle = tester.ensureSemantics();
      final visited = <String>[];
      await pumpCatalog(tester, const CatalogScreen(), bff, visited: visited);

      final card = find.bySemanticsLabel(
        'Liquidaciones. Precios especiales y ofertas vigentes',
      );
      expect(card, findsOneWidget);
      expect(
        tester.getSemantics(card),
        matchesSemantics(
          label: 'Liquidaciones. Precios especiales y ofertas vigentes',
          isButton: true,
          hasTapAction: true,
        ),
      );

      // La insignia y el subtítulo ya no se leen como nodos sueltos.
      expect(find.bySemanticsLabel('Ofertas'), findsNothing);

      await tester.tap(card);
      await settle(tester);
      expect(visited, ['/catalog/sale']);
      handle.dispose();
    });
  });

  group('M5 · el contenido de la marca se recupera tras un fallo', () {
    setUp(() {
      bff.on(
        '/products',
        (_) => FakeHttpAdapter.json(productPage(products(3), total: 3)),
      );
    });

    Future<void> pump(
      WidgetTester tester, {
      Size size = const Size(360, 3000),
    }) async {
      await pumpCatalog(
        tester,
        const BrandLandingScreen(slug: _slug),
        bff,
        size: size,
      );
      await settle(tester);
    }

    testWidgets('arrastrar para recargar reintenta el contenido editorial', (
      tester,
    ) async {
      var calls = 0;
      var online = false;
      bff.on('/brands/$_slug', (_) {
        calls++;
        return online
            ? FakeHttpAdapter.json(_landing())
            : FakeHttpAdapter.problem(503, 'service_unavailable');
      });

      await pump(tester, size: const Size(360, 800));
      // Sin el contenido editorial la pantalla muestra solo los productos.
      expect(find.text('Sobre la marca'), findsNothing);
      expect(find.text('3 resultados'), findsOneWidget);
      final callsBefore = calls;
      expect(callsBefore, greaterThanOrEqualTo(1));

      online = true;
      await tester.fling(
        find.byType(CustomScrollView),
        const Offset(0, 400),
        1000,
      );
      await settle(tester);

      expect(calls, greaterThan(callsBefore), reason: 'se volvió a pedir');
      expect(find.text('Sobre la marca'), findsOneWidget);
      expect(find.text('Contenido editorial de la marca.'), findsOneWidget);
    });

    testWidgets('al salir y volver a entrar no se reutiliza el fallo', (
      tester,
    ) async {
      var online = false;
      bff.on('/brands/$_slug', (_) {
        return online
            ? FakeHttpAdapter.json(_landing())
            : FakeHttpAdapter.problem(503, 'service_unavailable');
      });

      await pump(tester);
      expect(find.text('Sobre la marca'), findsNothing);

      // Se sale de la pantalla (se libera el proveedor) y se vuelve a entrar
      // con la red recuperada.
      await tester.pumpWidget(const SizedBox());
      online = true;
      await pump(tester);
      expect(find.text('Sobre la marca'), findsOneWidget);
    });
  });
}
