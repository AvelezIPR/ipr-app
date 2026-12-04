import 'dart:async';

import 'package:go_router/go_router.dart';
import 'package:ipr_mobile/l10n/app_localizations.dart';
import 'package:ipr_mobile/shared/design_system/tokens/color_tokens.dart';
import 'package:ipr_mobile/shared/design_system/tokens/spacing_tokens.dart';
import 'package:ipr_mobile/shared/navigation/routes.dart';
import 'package:ipr_mobile/shared/widgets/brand_logo_tile.dart';
import 'package:material_ui/material_ui.dart';

/// Marca de la columna «Marcas» del menú (réplica de `MEGA_MENU_BRANDS` de la
/// web, `src/lib/menu-data.ts`).
class MenuBrand {
  const new(this.name, this.slug, this.logoFile, {this.tight = false});

  final String name;

  /// Landing de la marca (`/catalog/brands/<slug>`).
  final String slug;

  /// Archivo del logo en el sitio de IPR.
  final String logoFile;

  /// Logo muy alargado: menos margen interno.
  final bool tight;

  String get logoUrl => '$menuBrandLogosBase/$logoFile';
}

const menuBrandLogosBase =
    'https://iprpartesyrepuestos.com/marcas/marcaslogos843X843';

/// Marcas por categoría raíz (franja del encabezado), en el orden de la web.
const menuDivisionBrands = <String, List<MenuBrand>>{
  'aire-acondicionado': [
    MenuBrand('IPR', 'ipr', 'IPR-843.png'),
    MenuBrand('Samsung', 'samsung', 'SAMSUNG-843.png'),
    MenuBrand('Midea', 'midea', 'MIDEA-843.png'),
    MenuBrand('Daikin', 'daikin', 'DAIKIN-843.png'),
    MenuBrand('McQuay', 'daikin', 'MCQUAY-843.png'),
    MenuBrand('Rowa', 'rowa', 'ROWA-843.png'),
    MenuBrand('Hisense', 'hisense', 'HISENSE-843.png'),
    MenuBrand('Gree', 'gree', 'GREE-843.png'),
    MenuBrand('Trane', 'trane', 'trane.png'),
    MenuBrand('Aspen', 'aspen', 'aspen.png'),
  ],
  'refrigeracion': [
    MenuBrand('IPR', 'ipr', 'IPR-843.png'),
    MenuBrand('Elitech', 'elitech', 'ELITECH-843.png'),
    MenuBrand('Danfoss', 'danfoss', 'DANFOSS-843.png'),
    MenuBrand('Embraco', 'embraco', 'EMBRACO-843.png'),
    MenuBrand('Full Gauge', 'fullgauge', 'fullgauge.png'),
    MenuBrand('Copeland', 'copeland', 'copeland.png'),
    MenuBrand('Dorin', 'dorin', 'dorin.png'),
    MenuBrand('Elgin', 'elgin', 'elgin.png'),
    MenuBrand('Harris', 'harris', 'harris.png'),
  ],
  'ventilacion': [
    MenuBrand('IPR', 'ipr', 'IPR-843.png'),
    MenuBrand('Soler & Palau', 'soler-y-palau', 'soler-y-palau.png'),
    MenuBrand('Ziehl-Abegg', 'ziehl-abegg', 'ziehl-abegg.png?v=3', tight: true),
  ],
};

/// Bloque «Marcas» al final de una división abierta del menú: cuadrícula de
/// logos de 3 columnas (4 en pantallas anchas), como en el menú móvil de la
/// web. Sin marcas para [divisionSlug], no pinta nada.
class DivisionBrands extends StatelessWidget {
  const new({required this.divisionSlug, super.key});

  final String divisionSlug;

  static const double _gap = IprSpace.s2;

  @override
  Widget build(BuildContext context) {
    final brands = menuDivisionBrands[divisionSlug];
    if (brands == null || brands.isEmpty) return const SizedBox.shrink();
    final l10n = AppLocalizations.of(context);
    final theme = Theme.of(context);

    return DecoratedBox(
      decoration: const BoxDecoration(
        color: Color(0xFFF8FAFC),
        border: Border(top: BorderSide(color: Color(0xFFEDF1F4))),
      ),
      child: Padding(
        padding: const EdgeInsets.symmetric(
          horizontal: IprSpace.s4,
          vertical: 14,
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Semantics(
              header: true,
              child: DecoratedBox(
                decoration: const BoxDecoration(
                  border: Border(
                    bottom: BorderSide(width: 2, color: IprPalette.blue700),
                  ),
                ),
                child: Padding(
                  padding: const EdgeInsets.only(bottom: IprSpace.s1),
                  child: Text(
                    l10n.catalogBrandsLink,
                    style: theme.textTheme.labelLarge?.copyWith(
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                ),
              ),
            ),
            const SizedBox(height: IprSpace.s3),
            LayoutBuilder(
              builder: (context, constraints) {
                final columns = constraints.maxWidth >= 480 ? 4 : 3;
                final width =
                    (constraints.maxWidth - _gap * (columns - 1)) / columns;
                return Wrap(
                  spacing: _gap,
                  runSpacing: _gap,
                  children: [
                    for (final brand in brands)
                      SizedBox(
                        width: width,
                        child: BrandLogoTile(
                          name: brand.name,
                          logoUrl: brand.logoUrl,
                          tight: brand.tight,
                          onTap: () =>
                              unawaited(context.push(Routes.brand(brand.slug))),
                        ),
                      ),
                  ],
                );
              },
            ),
          ],
        ),
      ),
    );
  }
}
