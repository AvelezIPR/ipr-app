// `goldenTest` registra la prueba y devuelve un Future que no hay que esperar
// (patrón documentado de alchemist), por eso se ignora `discarded_futures`.
// ignore_for_file: discarded_futures

import 'package:alchemist/alchemist.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:ipr_mobile/core/config/remote_config.dart';
import 'package:ipr_mobile/core/network/result.dart';
import 'package:ipr_mobile/features/product_detail/product_detail.dart';
import 'package:ipr_mobile/shared/domain/image_ref.dart';
import 'package:ipr_mobile/shared/domain/money.dart';
import 'package:ipr_mobile/shared/domain/price_status.dart';
import 'package:ipr_mobile/shared/domain/product_summary.dart';
import 'package:ipr_mobile/shared/domain/stock_status.dart';
import 'package:material_ui/material_ui.dart';

import '../widget/features/product_detail/product_detail_harness.dart';
import 'support/paridad_goldens_support.dart';

const _media = 'https://staging.invalid/media';
const _shipping = 'Envío a todo Colombia: valor según transportadora';

/// Aviso de envío tal como llega de `/config` (D-12).
const _config = RemoteConfig(shippingNotice: _shipping);

/// Host fuera de la lista blanca de `mediaHosts`: `ProductImage` no pide la
/// foto y pinta su marcador (SC-043), sin red ni caché en disco, de modo que el
/// golden es determinista en cualquier plataforma.
const _hostSinRed = 'https://cdn.example.test/p';

/// `P-PRECIO` con 4 imágenes: producto con precio, marca, SKU y en stock.
ProductDetail _pPrecio({String host = _media}) => ProductDetail(
  summary: const ProductSummary(
    id: 4521,
    slug: kSlug,
    name: 'Compresor scroll 24.000 BTU R410A',
    sku: '500-0144',
    brandName: 'Copeland',
    price: Priced(Money(1234567)),
    availability: StockStatus.inStock,
  ),
  shortDescription:
      'Compresor scroll hermético para aire acondicionado residencial.',
  gallery: [
    for (var i = 1; i <= 4; i++)
      ImageRef(url: '$host/compresor-$i.jpg', alt: 'Vista $i'),
  ],
);

/// `P-SINIMG`: con precio y en stock, pero sin ninguna imagen.
ProductDetail _pSinImg() => customProduct(
  name: 'Detector de fugas sin imagen',
  sku: '500-0145',
  price: const Priced(Money(1445000)),
);

Widget _fichaScene(ProductDetail product, {required double textScale}) =>
    goldenScreen(
      size: Size(goldenWidth, textScale > 1 ? 2000 : 1000),
      textScale: textScale,
      overrides: productOverrides(
        repository: FakeProductDetailRepository([
          Ok(ProductDetailLoad(product: product)),
        ]),
        addToCart: FakeAddToCart(),
        config: _config,
      ),
      home: const ProductDetailScreen(slug: kSlug),
    );

void main() {
  runCiGoldens(() {
    for (final scale in [1.0, 2.0]) {
      goldenTest(
        'TC-122 · AC-026-1..4 · AC-029-1 · AC-032-1 · ficha a 360 dp y x$scale',
        fileName: 'tc_122_product_detail_x${scale.toStringAsFixed(1)}',
        builder: () => GoldenTestGroup(
          columns: 1,
          children: [
            GoldenTestScenario(
              name: 'P-PRECIO (galería sin red: marcador)',
              child: _fichaScene(_pPrecio(host: _hostSinRed), textScale: scale),
            ),
            GoldenTestScenario(
              name: 'P-SINIMG (marcador de posición)',
              child: _fichaScene(_pSinImg(), textScale: scale),
            ),
          ],
        ),
      );
    }
  });

  group('TC-122 · AC-026-1..4 · AC-029-1 · AC-032-1 · ficha completa', () {
    testWidgets(
      'P-PRECIO con 4 imágenes: galería, stock genérico, cantidad 1 y aviso '
      'de envío',
      (tester) async {
        await pumpProduct(
          tester,
          repository: FakeProductDetailRepository([
            Ok(ProductDetailLoad(product: _pPrecio())),
          ]),
          addToCart: FakeAddToCart(),
          config: _config,
        );

        // Contenido (AC-026-1).
        // La marca sale en la cabecera y en el bloque «Referencia».
        expect(find.text('Copeland'), findsAtLeastNWidgets(1));
        expect(find.text('Compresor scroll 24.000 BTU R410A'), findsOneWidget);
        expect(find.text('SKU 500-0144'), findsOneWidget);
        expect(find.text(r'$ 1.234.567'), findsOneWidget);
        expect(find.text('IVA incluido'), findsOneWidget);

        // Galería con indicador de 4 imágenes (AC-026-2/3).
        expect(find.text('Imagen 1 de 4'), findsOneWidget);
        await tester.drag(find.byType(PageView), const Offset(-300, 0));
        await tester.pumpAndSettle();
        expect(find.text('Imagen 2 de 4'), findsOneWidget);

        // Solo "Disponible", sin cantidades (AC-026-4).
        expect(find.text('Disponible'), findsOneWidget);
        expect(find.text('Hablar con un asesor'), findsNothing);
        expect(find.textContaining('unidades'), findsNothing);
        expect(find.textContaining('disponibles'), findsNothing);

        // Selector con valor 1 y botón (AC-029-1); aviso de envío (AC-032-1).
        expect(find.widgetWithText(TextField, '1'), findsOneWidget);
        expect(find.text('Agregar al carrito'), findsOneWidget);
        expect(find.text(_shipping), findsOneWidget);
      },
    );

    testWidgets('P-SINIMG: marcador de posición, sin error ni indicador', (
      tester,
    ) async {
      await pumpProduct(
        tester,
        repository: FakeProductDetailRepository([
          Ok(ProductDetailLoad(product: _pSinImg())),
        ]),
        addToCart: FakeAddToCart(),
        config: _config,
      );
      expect(tester.takeException(), isNull);
      expect(find.byIcon(Icons.image_not_supported_outlined), findsOneWidget);
      expect(find.byTooltip('Imagen siguiente'), findsNothing);
      expect(find.text('Detector de fugas sin imagen'), findsOneWidget);
      expect(find.text('SKU 500-0145'), findsOneWidget);
      expect(find.text(r'$ 1.445.000'), findsOneWidget);
      expect(find.text('Disponible'), findsOneWidget);
    });
  });
}
