import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:ipr_mobile/core/errors/app_failure.dart';
import 'package:ipr_mobile/features/catalog/domain/entities/product_query.dart';
import 'package:ipr_mobile/features/catalog/presentation/controllers/product_list_controller.dart';
import 'package:ipr_mobile/shared/widgets/ui_state.dart';

import '../../../fixtures/catalog/catalog_fixtures.dart';
import '../../../fixtures/catalog/fake_catalog_bff.dart';
import '../../../mocks/fake_http_adapter.dart';

/// TC-101 · AC-009-5 · AC-011-6 · falla la carga de la tercera página de un
/// listado de 60 productos (`QA-CAT-MIXTA` extendida): se conserva lo ya
/// cargado, se reintenta solo esa página y el conteo final es 60 sin
/// repetidos. Complementa `product_list_controller_test.dart` (36 productos).
const scope = ListScope.category('qa-cat-mixta');

/// Productos por página del contrato (`ProductQuery.defaultPerPage`).
const int perPage = ProductQuery.defaultPerPage;

/// Tamaño del listado de la prueba: 24 + 24 + 12.
const totalProducts = 60;

Future<void> settle() async {
  for (var i = 0; i < 20; i++) {
    await Future<void>.delayed(Duration.zero);
  }
}

/// Ids `from..to` (ambos incluidos).
List<int> idsBetween(int from, int to) => [for (var i = from; i <= to; i++) i];

ProductListData dataOf(ProviderContainer c) {
  final state = c.read(productListProvider(scope));
  expect(state, isA<UiData<ProductListData>>(), reason: '$state');
  return (state as UiData<ProductListData>).value;
}

List<int> idsOf(ProductListData data) => [for (final p in data.items) p.id];

