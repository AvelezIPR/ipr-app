import 'package:cached_network_image/cached_network_image.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:ipr_mobile/core/providers.dart';
import 'package:ipr_mobile/shared/design_system/tokens/spacing_tokens.dart';
import 'package:material_ui/material_ui.dart';

/// Casilla de marca del menú de categorías (paridad con la columna «Marcas» de
/// la web): una tarjeta blanca de borde fino con el **logo** centrado. Si el
/// host de la imagen no está permitido (`mediaHostPolicyProvider`, SC-043) o la
/// carga falla, muestra el **nombre** de la marca como texto.
///
/// El logo es decorativo para el lector de pantalla: lo que se anuncia es el
/// nombre de la marca. Alto fijo de 48 dp (objetivo táctil mínimo), así no
/// crece con la fuente ni desborda a 200 %.
class BrandLogoTile extends ConsumerWidget {
  const new({
    required this.name,
    required this.logoUrl,
    required this.onTap,
    this.tight = false,
    super.key,
  });

  final String name;
  final String logoUrl;
  final VoidCallback onTap;

  /// Logo muy alargado: reduce el margen interno para que no quede diminuto.
  final bool tight;

  static const double height = IprSpace.minTapTarget;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;
    final padding = tight ? 4.0 : 6.0;
    final label = FittedBox(
      fit: BoxFit.scaleDown,
      child: Text(
        name,
        maxLines: 1,
        style: theme.textTheme.labelMedium?.copyWith(
          color: scheme.onSurfaceVariant,
        ),
      ),
    );
    final allowed = ref.watch(mediaHostPolicyProvider).isAllowed(logoUrl);
    final dpr = MediaQuery.devicePixelRatioOf(context);
    final logoBox = height - padding * 2;

    return Semantics(
      button: true,
      excludeSemantics: true,
      label: name,
      onTap: onTap,
      child: SizedBox(
        height: height,
        child: DecoratedBox(
          decoration: BoxDecoration(
            color: scheme.surface,
            borderRadius: BorderRadius.circular(IprRadius.md),
            border: Border.all(color: const Color(0xFFE2E8F0)),
            boxShadow: const [
              BoxShadow(
                color: Color(0x0D000000),
                blurRadius: 2,
                offset: Offset(0, 1),
              ),
            ],
          ),
          child: Material(
            type: MaterialType.transparency,
            child: InkWell(
              borderRadius: BorderRadius.circular(IprRadius.md),
              onTap: onTap,
              child: Padding(
                padding: EdgeInsets.all(padding),
                child: allowed
                    ? CachedNetworkImage(
                        imageUrl: logoUrl,
                        fit: BoxFit.contain,
                        memCacheHeight: (logoBox * dpr).round(),
                        placeholder: (_, _) => const SizedBox.shrink(),
                        errorWidget: (_, _, _) => Center(child: label),
                        fadeInDuration: MediaQuery.disableAnimationsOf(context)
                            ? Duration.zero
                            : const Duration(milliseconds: 150),
                      )
                    : Center(child: label),
              ),
            ),
          ),
        ),
      ),
    );
  }
}
