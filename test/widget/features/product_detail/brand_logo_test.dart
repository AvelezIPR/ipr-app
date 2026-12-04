import 'package:cached_network_image/cached_network_image.dart';
import 'package:flutter/widgets.dart' show Directionality, TextDirection;
import 'package:flutter_test/flutter_test.dart';
import 'package:ipr_mobile/core/network/result.dart';
import 'package:ipr_mobile/shared/domain/money.dart';
import 'package:ipr_mobile/shared/domain/price_status.dart';
import 'package:ipr_mobile/shared/domain/product_summary.dart';
import 'package:ipr_mobile/shared/domain/stock_status.dart';
import 'package:ipr_mobile/shared/widgets/brand_mark.dart';

import 'product_detail_harness.dart';

/// Marca en la ficha (paridad con la web): logo si hay y su host está
/// permitido (`staging.invalid` en pruebas); si no, el nombre como texto.
ProductDetail _product({String? logoUrl, String? brandName = 'Gree'}) =>
    ProductDetail(
      summary: ProductSummary(
        id: 77,
        slug: 'producto-de-prueba',
        name: 'Mini Split Inverter',
        sku: 'SKU-1',
        brandName: brandName,
        brandLogoUrl: logoUrl,
        price: const Priced(Money(10000)),
        availability: StockStatus.inStock,
      ),
    );

Future<void> _pump(
  WidgetTester tester,
  ProductDetail product, {
  double textScale = 1,
}) => pumpProduct(
  tester,
  repository: FakeProductDetailRepository([
    Ok(ProductDetailLoad(product: product)),
  ]),
  textScale: textScale,
);

/// El nombre de la marca dentro de la insignia de la cabecera (el bloque
/// «Referencia» repite la marca más abajo, fuera de ella).
Finder _markText(String name) =>
    find.descendant(of: find.byType(BrandMark), matching: find.text(name));

void main() {
  const allowed = 'https://staging.invalid/brands/gree.png';

  testWidgets('logo visible con host permitido, alto acotado', (tester) async {
    await _pump(tester, _product(logoUrl: allowed));
    expect(find.byType(BrandMark), findsOneWidget);
    expect(find.byType(CachedNetworkImage), findsOneWidget);
    expect(tester.getSize(find.byType(CachedNetworkImage)).height, 32);
  });

  testWidgets('semántica: el logo se anuncia con el nombre de la marca', (
    tester,
  ) async {
    final handle = tester.ensureSemantics();
    await _pump(tester, _product(logoUrl: allowed));
    expect(find.bySemanticsLabel('Gree'), findsOneWidget);
    handle.dispose();
  });

  testWidgets('sin logo: el texto de la marca, sin imagen', (tester) async {
    await _pump(tester, _product());
    expect(find.byType(CachedNetworkImage), findsNothing);
    expect(_markText('Gree'), findsOneWidget);
  });

  testWidgets('host no permitido: texto de respaldo y nunca se pide', (
    tester,
  ) async {
    await _pump(
      tester,
      _product(logoUrl: 'https://evil.invalid/brands/gree.png'),
    );
    expect(find.byType(CachedNetworkImage), findsNothing);
    expect(_markText('Gree'), findsOneWidget);
  });

  testWidgets('http con host permitido tampoco se pinta', (tester) async {
    await _pump(
      tester,
      _product(logoUrl: 'http://staging.invalid/brands/gree.png'),
    );
    expect(find.byType(CachedNetworkImage), findsNothing);
    expect(_markText('Gree'), findsOneWidget);
  });

  testWidgets('sin marca no se pinta nada', (tester) async {
    await _pump(tester, _product(logoUrl: allowed, brandName: null));
    expect(find.byType(BrandMark), findsNothing);
  });

  testWidgets('la carga falla: vuelve al nombre', (tester) async {
    await _pump(tester, _product(logoUrl: allowed));
    final image = tester.widget<CachedNetworkImage>(
      find.byType(CachedNetworkImage),
    );
    final fallback = image.errorWidget!(
      tester.element(find.byType(CachedNetworkImage)),
      allowed,
      Exception('sin red'),
    );
    await tester.pumpWidget(
      Directionality(textDirection: TextDirection.ltr, child: fallback),
    );
    expect(find.text('Gree'), findsOneWidget);
  });

  for (final logo in <String?>[allowed, null]) {
    testWidgets('200 %: sin desbordes (${logo == null ? 'texto' : 'logo'})', (
      tester,
    ) async {
      await _pump(tester, _product(logoUrl: logo), textScale: 2);
      expect(tester.takeException(), isNull);
      expect(
        tester.getSize(find.byType(BrandMark)).width,
        lessThanOrEqualTo(360),
      );
    });
  }
}
