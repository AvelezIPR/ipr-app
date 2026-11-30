import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:ipr_mobile/core/errors/app_failure.dart';
import 'package:ipr_mobile/core/network/result.dart';
import 'package:ipr_mobile/core/providers.dart';
import 'package:ipr_mobile/features/cart/data/repositories/api_cart_validation_repository.dart';
import 'package:ipr_mobile/features/cart/domain/rules/checkout_gate.dart';
import 'package:ipr_mobile/features/catalog/domain/entities/product_query.dart';
import 'package:ipr_mobile/features/catalog/presentation/controllers/product_list_controller.dart';
import 'package:ipr_mobile/shared/domain/money.dart';
import 'package:ipr_mobile/shared/domain/price_status.dart';
import 'package:ipr_mobile/shared/widgets/ui_state.dart';

import '../../../fixtures/catalog/catalog_fixtures.dart';
import '../../../fixtures/catalog/fake_catalog_bff.dart';
import '../../../mocks/fake_http_adapter.dart';
import '../../../mocks/test_clients.dart';
import 'cart_test_support.dart';

/// TC-105 · RNF-022 · flutter_app_architecture §7.4: un listado con
/// `dataState: stale` (el BFF sirve `X-IPR-Data-State: stale`) se marca como
/// posiblemente desactualizado y la compra no usa ese precio como autoridad:
/// la revalidación del carrito (`POST /cart/validate`) sigue siendo
/// obligatoria. Cableado de producción de punta a punta (catálogo + carrito
/// con repositorios reales sobre un BFF simulado).
const scope = ListScope.category('minisplit');

/// Id que coincide con la línea de `CartValidation.*.json` (precio vigente
/// 110.000 en el servidor).
const int productId = 4521;

/// Precio guardado en el listado desactualizado (el de `ProductSummary.priced`).
const Priced staleListPrice = Priced(Money(1445000));
const Priced serverPrice = Priced(Money(110000));

Future<void> settle() async {
  for (var i = 0; i < 20; i++) {
    await Future<void>.delayed(Duration.zero);
  }
}

ProductListData dataOf(ProviderContainer c) {
  final state = c.read(productListProvider(scope));
  expect(state, isA<UiData<ProductListData>>(), reason: '$state');
  return (state as UiData<ProductListData>).value;
}

/// `CartValidation.price-changed.json` con el precio unitario (y el subtotal)
/// de la línea 4521 en [pesos].
Map<String, dynamic> _validationBodyWithPrice(int pesos) {
  final body = cartFixtureBody('CartValidation.price-changed.json');
  final data = body['data'] as Map<String, dynamic>;
  final line = (data['lines'] as List<dynamic>).single as Map<String, dynamic>;
  final product = line['product'] as Map<String, dynamic>;
  (product['price'] as Map<String, dynamic>)['amount'] = pesos;
  line['lineSubtotal'] = pesos;
  (data['informativeSubtotal'] as Map<String, dynamic>)['amount'] = pesos;
  return body;
}

