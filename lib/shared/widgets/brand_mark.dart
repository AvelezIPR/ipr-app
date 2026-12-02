import 'package:cached_network_image/cached_network_image.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:ipr_mobile/core/providers.dart';
import 'package:ipr_mobile/shared/design_system/tokens/ipr_colors.dart';
import 'package:ipr_mobile/shared/design_system/tokens/spacing_tokens.dart';
import 'package:material_ui/material_ui.dart';

/// Marca del producto en la ficha (paridad con la web): el **logo** si el
/// servidor lo trae y su host está permitido (`mediaHostPolicyProvider`,
/// SC-043); si no hay logo, el host no está permitido o la carga falla, el
/// **nombre** de la marca como texto.
///
/// El logo es decorativo para el lector de pantalla: lo que se anuncia es el
/// nombre de la marca. Alto acotado (no crece con la fuente) y ancho máximo
/// para que nunca desborde a 200 %.
class BrandMark extends ConsumerWidget {
  const new({required this.name, this.logoUrl, super.key});

  final String name;
  final String? logoUrl;

  /// Alto del logo en dp.
  static const double logoHeight = IprSpace.s6;
  static const double _logoMaxWidth = 160;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final theme = Theme.of(context);
    final ipr = theme.extension<IprColors>()!;
    final text = Text(
      name,
      style: theme.textTheme.labelMedium?.copyWith(color: ipr.textSecondary),
    );
    final url = logoUrl;
    if (url == null || !ref.watch(mediaHostPolicyProvider).isAllowed(url)) {
      return text;
    }

    final dpr = MediaQuery.devicePixelRatioOf(context);
    return Padding(
      padding: const EdgeInsets.only(bottom: IprSpace.s1),
      child: Align(
        alignment: AlignmentDirectional.centerStart,
        child: Semantics(
          label: name,
          image: true,
          excludeSemantics: true,
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: _logoMaxWidth),
            child: SizedBox(
              height: logoHeight,
              child: CachedNetworkImage(
                imageUrl: url,
                fit: BoxFit.contain,
                alignment: Alignment.centerLeft,
                memCacheHeight: (logoHeight * dpr).round(),
                placeholder: (_, _) => const SizedBox.shrink(),
                errorWidget: (_, _, _) => Align(
                  alignment: AlignmentDirectional.centerStart,
                  child: text,
                ),
                fadeInDuration: MediaQuery.disableAnimationsOf(context)
                    ? Duration.zero
                    : const Duration(milliseconds: 150),
              ),
            ),
          ),
        ),
      ),
    );
  }
}
