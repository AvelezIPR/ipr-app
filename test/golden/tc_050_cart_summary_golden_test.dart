// `goldenTest` registra la prueba y devuelve un Future que no hay que esperar
// (patrón documentado de alchemist), por eso se ignora `discarded_futures`.
// ignore_for_file: discarded_futures

import 'package:alchemist/alchemist.dart';
import 'package:go_router/go_router.dart';
import 'package:ipr_mobile/core/network/result.dart';
import 'package:ipr_mobile/core/storage/durable_store.dart';
import 'package:ipr_mobile/features/cart/cart.dart';
import 'package:ipr_mobile/features/cart/data/mappers/cart_storage_codec.dart';
import 'package:ipr_mobile/features/cart/domain/entities/cart.dart';
import 'package:ipr_mobile/shared/navigation/routes.dart';
import 'package:material_ui/material_ui.dart';

import '../unit/features/cart/cart_test_support.dart';
import 'support/paridad_goldens_support.dart';

/// Carrito de `TC-050`: dos ítems con precio (100.000 y 50.000) y un
/// `P-SINPRECIO` (4551, cantidad 3) que no debe sumar ni verse como "$ 0".
Widget _cartScene({required double textScale, required Size size}) {
  final store = MemoryDurableStore({
    CartStorageCodec.storageKey: CartStorageCodec.encode(
      Cart([
        lineOf(4521, 1),
        lineOf(4522, 1, price: 50000),
        lineOf(4551, 3, price: 0),
      ]),
    ),
  });
  final validation = FakeCartValidationRepository([
    Ok(
      validationOf([
        availableLine(4521, 1),
        availableLine(4522, 1, price: 50000),
        const ValidatedCartLine(
          id: 4551,
          quantity: 3,
          status: CartLineStatus.priceOnRequest,
        ),
      ], subtotal: 150000),
    ),
  ]);
  final router = GoRouter(
    routes: [
      GoRoute(
        path: '/',
        builder: (_, _) => const Scaffold(body: CartScreen()),
      ),
      for (final path in [Routes.checkout, Routes.catalog, Routes.login])
        GoRoute(builder: (_, _) => const Scaffold(), path: path),
    ],
  );
  return goldenScreen(
    size: size,
    textScale: textScale,
    overrides: cartOverrides(durable: store, validation: validation),
    router: router,
  );
}

void main() {
  runCiGoldens(() {
    goldenTest(
      'TC-050 · AC-051-1/2/3/5 · resumen del carrito a 360 dp y texto x1.0',
      fileName: 'tc_050_cart_summary_x1.0',
      builder: () => GoldenTestGroup(
        columns: 1,
        children: [
          GoldenTestScenario(
            name: 'subtotal informativo, aviso y P-SINPRECIO',
            child: _cartScene(textScale: 1, size: const Size(360, 1350)),
          ),
        ],
      ),
    );

    goldenTest(
      'TC-050 · AC-051-1/2/3/5 · resumen del carrito a 360 dp y texto x2.0',
      fileName: 'tc_050_cart_summary_x2.0',
      builder: () => GoldenTestGroup(
        columns: 1,
        children: [
          GoldenTestScenario(
            name: 'subtotal informativo, aviso y P-SINPRECIO',
            child: _cartScene(textScale: 2, size: const Size(360, 3200)),
          ),
        ],
      ),
    );
  });
}
