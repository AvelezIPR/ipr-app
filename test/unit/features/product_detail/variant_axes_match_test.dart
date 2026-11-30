import 'package:flutter_test/flutter_test.dart';
import 'package:ipr_mobile/features/product_detail/data/dtos/product_detail_dto.dart';
import 'package:ipr_mobile/features/product_detail/data/mappers/product_detail_mapper.dart';
import 'package:ipr_mobile/features/product_detail/domain/entities/product_detail.dart';

import 'product_detail_test_support.dart';

/// Revisión M3: una variación cuya selección no se expresa con los ejes del
/// producto valdría como comodín para cualquier opción y se añadiría al
/// carrito otra variación (otro id, SKU y precio) que la elegida.
ProductDetail _withVariants(List<Map<String, Object?>> variants) {
  final body =
      fixtureBody('ProductDetail.variable.json')['data']
          as Map<String, dynamic>;
  body['variants'] = variants;
  return ProductDetailDto.fromJson(body).toEntity();
}

Map<String, Object?> _variant(int id, List<Map<String, String>> selection) => {
  'id': id,
  'sku': 'V-$id',
  'price': {'status': 'priced', 'amount': 100000},
  'availability': 'in_stock',
  'selection': selection,
};

void main() {
  group('M3 · variaciones que no coinciden con los ejes', () {
    test('los ejes de la ficha de prueba son pa_voltaje y pa_diametro', () {
      final product = fixtureProduct('ProductDetail.variable.json');
      expect(product.variantAxes.map((a) => a.slug), [
        'pa_voltaje',
        'pa_diametro',
      ]);
    });

    test('una variación con selección vacía se descarta', () {
      final product = _withVariants([
        _variant(1, const []),
        _variant(2, [
          {'axis': 'pa_voltaje', 'value': '110'},
        ]),
      ]);
      expect(product.variants.map((v) => v.id), [2]);
    });

    test('una variación con un eje que no existe se descarta', () {
      final product = _withVariants([
        _variant(1, [
          {'axis': 'medida', 'value': '2 galones'},
        ]),
        _variant(2, [
          {'axis': 'pa_voltaje', 'value': '110'},
          {'axis': 'pa_diametro', 'value': '1/2'},
        ]),
      ]);
      expect(product.variants.map((v) => v.id), [2]);
    });

    test('una selección parcial pero con ejes válidos se conserva', () {
      // WooCommerce admite variaciones «cualquier valor» en un eje.
      final product = _withVariants([
        _variant(7, [
          {'axis': 'pa_voltaje', 'value': '110'},
        ]),
      ]);
      expect(product.variants.map((v) => v.id), [7]);
    });

    test('si todas se descartan el producto deja de ser variable', () {
      final product = _withVariants([
        _variant(1, const []),
        _variant(2, [
          {'axis': 'otro', 'value': 'x'},
        ]),
      ]);
      expect(product.variants, isEmpty);
      expect(product.isVariable, isFalse);
    });

    test('la ficha original no cambia', () {
      final product = fixtureProduct('ProductDetail.variable.json');
      expect(product.variants.map((v) => v.id), [4701, 4702, 4703]);
    });
  });
}
