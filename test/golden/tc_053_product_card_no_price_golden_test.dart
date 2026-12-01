// `goldenTest` registra la prueba y devuelve un Future que no hay que esperar
// (patrón documentado de alchemist), por eso se ignora `discarded_futures`.
// ignore_for_file: discarded_futures

import 'package:alchemist/alchemist.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:ipr_mobile/shared/domain/price_status.dart';
import 'package:ipr_mobile/shared/domain/product_summary.dart';
import 'package:ipr_mobile/shared/domain/stock_status.dart';
import 'package:ipr_mobile/shared/widgets/product_card.dart';
import 'package:material_ui/material_ui.dart';

import '../mocks/pump_app.dart';
import '../mocks/test_providers.dart';
import 'support/paridad_goldens_support.dart';

/// `P-SINPRECIO` (TC-053): producto sin precio en WooCommerce, equivalente a
/// `ProductSummary.on-request.json` (`price.status = on_request`).
///
/// La tarjeta debe mostrar «Más información» y ninguna cifra (IR-02: nunca
/// "$0"). Sin imagen, para que el golden sea determinista (SC-043).
const _pSinPrecio = ProductSummary(
  id: 102,
  slug: 'valvula-sin-precio',
  name: 'Válvula de expansión sin precio',
  sku: '600-0001',
  brandName: 'Refco',
  price: OnRequest(),
  availability: StockStatus.inStock,
);

Widget _card(ProductSummary product, {required double textScale}) =>
    goldenWidget(
      ProductCard(product: product, onTap: () {}),
      textScale: textScale,
      overrides: testOverrides(),
    );

void main() {
  runCiGoldens(() {
    for (final scale in [1.0, 2.0]) {
      goldenTest(
        'TC-053 · AC-012-1 · ProductCard sin precio a 360 dp y texto x$scale',
        fileName: 'tc_053_product_card_no_price_x${scale.toStringAsFixed(1)}',
        builder: () => GoldenTestGroup(
          columns: 1,
          children: [
            GoldenTestScenario(
              name: 'P-SINPRECIO (Más información, sin cifra)',
              child: _card(_pSinPrecio, textScale: scale),
            ),
          ],
        ),
      );
    }
  });

  group('TC-053 · AC-012-1 · sin precio a 360 dp', () {
    for (final scale in [1.0, 2.0]) {
      testWidgets('P-SINPRECIO a texto x$scale: Más información y sin cifra', (
        tester,
      ) async {
        await pumpApp(
          tester,
          SingleChildScrollView(
            child: ProductCard(product: _pSinPrecio, onTap: () {}),
          ),
          textScale: scale,
          overrides: testOverrides(),
        );
        expect(tester.takeException(), isNull);
        expect(find.text('Más información'), findsOneWidget);
        expect(find.textContaining(r'$'), findsNothing);
      });
    }
  });
}
