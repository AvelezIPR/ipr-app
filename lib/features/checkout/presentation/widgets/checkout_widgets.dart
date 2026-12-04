import 'dart:async';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:ipr_mobile/core/providers.dart';
import 'package:ipr_mobile/features/checkout/domain/entities/checkout_line.dart';
import 'package:ipr_mobile/l10n/app_localizations.dart';
import 'package:ipr_mobile/shared/design_system/tokens/spacing_tokens.dart';
import 'package:ipr_mobile/shared/formatting/cop_format.dart';
import 'package:ipr_mobile/shared/navigation/routes.dart';
import 'package:ipr_mobile/shared/widgets/sensitive_screen.dart';
import 'package:material_ui/material_ui.dart';

/// Estructura común de las pantallas del pago: barra superior, captura
/// bloqueada (`SensitiveScreen`, SC-035), contenido desplazable (el texto al
/// 200 % no se corta) y ancho acotado.
class CheckoutScaffold extends ConsumerWidget {
  const new({required this.title, required this.children, super.key});

  final String title;
  final List<Widget> children;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l10n = AppLocalizations.of(context);
    return Scaffold(
      appBar: AppBar(
        title: Text(title),
        // Si la pantalla se abrió sin historial (enlace de retorno en frío),
        // el botón lleva a Inicio (AC-055-7).
        leading: context.canPop()
            ? null
            : IconButton(
                tooltip: l10n.checkoutBack,
                icon: const Icon(Icons.arrow_back),
                constraints: const BoxConstraints(
                  minWidth: IprSpace.minTapTarget,
                  minHeight: IprSpace.minTapTarget,
                ),
                onPressed: () => context.go(Routes.home),
              ),
      ),
      body: SensitiveScreen(
        protection: ref.watch(screenProtectionProvider),
        child: SafeArea(
          child: Align(
            alignment: Alignment.topCenter,
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 560),
              child: SingleChildScrollView(
                padding: const EdgeInsets.all(IprSpace.s4),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: children,
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}

/// Resumen de líneas, solo lectura. Muestra nombre y cantidad y, si la línea
/// tiene precio vigente, «× cantidad · $ unitario c/u» y el importe de la
/// línea, más un subtotal **informativo** (IVA incluido). Nunca «Total a
/// pagar» ni un envío o impuesto calculado (AC-051-2): el monto lo decide y lo
/// confirma la tienda (SC-020); los importes no viajan al servidor.
class CheckoutSummary extends StatelessWidget {
  const new({required this.lines, super.key});

  final List<CheckoutLine> lines;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final theme = Theme.of(context);
    final subtotal = checkoutSubtotalOf(lines);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Semantics(
          header: true,
          child: Text(
            l10n.checkoutSummaryTitle,
            style: theme.textTheme.titleMedium,
          ),
        ),
        const SizedBox(height: IprSpace.s2),
        for (final line in lines) _SummaryRow(line: line),
        if (subtotal != null) ...[
          const Divider(height: IprSpace.s4),
          _SubtotalRow(subtotal: subtotal),
        ],
      ],
    );
  }
}

class _SummaryRow extends StatelessWidget {
  const new({required this.line});

  final CheckoutLine line;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final theme = Theme.of(context);
    final name = line.name ?? l10n.checkoutLineUnnamed(line.productId);
    final unit = line.unitPrice;
    final total = line.lineTotal;
    final priced = unit != null && total != null;
    return Semantics(
      container: true,
      label: priced
          ? l10n.checkoutLineSemanticsPriced(
              name,
              line.quantity,
              copSemanticsAmount(unit),
              copSemanticsAmount(total),
            )
          : l10n.checkoutLineSemantics(name, line.quantity),
      child: ExcludeSemantics(
        child: Padding(
          padding: const EdgeInsets.symmetric(vertical: IprSpace.s2),
          child: priced
              // Nombre arriba y, debajo, «× n · $ unitario c/u» a la izquierda
              // y el importe de la línea a la derecha. `Wrap`: a texto al 200 %
              // el importe baja a otra línea en vez de desbordar.
              ? Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    Text(name, style: theme.textTheme.bodyLarge),
                    const SizedBox(height: IprSpace.s1),
                    Wrap(
                      alignment: WrapAlignment.spaceBetween,
                      crossAxisAlignment: WrapCrossAlignment.center,
                      spacing: IprSpace.s3,
                      runSpacing: IprSpace.s1,
                      children: [
                        Text(
                          l10n.checkoutLineUnitPrice(
                            line.quantity,
                            formatCop(unit),
                          ),
                          style: theme.textTheme.bodyMedium,
                        ),
                        Text(
                          formatCop(total),
                          style: theme.textTheme.titleSmall,
                        ),
                      ],
                    ),
                  ],
                )
              : Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    Text(name, style: theme.textTheme.bodyLarge),
                    const SizedBox(height: IprSpace.s1),
                    Text(
                      l10n.checkoutLineQuantity(line.quantity),
                      style: theme.textTheme.bodyMedium,
                    ),
                  ],
                ),
        ),
      ),
    );
  }
}

