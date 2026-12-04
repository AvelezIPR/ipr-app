import 'package:flutter_test/flutter_test.dart';
import 'package:ipr_mobile/features/catalog/data/mappers/catalog_mappers.dart';
import 'package:ipr_mobile/features/product_detail/data/dtos/product_detail_dto.dart';
import 'package:ipr_mobile/features/product_detail/data/mappers/product_detail_mapper.dart';

/// `brand.logoUrl` (aditivo y opcional): solo https con host y sin
/// credenciales; cualquier otra cosa se descarta sin romper la lectura.
Map<String, Object?> _json(Object? brand) => {
  'id': 7,
  'slug': 'producto',
  'name': 'Producto',
  'brand': brand,
};

Map<String, Object?> _brand(Object? logoUrl, {required bool withKey}) => {
  'name': 'Gree',
  'slug': 'gree',
  if (withKey) 'logoUrl': logoUrl,
};

String? _detailLogo(Object? logoUrl, {bool withKey = true}) =>
    ProductDetailDto.fromJson(_json(_brand(logoUrl, withKey: withKey)))
        .toEntity()
        .summary
        .brandLogoUrl;

String? _listLogo(Object? logoUrl, {bool withKey = true}) =>
    mapProductSummary(_json(_brand(logoUrl, withKey: withKey)))?.brandLogoUrl;

void main() {
  const valid = 'https://staging.invalid/brands/gree.png';
  final cases = <String, (Object?, String?)>{
    'https válido': (valid, valid),
    'http': ('http://staging.invalid/brands/gree.png', null),
    'sin host': ('https:///brands/gree.png', null),
    'con credenciales': ('https://user:pass@staging.invalid/g.png', null),
    'esquema ajeno': ('javascript:alert(1)', null),
    'cadena vacía': ('', null),
    'no es cadena': (42, null),
    'null': (null, null),
  };

  group('ficha: brand.logoUrl', () {
    for (final entry in cases.entries) {
      test(entry.key, () {
        expect(_detailLogo(entry.value.$1), entry.value.$2);
      });
    }

    test('ausente → null y el nombre se conserva', () {
      expect(_detailLogo(null, withKey: false), isNull);
      final summary = ProductDetailDto.fromJson(
        _json(_brand(null, withKey: false)),
      ).toEntity().summary;
      expect(summary.brandName, 'Gree');
      expect(summary.brandLogoUrl, isNull);
    });

    test('sin marca → sin logo', () {
      final summary = ProductDetailDto.fromJson(_json(null)).toEntity().summary;
      expect(summary.brandName, isNull);
      expect(summary.brandLogoUrl, isNull);
    });
  });

  group('listado: brand.logoUrl', () {
    for (final entry in cases.entries) {
      test(entry.key, () {
        expect(_listLogo(entry.value.$1), entry.value.$2);
      });
    }

    test('ausente → null', () {
      expect(_listLogo(null, withKey: false), isNull);
    });
  });
}
