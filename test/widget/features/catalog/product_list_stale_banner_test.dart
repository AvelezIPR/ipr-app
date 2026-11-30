import 'package:flutter_test/flutter_test.dart';
import 'package:ipr_mobile/core/storage/cache_store.dart';
import 'package:ipr_mobile/features/cart/data/repositories/api_cart_validation_repository.dart';
import 'package:ipr_mobile/features/catalog/catalog.dart';
import 'package:ipr_mobile/shared/widgets/product_card.dart';
import 'package:ipr_mobile/shared/widgets/state_widgets.dart';
import 'package:material_ui/material_ui.dart';

import '../../../fixtures/catalog/catalog_fixtures.dart';
import '../../../fixtures/catalog/fake_catalog_bff.dart';
import '../../../mocks/fake_http_adapter.dart';
import 'catalog_harness.dart';

/// TC-105 · RNF-022 · flutter_app_architecture §7.4 (parte de listado): un
/// listado con datos `stale` muestra "Mostrando información guardada; puede
/// no estar actualizada." y no ofrece ninguna acción de compra a partir de
/// ese precio (la compra solo existe en ficha y carrito, que revalidan:
/// véase `stale_cart_revalidation_test.dart`).
const screen = ProductListScreen(categorySlug: 'minisplit');

const staleBannerText =
    'Mostrando información guardada; puede no estar actualizada.';

void main() {
  late FakeCatalogBff bff;

  setUp(() => bff = FakeCatalogBff());

  void serveListing({bool stale = false}) {
    bff.on(
      '/products',
      (_) => FakeHttpAdapter.json(
        productPage(products(6), total: 6),
        headers: stale
            ? {
                'x-ipr-data-state': ['stale'],
              }
            : const {},
      ),
    );
  }

  /// Ninguna tarjeta ofrece añadir/pagar y el listado no tocó la
  /// revalidación del carrito.
  void expectNoPurchaseAction(WidgetTester tester) {
    expect(find.byType(ProductCard), findsWidgets);
    expect(
      find.descendant(
        of: find.byType(ProductCard),
        matching: find.byType(FilledButton),
      ),
      findsNothing,
    );
    expect(find.textContaining('Agregar'), findsNothing);
    expect(find.textContaining('Añadir'), findsNothing);
    expect(find.text('Pagar'), findsNothing);
    expect(bff.to(ApiCartValidationRepository.path), isEmpty);
  }

  group('TC-105 · RNF-022 · StaleBanner en el listado', () {
    testWidgets('control: con datos vigentes no hay aviso de obsoleto', (
      tester,
    ) async {
      serveListing();
      await pumpCatalog(tester, screen, bff);
      expect(find.byType(StaleBanner), findsNothing);
      expect(find.text(staleBannerText), findsNothing);
      expect(find.text('Producto de prueba 1'), findsOneWidget);
    });

    testWidgets('dato guardado caducado y sin red: listado con el aviso de obsoleto y '
        'sin acción de compra', (tester) async {
      var now = DateTime(2026, 11, 30, 10);
      final cache = MemoryCacheStore(now: () => now);
      serveListing();
      await pumpCatalog(tester, screen, bff, cache: cache);
      expect(find.byType(StaleBanner), findsNothing);

      // Nueva apertura 2 h después (vencido, vigente como obsoleto) y sin red.
      now = now.add(const Duration(hours: 2));
      bff.on('/products', FakeHttpAdapter.connectionError);
      await tester.pumpWidget(const SizedBox());
      await pumpCatalog(tester, screen, bff, cache: cache);

      expect(find.byType(StaleBanner), findsOneWidget);
      expect(find.text(staleBannerText), findsOneWidget);
      // El dato guardado se muestra (nunca "sin resultados"), con su precio
      // informativo: la autoridad del precio es la revalidación del carrito.
      expect(find.text('Producto de prueba 1'), findsOneWidget);
      expect(find.text(r'$ 1.445.000'), findsWidgets);
      expect(find.text('No hay productos en esta categoría'), findsNothing);
      expectNoPurchaseAction(tester);
    });

    testWidgets(
      'el servidor sirve el listado como obsoleto (X-IPR-Data-State: stale): '
      'aviso visible y sin acción de compra',
      (tester) async {
        serveListing(stale: true);
        await pumpCatalog(tester, screen, bff);

        expect(find.byType(StaleBanner), findsOneWidget);
        expect(find.text(staleBannerText), findsOneWidget);
        expect(find.text('Producto de prueba 1'), findsOneWidget);
        expectNoPurchaseAction(tester);
      },
    );

    testWidgets('recuperada la red y refrescado, el aviso desaparece', (
      tester,
    ) async {
      serveListing(stale: true);
      await pumpCatalog(tester, screen, bff);
      expect(find.text(staleBannerText), findsOneWidget);

      serveListing();
      await tester.fling(
        find.byType(CustomScrollView),
        const Offset(0, 400),
        1000,
      );
      await settle(tester);
      expect(find.byType(StaleBanner), findsNothing);
      expect(find.text('Producto de prueba 1'), findsOneWidget);
    });
  });
}