/// «Subtotal (IVA incluido)»: informativo, sin envío ni impuestos calculados.
class _SubtotalRow extends StatelessWidget {
  const new({required this.subtotal});

  final CheckoutSubtotal subtotal;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final theme = Theme.of(context);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Semantics(
          container: true,
          label: l10n.checkoutSubtotalSemantics(
            copSemanticsAmount(subtotal.amount),
          ),
          excludeSemantics: true,
          // `Wrap`: a texto al 200 % el importe pasa a la línea siguiente.
          child: Wrap(
            alignment: WrapAlignment.spaceBetween,
            crossAxisAlignment: WrapCrossAlignment.center,
            spacing: IprSpace.s2,
            children: [
              Text(
                l10n.checkoutSubtotalLabel,
                style: theme.textTheme.titleSmall,
              ),
              Text(
                formatCop(subtotal.amount),
                style: theme.textTheme.titleMedium,
              ),
            ],
          ),
        ),
        if (subtotal.excludedLines > 0) ...[
          const SizedBox(height: IprSpace.s1),
          Text(
            l10n.checkoutSubtotalExcluded(subtotal.excludedLines),
            style: theme.textTheme.bodySmall,
          ),
        ],
      ],
    );
  }
}

/// «Siguiente paso» (paridad con la web): qué ocurre en el navegador seguro.
/// Solo texto; no promete direcciones precargadas ni un costo de envío.
class CheckoutNextSteps extends StatelessWidget {
  const new({super.key});

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final theme = Theme.of(context);
    final steps = [
      l10n.checkoutNextStep1,
      l10n.checkoutNextStep2,
      l10n.checkoutNextStep3,
      l10n.checkoutNextStep4,
    ];
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Semantics(
          header: true,
          child: Text(
            l10n.checkoutNextStepsTitle,
            style: theme.textTheme.titleMedium,
          ),
        ),
        const SizedBox(height: IprSpace.s2),
        for (final (index, text) in steps.indexed)
          _NextStepRow(number: index + 1, text: text),
      ],
    );
  }
}

class _NextStepRow extends StatelessWidget {
  const new({required this.number, required this.text});

  final int number;
  final String text;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;
    return Semantics(
      container: true,
      label: l10n.checkoutNextStepSemantics(number, text),
      excludeSemantics: true,
      child: Padding(
        padding: const EdgeInsets.symmetric(vertical: IprSpace.s1),
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            DecoratedBox(
              decoration: BoxDecoration(
                color: scheme.primaryContainer,
                shape: BoxShape.circle,
              ),
              child: ConstrainedBox(
                constraints: const BoxConstraints(minWidth: 32, minHeight: 32),
                child: Center(
                  child: Text(
                    '$number',
                    style: theme.textTheme.labelLarge?.copyWith(
                      color: scheme.onPrimaryContainer,
                    ),
                  ),
                ),
              ),
            ),
            const SizedBox(width: IprSpace.s3),
            Expanded(
              child: Padding(
                padding: const EdgeInsets.only(top: IprSpace.s1),
                child: Text(text, style: theme.textTheme.bodyMedium),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

/// Aviso con ícono y texto (nunca solo color, RNF-076).
class CheckoutNotice extends StatelessWidget {
  const new({required this.icon, required this.text, super.key});

  final IconData icon;
  final String text;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: IprSpace.s1),
      child: Semantics(
        container: true,
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            ExcludeSemantics(
              child: Icon(
                icon,
                size: 20,
                color: theme.colorScheme.onSurfaceVariant,
              ),
            ),
            const SizedBox(width: IprSpace.s2),
            Expanded(child: Text(text, style: theme.textTheme.bodyMedium)),
          ],
        ),
      ),
    );
  }
}

