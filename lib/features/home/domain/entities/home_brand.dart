import 'package:meta/meta.dart';

/// Marca del directorio (`openapi.yaml` → `Brand`).
@immutable
final class HomeBrand {
  const new({required this.slug, required this.name, this.logoUrl});

  final String slug;
  final String name;

  /// Logotipo (`Brand.logoUrl`). Solo se pinta con `BrandMark`, que valida el
  /// host; sin logo, la marca se muestra con su nombre.
  final String? logoUrl;

  @override
  bool operator ==(Object other) =>
      other is HomeBrand &&
      other.slug == slug &&
      other.name == name &&
      other.logoUrl == logoUrl;

  @override
  int get hashCode => Object.hash(slug, name, logoUrl);
}
