import 'package:ipr_mobile/l10n/app_localizations.dart';
import 'package:ipr_mobile/shared/design_system/tokens/spacing_tokens.dart';
import 'package:material_ui/material_ui.dart';

/// Aviso del envío (paridad con `ShippingCostNotice` de la web): el envío
/// SIEMPRE tiene costo, no está incluido en el precio de los productos y un
/// asesor de IPR informa su valor después de la compra, para acordarlo antes de
/// despachar.
///
/// Es solo texto, sin cifras: la app nunca calcula ni muestra un envío ni un
/// «Total a pagar» (AC-051-2). Lo usan el resumen del carrito (versión
/// [compact], corta, para no quitar espacio al botón «Pagar») y la pantalla de
/// pago (versión larga).
///
/// El ícono es decorativo (excluido de semántica) y el texto se ajusta en
/// varias líneas a texto al 200 % (RNF-068). Colores del tema con contraste
/// suficiente (`onPrimaryContainer` sobre `primaryContainer`).
class ShippingCostNotice extends StatelessWidget {
  const new({super.key, this.compact = false});

  /// Versión corta para espacios reducidos (resumen del carrito).
  final bool compact;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final theme = Theme.of(context);
    final color = theme.colorScheme.onPrimaryContainer;
    final style = theme.textTheme.bodySmall?.copyWith(color: color);
    return Semantics(
      container: true,
      child: DecoratedBox(
        decoration: BoxDecoration(
          color: theme.colorScheme.primaryContainer,
          borderRadius: BorderRadius.circular(IprRadius.lg),
        ),
        child: Padding(
          padding: const EdgeInsets.all(IprSpace.s3),
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              ExcludeSemantics(
                child: Icon(
                  Icons.local_shipping_outlined,
                  size: 20,
                  color: color,
                ),
              ),
              const SizedBox(width: IprSpace.s2),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      l10n.sharedShippingNoticeTitle,
                      style: style?.copyWith(fontWeight: FontWeight.w600),
                    ),
                    const SizedBox(height: IprSpace.s1),
                    Text(
                      compact
                          ? l10n.sharedShippingNoticeBodyShort
                          : l10n.sharedShippingNoticeBodyLong,
                      style: style,
                    ),
                  ],
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