/// Estado actual con texto y progreso accesibles; se anuncia al cambiar.
class CheckoutStatusPanel extends StatelessWidget {
  const new({
    required this.message,
    this.busy = false,
    this.isError = false,
    super.key,
  });

  final String message;

  /// Muestra un indicador de progreso (con texto: nunca solo animación).
  final bool busy;
  final bool isError;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final theme = Theme.of(context);
    final reduce = MediaQuery.of(context).disableAnimations;
    return Semantics(
      liveRegion: true,
      container: true,
      child: Padding(
        padding: const EdgeInsets.symmetric(vertical: IprSpace.s2),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                if (isError) ...[
                  ExcludeSemantics(
                    child: Icon(
                      Icons.error_outline,
                      color: theme.colorScheme.error,
                    ),
                  ),
                  const SizedBox(width: IprSpace.s2),
                ],
                Expanded(
                  child: Text(message, style: theme.textTheme.bodyLarge),
                ),
              ],
            ),
            if (busy) ...[
              const SizedBox(height: IprSpace.s3),
              if (reduce)
                ExcludeSemantics(
                  child: Icon(
                    Icons.hourglass_empty,
                    color: theme.colorScheme.onSurfaceVariant,
                  ),
                )
              else
                LinearProgressIndicator(
                  semanticsLabel: l10n.checkoutProgressLabel,
                ),
            ],
          ],
        ),
      ),
    );
  }
}

/// Botón de acción a todo el ancho con objetivo táctil ≥ 48 dp.
class CheckoutButton extends StatelessWidget {
  const new({
    required this.label,
    required this.onPressed,
    this.primary = true,
    super.key,
  });

  final String label;
  final VoidCallback? onPressed;
  final bool primary;

  @override
  Widget build(BuildContext context) {
    const size = Size.fromHeight(IprSpace.minTapTarget);
    return Padding(
      padding: const EdgeInsets.only(top: IprSpace.s3),
      child: primary
          ? FilledButton(
              onPressed: onPressed,
              style: FilledButton.styleFrom(minimumSize: size),
              child: Text(label, textAlign: TextAlign.center),
            )
          : OutlinedButton(
              onPressed: onPressed,
              style: OutlinedButton.styleFrom(minimumSize: size),
              child: Text(label, textAlign: TextAlign.center),
            ),
    );
  }
}

/// "Reintentar" con cuenta regresiva cuando el servidor pide esperar (429).
/// Sin `Retry-After` queda habilitado (no se inventa una espera).
class CheckoutRetryButton extends StatefulWidget {
  const new({
    required this.label,
    required this.onPressed,
    this.waitSeconds,
    super.key,
  });

  final String label;
  final VoidCallback onPressed;
  final int? waitSeconds;

  @override
  State<CheckoutRetryButton> createState() => _CheckoutRetryButtonState();
}

class _CheckoutRetryButtonState extends State<CheckoutRetryButton> {
  Timer? _timer;
  late int _remaining;

  @override
  void initState() {
    super.initState();
    _remaining = (widget.waitSeconds ?? 0).clamp(0, 600);
    if (_remaining > 0) {
      _timer = Timer.periodic(const Duration(seconds: 1), (timer) {
        if (!mounted) return;
        setState(() => _remaining--);
        if (_remaining <= 0) timer.cancel();
      });
    }
  }

  @override
  void dispose() {
    _timer?.cancel();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final theme = Theme.of(context);
    final waiting = _remaining > 0;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        CheckoutButton(
          label: widget.label,
          onPressed: waiting ? null : widget.onPressed,
        ),
        if (waiting)
          Padding(
            padding: const EdgeInsets.only(top: IprSpace.s2),
            child: Text(
              l10n.checkoutRetryIn(_remaining),
              style: theme.textTheme.bodyMedium,
              textAlign: TextAlign.center,
            ),
          ),
      ],
    );
  }
}