void main() {
  late FakeCatalogBff bff;
  late ProviderContainer container;

  setUp(() {
    // El listado llega marcado como obsoleto por el propio servidor.
    bff = FakeCatalogBff()
      ..on(
        '/products',
        (_) => FakeHttpAdapter.json(
          productPage([product(productId)]),
          headers: {
            'x-ipr-data-state': ['stale'],
          },
        ),
      );
    container = ProviderContainer(
      overrides: cartOverrides(
        extra: [
          apiClientProvider.overrideWithValue(
            buildTestClient(adapter: bff.adapter).client,
          ),
        ],
      ),
    );
    addTearDown(container.dispose);
    // Mantiene vivo el proveedor autoDispose durante la prueba.
    container.listen(productListProvider(scope), (_, _) {});
  });

  /// Listado desactualizado cargado y producto añadido al carrito con la
  /// instantánea (precio viejo) del listado.
  Future<CartController> addFromStaleListing() async {
    await settle();
    final state = container.read(productListProvider(scope));
    expect(state, isA<UiData<ProductListData>>());
    expect((state as UiData<ProductListData>).stale, isTrue);
    final item = dataOf(container).items.single;
    expect(item.price, staleListPrice);

    final cart = await loadedCart(container);
    final result = await cart.add(item.id, 1, snapshot: item);
    expect(result, isA<Ok<void>>());
    return cart;
  }

  group('TC-105 · RNF-022 · listado obsoleto marcado', () {
    test('el listado servido como stale se marca stale y conserva sus datos '
        'para mostrarlos con aviso', () async {
      await settle();
      final state = container.read(productListProvider(scope));
      expect(state, isA<UiData<ProductListData>>());
      expect((state as UiData<ProductListData>).stale, isTrue);
      expect(dataOf(container).items.single.price, staleListPrice);
      // Ver el listado no toca el carrito ni lo revalida por su cuenta.
      expect(bff.to(ApiCartValidationRepository.path), isEmpty);
    });
  });

  group('TC-105 · la compra no toma el precio del listado obsoleto como '
      'autoridad', () {
    test('antes de revalidar el carrito NO está listo para pagar', () async {
      await addFromStaleListing();
      expect(container.read(cartReadinessProvider), CartReadiness.unverified);
      expect(container.read(cartProvider).validation, isNull);
      expect(bff.to(ApiCartValidationRepository.path), isEmpty);
    });

    test('"Pagar" revalida siempre: el precio mostrado es el del servidor, '
        'el cambio exige aceptación y la petición no lleva precios', () async {
      bff.on(
        ApiCartValidationRepository.path,
        (_) => FakeHttpAdapter.json(
          cartFixtureBody('CartValidation.price-changed.json'),
        ),
      );
      final cart = await addFromStaleListing();

      final attempt = await cart.attemptCheckout();

      // La compra queda condicionada: se pidió el precio vigente y, como
      // difiere del guardado, se bloquea hasta que el usuario lo acepte.
      expect(attempt, CartCheckoutAttempt.blocked);
      expect(
        container.read(cartReadinessProvider),
        CartReadiness.pendingChanges,
      );
      final validations = bff.to(ApiCartValidationRepository.path);
      expect(validations, hasLength(1));
      expect(validations.single.data, {
        'items': [
          {'id': productId, 'quantity': 1},
        ],
      });

      // Autoridad = servidor: ni la línea ni el subtotal usan 1.445.000.
      final overview = container.read(cartOverviewProvider);
      expect(overview.lines.single.unitPrice, serverPrice);
      expect(overview.subtotal.amount, const Money(110000));
      final change = container.read(cartProvider).changes[productId]!;
      expect(change.previousPrice, staleListPrice);
      expect(change.currentPrice, serverPrice);

      // Aceptado el cambio de precio, la compra puede continuar.
      cart.acceptChanges();
      expect(container.read(cartReadinessProvider), CartReadiness.ready);
    });

    test('si la revalidación falla (503 o sin red) no se puede pagar con el '
        'precio del listado obsoleto y las líneas se conservan', () async {
      final failures = <Responder>[
        (_) => FakeHttpAdapter.problem(503, 'service_unavailable'),
        FakeHttpAdapter.connectionError,
      ];
      final cart = await addFromStaleListing();
      for (final failure in failures) {
        bff.on(ApiCartValidationRepository.path, failure);

        final attempt = await cart.attemptCheckout();

        expect(attempt, CartCheckoutAttempt.verificationFailed);
        expect(container.read(cartReadinessProvider), CartReadiness.unverified);
        final state = container.read(cartProvider);
        expect(state.validationFailure, isA<AppFailure>());
        expect(state.lines.single.productId, productId);
        expect(state.lines.single.quantity, 1);
        expect(state.validation, isNull);
      }
      // Cada intento volvió a pedir la verificación: no se reutiliza nada.
      expect(bff.to(ApiCartValidationRepository.path), hasLength(2));
    });

    test('si el servidor confirma el mismo precio del listado, "Pagar" avanza '
        'tras revalidar', () async {
      bff.on(
        ApiCartValidationRepository.path,
        (_) => FakeHttpAdapter.json(_validationBodyWithPrice(1445000)),
      );
      final cart = await addFromStaleListing();
      expect(await cart.attemptCheckout(), CartCheckoutAttempt.proceed);
      expect(bff.to(ApiCartValidationRepository.path), hasLength(1));
    });
  });
}
