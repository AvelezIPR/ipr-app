import 'package:flutter_test/flutter_test.dart';
import 'package:ipr_mobile/features/home/data/mappers/home_mappers.dart';
import 'package:ipr_mobile/shared/domain/money.dart';

import '../../../fixtures/catalog/catalog_fixtures.dart';

/// Los «Más vendidos» del Inicio leen los mismos campos de variaciones y de
/// cantidades que Catálogo y Búsqueda (revisión M2).
void main() {
  group('M2 · Inicio: productos variables y límites de cantidad', () {
    test('lee hasVariants y priceFrom del contrato', () {
      final product = mapProducts([fixture('ProductSummary.variable.json')])
          .single;
      expect(product.hasVariants, isTrue);
      expect(product.priceFrom, const Money(180000));
    });

    test('un producto simple no es variable ni trae «desde»', () {
      final product = mapProducts([fixture('ProductSummary.priced.json')])
          .single;
      expect(product.hasVariants, isFalse);
      expect(product.priceFrom, isNull);
    });

    test('priceFrom 0 o sin hasVariants se ignora (nunca «desde cero»)', () {
      final zero = fixture('ProductSummary.variable.json')..['priceFrom'] = 0;
      expect(mapProducts([zero]).single.priceFrom, isNull);

      final flagless = fixture('ProductSummary.variable.json')
        ..remove('hasVariants');
      final product = mapProducts([flagless]).single;
      expect(product.hasVariants, isFalse);
      expect(product.priceFrom, isNull);
    });

    test('lee minQuantity y maxQuantity y descarta rangos incoherentes', () {
      final limited = fixture('ProductSummary.priced.json')
        ..['minQuantity'] = 2
        ..['maxQuantity'] = 5;
      final range = mapProducts([limited]).single.quantityRange;
      expect(range.min, 2);
      expect(range.max, 5);

      final broken = fixture('ProductSummary.priced.json')
        ..['minQuantity'] = 9
        ..['maxQuantity'] = 3;
      final standard = mapProducts([broken]).single.quantityRange;
      expect(standard.min, 1);
      expect(standard.max, 99);
    });
  });
}
