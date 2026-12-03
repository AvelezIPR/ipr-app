import 'dart:async';

import 'package:go_router/go_router.dart';
import 'package:ipr_mobile/features/product_detail/domain/entities/product_detail.dart';
import 'package:ipr_mobile/l10n/app_localizations.dart';
import 'package:ipr_mobile/shared/design_system/tokens/ipr_colors.dart';
import 'package:ipr_mobile/shared/design_system/tokens/spacing_tokens.dart';
import 'package:ipr_mobile/shared/design_system/tokens/typography_tokens.dart';
import 'package:ipr_mobile/shared/navigation/routes.dart';
import 'package:material_ui/material_ui.dart';

/// Bloque «Referencia» de la ficha (web: pestaña «Información adicional»):
/// marca, SKU y categoría, esta última con enlace a su listado.
///
/// Los datos se pintan como **texto** (nunca HTML) y lo ilegible se descarta: un
/// campo vacío no ocupa fila, una categoría sin nombre o con un slug que no
/// es un slug no se ofrece. Sin ninguna fila válida, el bloque no aparece.
class ProductReference extends StatelessWidget {
  const new({
    required this.brandName,
    required this.sku,
    required this.categories,
    super.key,
  });

  /// Máximo de categorías enlazadas: la web muestra solo la primaria y el
  /// contrato no dice cuál lo es, así que se limita para no llenar la ficha.
  static const maxCategories = 4;

  final String? brandName;
  final String sku;
  final List<ProductCategory> categories;

  /// Slug de WooCommerce: minúsculas, dígitos, guiones y `%` (acentos
  /// codificados). Cualquier otra cosa se descarta en vez de viajar en la ruta.
  static final RegExp _slugPattern = RegExp(r'^[a-z0-9][a-z0-9%_-]*$');

  static List<ProductCategory> _valid(List<ProductCategory> source) {
    final seen = <String>{};
    return [
      for (final category in source)
        if (category.name.trim().isNotEmpty &&
            _slugPattern.hasMatch(category.slug) &&
            seen.add(category.slug))
          category,
    ].take(maxCategories).toList();
  }

  @override
  Widget build(BuildContext context) {
    final brand = brandName?.trim() ?? '';
    final code = sku.trim();
    final links = _valid(categories);
    if (brand.isEmpty && code.isEmpty && links.isEmpty) {
      return const SizedBox.shrink();
    }
    final l10n = AppLocalizations.of(context);
    final theme = Theme.of(context);
    final styles = theme.extension<IprTextStyles>();
    final ipr = theme.extension<IprColors>();
    final labelStyle = theme.textTheme.bodyMedium?.copyWith(
      fontWeight: FontWeight.w600,
    );
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Semantics(
          header: true,
          child: Text(
            l10n.productDetailReferenceTitle,
            style: theme.textTheme.titleMedium,
          ),
        ),
        const SizedBox(height: IprSpace.s2),
        if (brand.isNotEmpty)
          _ReferenceRow(
            label: l10n.productDetailReferenceBrand,
            labelStyle: labelStyle,
            semantics: l10n.productDetailAttributeSemantics(
              l10n.productDetailReferenceBrand,
              brand,
            ),
            child: Text(brand, style: theme.textTheme.bodyMedium),
          ),
        if (code.isNotEmpty)
          _ReferenceRow(
            label: l10n.productDetailReferenceSku,
            labelStyle: labelStyle,
            semantics: l10n.productDetailAttributeSemantics(
              l10n.productDetailReferenceSku,
              code,
            ),
            child: Text(
              code,
              style: (styles?.monoSku ?? theme.textTheme.bodyMedium)?.copyWith(
                color: ipr?.textSecondary,
              ),
            ),
          ),
        if (links.isNotEmpty)
          _ReferenceRow(
            label: l10n.productDetailReferenceCategory,
            labelStyle: labelStyle,
            child: Align(
              alignment: AlignmentDirectional.centerStart,
              child: Wrap(
                spacing: IprSpace.s2,
                children: [
                  for (final category in links)
                    Semantics(
                      link: true,
                      label: l10n.productDetailReferenceCategoryLink(
                        category.name.trim(),
                      ),
                      excludeSemantics: true,
                      child: TextButton(
                        style: TextButton.styleFrom(
                          minimumSize: const Size(48, 48),
                          alignment: AlignmentDirectional.centerStart,
                        ),
                        onPressed: () => unawaited(
                          context.push(Routes.categoryList(category.slug)),
                        ),
                        child: Text(category.name.trim()),
                      ),
                    ),
                ],
              ),
            ),
          ),
      ],
    );
  }
}

/// Fila «nombre — valor» de la referencia. Con [semantics] la fila se lee de
/// una vez («Marca: X»); sin él (la categoría) cada enlace conserva la suya.
class _ReferenceRow extends StatelessWidget {
  const new({
    required this.label,
    required this.labelStyle,
    required this.child,
    this.semantics,
  });

  final String label;
  final TextStyle? labelStyle;
  final String? semantics;
  final Widget child;

  @override
  Widget build(BuildContext context) {
    final row = Row(
      children: [
        Expanded(child: Text(label, style: labelStyle)),
        const SizedBox(width: IprSpace.s3),
        Expanded(child: child),
      ],
    );
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: IprSpace.s1),
      child: semantics == null
          ? row
          : Semantics(
              container: true,
              label: semantics,
              excludeSemantics: true,
              child: row,
            ),
    );
  }
}
