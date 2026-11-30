import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:ipr_mobile/core/providers.dart';
import 'package:ipr_mobile/core/storage/durable_store.dart';
import 'package:ipr_mobile/features/cart/data/mappers/cart_storage_codec.dart';
import 'package:ipr_mobile/features/cart/domain/entities/cart_line.dart';

import '../../../mocks/fake_http_adapter.dart';
import '../../../mocks/test_clients.dart';
import 'cart_test_support.dart';

/// Líneas del carrito sintético `C3` como pares id → cantidad.
const _c3 = <int, int>{4521: 3, 4522: 1, 4523: 7};

/// Los fallos en secuencia de TC-102, cada uno como respuesta del BFF.
final _scenarios = <String, Responder>{
  'sin red': FakeHttpAdapter.connectionError,
  'tiempo agotado': FakeHttpAdapter.timeout,
  '500': (_) => FakeHttpAdapter.problem(500, 'internal_error'),
  '503': (_) => FakeHttpAdapter.problem(503, 'service_unavailable'),
  '401 (sesión vencida, el refresh falla)': (_) =>
      FakeHttpAdapter.problem(401, 'unauthorized'),
  '404': (_) => FakeHttpAdapter.problem(404, 'not_found'),
};

Map<int, int> _quantities(Iterable<CartLine> lines) => {
  for (final line in lines) line.productId: line.quantity,
};

void main() {
  group('TC-102 · AC-009-4 · ningún error borra el carrito', () {
    for (final entry in _scenarios.entries) {
      test('${entry.key}: tras revalidar, reintentar y reabrir el carrito '
          'quedan las mismas líneas y cantidades', () async {
        final adapter = FakeHttpAdapter()..fallback = entry.value;
        final store = MemoryDurableStore();
        ProviderContainer open() => ProviderContainer(
          overrides: cartOverrides(
            durable: store,
            extra: [
              apiClientProvider.overrideWithValue(
                buildTestClient(adapter: adapter).client,
              ),
            ],
          ),
        );

        final container = open();
        addTearDown(container.dispose);
        final cart = await loadedCart(container);
        for (final line in _c3.entries) {
          await cart.add(line.key, line.value);
        }
        expect(
          _quantities(container.read(cartProvider).lines),
          _c3,
          reason: 'precondición: carrito C3',
        );

        // Falla, y se reintenta: dos intentos seguidos.
        await cart.revalidate();
        await cart.revalidate();
        expect(adapter.requests, hasLength(2));
        expect(
          _quantities(container.read(cartProvider).lines),
          _c3,
          reason: 'tras el error y el reintento',
        );

        // Lo guardado en el dispositivo tampoco cambió...
        expect(
          _quantities(
            CartStorageCodec.decode(store.data[CartStorageCodec.storageKey])
                .lines,
          ),
          _c3,
          reason: 'almacén duradero',
        );

        // ...y al "reabrir la app" el carrito sigue idéntico.
        final reopened = open();
        addTearDown(reopened.dispose);
        await loadedCart(reopened);
        expect(
          _quantities(reopened.read(cartProvider).lines),
          _c3,
          reason: 'carrito reabierto',
        );
      });
    }
  });
}