void main() {
  late FakeCatalogBff bff;
  late ProviderContainer container;

  /// Sirve las 3 páginas (24 + 24 + 12 = 60); la página 3 responde con
  /// [onPage3] mientras no sea nulo.
  void servePages({Responder? onPage3, int overlapOnPage3 = 0}) {
    bff.on('/products', (o) {
      final page = o.queryParameters['page'] as int;
      if (page == 3 && onPage3 != null) return onPage3(o);
      final from = (page - 1) * perPage + 1 - (page == 3 ? overlapOnPage3 : 0);
      final count = page < 3 ? perPage : totalProducts - 2 * perPage;
      return FakeHttpAdapter.json(
        productPage(
          products(count + (page == 3 ? overlapOnPage3 : 0), from: from),
          page: page,
          total: totalProducts,
          hasMore: page < 3,
        ),
      );
    });
  }

  ProductListController notifier() =>
      container.read(productListProvider(scope).notifier);

  Future<void> startWithTwoPagesLoaded() async {
    container = ProviderContainer(overrides: bff.overrides());
    addTearDown(container.dispose);
    container.listen(productListProvider(scope), (_, _) {});
    await settle();
    await notifier().loadMore(); // página 2
    await settle();
  }

  List<int> requestedPages() => [
    for (final r in bff.to('/products')) r.queryParameters['page']! as int,
  ];

  setUp(() => bff = FakeCatalogBff());

  group(
    'TC-101 · AC-009-5 · recorrido completo 3 páginas → 503 → reintento',
    () {
      test('se conservan las 48 ya cargadas, se reintenta solo la página 3 y '
          'quedan 60 únicos y en orden', () async {
        var failPage3 = true;
        servePages(
          onPage3: (o) => failPage3
              ? FakeHttpAdapter.problem(503, 'service_unavailable')
              : FakeHttpAdapter.json(
                  productPage(
                    products(
                      totalProducts - 2 * perPage,
                      from: 2 * perPage + 1,
                    ),
                    page: 3,
                    total: totalProducts,
                  ),
                ),
        );
        await startWithTwoPagesLoaded();

        var data = dataOf(container);
        expect(idsOf(data), idsBetween(1, 48));
        expect(data.total, totalProducts);
        expect(data.hasMore, isTrue);

        // Paso 1: desplazarse al final pide la página 3 y responde 503.
        await notifier().loadMore();
        await settle();

        // Paso 2: lo cargado sigue, en el mismo orden, y se ofrece reintentar.
        data = dataOf(container);
        expect(data.pageFailure, isA<ServiceUnavailable>());
        expect(data.loadingMore, isFalse);
        expect(data.refreshing, isFalse);
        expect(data.hasMore, isTrue, reason: 'la página 3 sigue pendiente');
        expect(data.nextPage, 3);
        expect(idsOf(data), idsBetween(1, 48));
        expect(data.resultCount, totalProducts);
        // Un fallo de página no es un fallo de listado: no hay UiFailure ni vacío.
        expect(
          container.read(productListProvider(scope)),
          isA<UiData<ProductListData>>(),
        );

        // Sin reintento explícito no se vuelve a pedir sola.
        final afterFailure = bff.to('/products').length;
        await notifier().loadMore();
        await notifier().loadMore();
        expect(bff.to('/products'), hasLength(afterFailure));

        // Paso 3: reintento con éxito.
        failPage3 = false;
        await notifier().loadMore(retry: true);
        await settle();

        // Paso 4: conteo final = 60, sin repetidos y sin pérdidas.
        data = dataOf(container);
        expect(data.items, hasLength(totalProducts));
        expect(data.items.map((p) => p.id).toSet(), hasLength(totalProducts));
        expect(idsOf(data), idsBetween(1, totalProducts));
        expect(data.pageFailure, isNull);
        expect(data.hasMore, isFalse);
        expect(data.loadingMore, isFalse);
        expect(data.resultCount, totalProducts);

        // Solo se reintentó la página 3: las páginas 1 y 2 se pidieron una vez
        // y no existe ninguna solicitud a la página 4.
        final pages = requestedPages();
        expect(pages.where((p) => p == 1), hasLength(1));
        expect(pages.where((p) => p == 2), hasLength(1));
        expect(pages.where((p) => p > 3), isEmpty);
        expect(pages.last, 3);
        expect(
          pages.where((p) => p == 3).length,
          greaterThan(1),
          reason: 'la 3 se pidió, falló y se reintentó',
        );

        // El reintento conserva el contexto: misma categoría y mismo tamaño.
        final retried = bff.to('/products').last.queryParameters;
        expect(retried['category'], 'qa-cat-mixta');
        expect(retried['perPage'], perPage);
      });

      test('si el reintento vuelve a fallar se mantiene todo y se puede '
          'reintentar otra vez hasta lograrlo', () async {
        var failPage3 = true;
        servePages(
          onPage3: (o) => failPage3
              ? FakeHttpAdapter.problem(503, 'service_unavailable')
              : FakeHttpAdapter.json(
                  productPage(
                    products(
                      totalProducts - 2 * perPage,
                      from: 2 * perPage + 1,
                    ),
                    page: 3,
                    total: totalProducts,
                  ),
                ),
        );
        await startWithTwoPagesLoaded();
        await notifier().loadMore();
        await settle();
        expect(dataOf(container).pageFailure, isA<ServiceUnavailable>());

        // Primer reintento: sigue en 503 y no se pierde nada.
        await notifier().loadMore(retry: true);
        await settle();
        var data = dataOf(container);
        expect(data.pageFailure, isA<ServiceUnavailable>());
        expect(data.loadingMore, isFalse);
        expect(idsOf(data), idsBetween(1, 48));

        // Segundo reintento: éxito.
        failPage3 = false;
        await notifier().loadMore(retry: true);
        await settle();
        data = dataOf(container);
        expect(data.pageFailure, isNull);
        expect(idsOf(data), idsBetween(1, totalProducts));
        expect(
          requestedPages().where((p) => p == 1 || p == 2),
          hasLength(2),
          reason: 'ni la 1 ni la 2 se vuelven a pedir',
        );
      });

      test('varios "Reintentar" a la vez emiten una sola solicitud de la '
          'página 3 y no duplican', () async {
        var failPage3 = true;
        servePages(
          onPage3: (o) => failPage3
              ? FakeHttpAdapter.problem(503, 'service_unavailable')
              : FakeHttpAdapter.json(
                  productPage(
                    products(
                      totalProducts - 2 * perPage,
                      from: 2 * perPage + 1,
                    ),
                    page: 3,
                    total: totalProducts,
                  ),
                ),
        );
        await startWithTwoPagesLoaded();
        await notifier().loadMore();
        await settle();
        expect(dataOf(container).pageFailure, isNotNull);

        failPage3 = false;
        final before = bff.to('/products').length;
        await Future.wait([
          notifier().loadMore(retry: true),
          notifier().loadMore(retry: true),
          notifier().loadMore(retry: true),
        ]);
        await settle();
        expect(bff.to('/products').length, before + 1);
        final data = dataOf(container);
        expect(data.items, hasLength(totalProducts));
        expect(data.items.map((p) => p.id).toSet(), hasLength(totalProducts));
      });

      test('AC-011-8 · si al recuperarse la página 3 repite ids ya cargados, '
          'no hay duplicados y el conteo sigue siendo 60', () async {
        var failPage3 = true;
        servePages(
          onPage3: (o) => failPage3
              ? FakeHttpAdapter.problem(503, 'service_unavailable')
              : FakeHttpAdapter.json(
                  productPage(
                    // 4 repetidos (45..48) + 12 nuevos (49..60).
                    products(
                      totalProducts - 2 * perPage + 4,
                      from: 2 * perPage + 1 - 4,
                    ),
                    page: 3,
                    total: totalProducts,
                  ),
                ),
        );
        await startWithTwoPagesLoaded();
        await notifier().loadMore();
        await settle();
        failPage3 = false;
        await notifier().loadMore(retry: true);
        await settle();
        final data = dataOf(container);
        expect(idsOf(data), idsBetween(1, totalProducts));
        expect(data.items.map((p) => p.id).toSet(), hasLength(totalProducts));
      });
    },
  );

  group('TC-101 · AC-009-5 · el tipo de fallo no cambia el comportamiento', () {
    final failures = <String, ({Responder respond, Matcher failure})>{
      '503': (
        respond: (_) => FakeHttpAdapter.problem(503, 'service_unavailable'),
        failure: isA<ServiceUnavailable>(),
      ),
      '500': (
        respond: (_) => FakeHttpAdapter.problem(500, 'internal_error'),
        failure: isA<AppFailure>(),
      ),
      'sin red': (
        respond: FakeHttpAdapter.connectionError,
        failure: isA<NoConnection>(),
      ),
      'tiempo agotado': (
        respond: FakeHttpAdapter.timeout,
        failure: isA<RequestTimeout>(),
      ),
    };

    for (final entry in failures.entries) {
      test(
        '${entry.key}: conserva 48, ofrece reintentar y recupera 60 únicos',
        () async {
          var fail = true;
          servePages(
            onPage3: (o) => fail
                ? entry.value.respond(o)
                : FakeHttpAdapter.json(
                    productPage(
                      products(
                        totalProducts - 2 * perPage,
                        from: 2 * perPage + 1,
                      ),
                      page: 3,
                      total: totalProducts,
                    ),
                  ),
          );
          await startWithTwoPagesLoaded();
          await notifier().loadMore();
          await settle();

          var data = dataOf(container);
          expect(data.pageFailure, entry.value.failure);
          expect(idsOf(data), idsBetween(1, 48));
          expect(data.loadingMore, isFalse);

          fail = false;
          await notifier().loadMore(retry: true);
          await settle();
          data = dataOf(container);
          expect(data.pageFailure, isNull);
          expect(idsOf(data), idsBetween(1, totalProducts));
        },
      );
    }
  });
}
