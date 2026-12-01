// `goldenTest` registra la prueba y devuelve un Future que no hay que esperar
// (patrón documentado de alchemist), por eso se ignora `discarded_futures`.
// ignore_for_file: discarded_futures

import 'package:alchemist/alchemist.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:ipr_mobile/shared/domain/image_ref.dart';
import 'package:ipr_mobile/shared/domain/money.dart';
import 'package:ipr_mobile/shared/domain/price_status.dart';
import 'package:ipr_mobile/shared/domain/product_summary.dart';
import 'package:ipr_mobile/shared/domain/stock_status.dart';
import 'package:ipr_mobile/shared/widgets/product_card.dart';
import 'package:ipr_mobile/shared/widgets/product_image.dart';
import 'package:material_ui/material_ui.dart';

import '../mocks/pump_app.dart';
import '../mocks/test_providers.dart';
import 'support/paridad_goldens_support.dart';

/// `P-PRECIO`: producto con precio, marca, SKU, stock e imagen.
///
/// El host de la imagen está fuera de la lista blanca de `mediaHosts`, así que
/// `ProductImage` pinta su marcador sin tocar la red ni el caché en disco
/// (SC-043): el golden es determinista y fija el espacio de la imagen.
const _pPrecio = ProductSummary(
  id: 55,
  slug: 'detector-co2',
  name: 'Detector de fugas CO2 R744 Elitech',
  sku: '500-0144',
  brandName: 'Elitech',
  price: Priced(Money(1445000)),
  availability: StockStatus.inStock,
  image: ImageRef(url: 'https://cdn.example.test/p/55.jpg', alt: ''),
);

/// `P-SINIMG`: igual que `P-PRECIO` pero sin imagen (marcador de posición).
const _pSinImg = ProductSummary(
  id: 56,
  slug: 'detector-sin-imagen',
  name: 'Detector de fugas sin imagen',
  sku: '500-0145',
  brandName: 'Elitech',
  price: Priced(Money(1445000)),
  availability: StockStatus.inStock,
);

/// Nombre de más de 120 caracteres (`P-LARGO`).
const _nombreLargo =
    'Mini Split Inverter Samsung Deluxe 12000 BTU 220V R410a con '
    'instalación incluida y garantía extendida del fabricante para '
    'uso residencial y comercial liviano en climas cálidos y húmedos';

/// `P-LARGO`: nombre largo que debe recortarse, sin desbordar.
const _pLargo = ProductSummary(
  id: 57,
  slug: 'nombre-largo',
  name: _nombreLargo,
  sku: '500-0146',
  brandName: 'Samsung',
  price: Priced(Money(2890000)),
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
        'TC-119 · AC-011-1/4/7 · ProductCard a 360 dp y texto x$scale',
        fileName: 'tc_119_product_card_x${scale.toStringAsFixed(1)}',
        builder: () => GoldenTestGroup(
          columns: 1,
          children: [
            GoldenTestScenario(
              name: 'P-PRECIO (con precio, marca, SKU, IVA y stock)',
              child: _card(_pPrecio, textScale: scale),
            ),
            GoldenTestScenario(
              name: 'P-SINIMG (marcador de posición)',
              child: _card(_pSinImg, textScale: scale),
            ),
            GoldenTestScenario(
              name: 'P-LARGO (nombre recortado)',
              child: _card(_pLargo, textScale: scale),
            ),
          ],
        ),
      );
    }
  });

  group('TC-119 · AC-011-1/4/7 · contenido y recorte a 360 dp', () {
    for (final scale in [1.0, 2.0]) {
      testWidgets('P-SINIMG a texto x$scale: marcador y datos completos', (
        tester,
      ) async {
        await pumpApp(
          tester,
          SingleChildScrollView(
            child: ProductCard(product: _pSinImg, onTap: () {}),
          ),
          textScale: scale,
          overrides: testOverrides(),
        );
        expect(tester.takeException(), isNull);
        expect(find.byType(ProductImage), findsOneWidget);
        expect(find.byIcon(Icons.image_not_supported_outlined), findsOneWidget);
        expect(find.text('Elitech'), findsOneWidget);
        expect(find.text('Detector de fugas sin imagen'), findsOneWidget);
        expect(find.text('SKU 500-0145'), findsOneWidget);
        expect(find.text(r'$ 1.445.000'), findsOneWidget);
        expect(find.text('IVA incluido'), findsOneWidget);
        expect(find.text('Disponible'), findsOneWidget);
      });

      testWidgets('P-LARGO a texto x$scale: se recorta, sin desbordar', (
        tester,
      ) async {
        await pumpApp(
          tester,
          SingleChildScrollView(
            child: ProductCard(product: _pLargo, onTap: () {}),
          ),
          textScale: scale,
          overrides: testOverrides(),
        );
        expect(tester.takeException(), isNull);
        final name = tester.widget<Text>(find.text(_nombreLargo));
        expect(name.overflow, TextOverflow.ellipsis);
        // 2 líneas en la tarjeta de columna (x1,0); 4 en la de lista (x2,0).
        expect(name.maxLines, scale >= ProductCard.listVariantScale ? 4 : 2);
        // El precio y el stock siguen presentes pese al nombre largo.
        expect(find.text(r'$ 2.890.000'), findsOneWidget);
        expect(find.text('Disponible'), findsOneWidget);
      });
    }
  });
}
