import 'dart:async';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:ipr_mobile/core/config/remote_config_controller.dart';
import 'package:ipr_mobile/core/errors/app_failure.dart';
import 'package:ipr_mobile/core/providers.dart';
import 'package:ipr_mobile/l10n/app_localizations.dart';
import 'package:ipr_mobile/shared/design_system/tokens/spacing_tokens.dart';
import 'package:ipr_mobile/shared/widgets/whatsapp_button.dart';
import 'package:material_ui/material_ui.dart';

/// ¿El fallo del envío es de los que dejan al usuario sin salida (límite de
/// solicitudes, caída o respuesta inesperada del servidor)? Entonces se ofrecen
/// los canales corporativos alternos. Sin red o con datos inválidos el
/// formulario sigue siendo la vía: no se ofrecen.
bool pqrsOffersAlternateChannels(AppFailure failure) => switch (failure) {
  RateLimited() ||
  ServerFailure() ||
  ServiceUnavailable() ||
  ContractFailure() ||
  UnknownFailure() => true,
  _ => false,
};

/// Salida alterna del formulario de PQRS: WhatsApp y Llamar, solo canales
/// corporativos (el número de WhatsApp y `phoneDial` salen de `/config`; no se
/// muestra ningún dato personal). Mismo patrón que la pantalla de Ayuda.
///
/// Con [intro] antepone una línea corta; «Llamar» solo aparece si hay
/// `phoneDial`. Ambos botones miden al menos 48 dp de alto.
class PqrsAlternateChannels extends ConsumerWidget {
  const new({super.key, this.intro});

  final String? intro;

  Future<void> _call(BuildContext context, WidgetRef ref, String dial) async {
    final messenger = ScaffoldMessenger.maybeOf(context);
    final failed = AppLocalizations.of(context).supportHelpCallFailed;
    final opened = await ref
        .read(externalLauncherProvider)
        .open(Uri(scheme: 'tel', path: dial));
    if (opened) return;
    messenger
      ?..hideCurrentSnackBar()
      ..showSnackBar(SnackBar(content: Text(failed)));
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l10n = AppLocalizations.of(context);
    final theme = Theme.of(context);
    final dial = ref.watch(
      remoteConfigProvider.select((s) => s.config.phoneDial?.trim()),
    );
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        if (intro != null) ...[
          Text(intro!, style: theme.textTheme.bodyMedium),
          const SizedBox(height: IprSpace.s3),
        ],
        WhatsAppButton(
          label: l10n.supportHelpWhatsapp,
          message: l10n.sharedWhatsappMsgAdvice,
        ),
        if (dial != null && dial.isNotEmpty) ...[
          const SizedBox(height: IprSpace.s2),
          ConstrainedBox(
            constraints: const BoxConstraints(minHeight: IprSpace.minTapTarget),
            child: OutlinedButton.icon(
              onPressed: () => unawaited(_call(context, ref, dial)),
              icon: const ExcludeSemantics(child: Icon(Icons.phone_outlined)),
              label: Text(l10n.sharedWhatsappCall, textAlign: TextAlign.center),
            ),
          ),
        ],
      ],
    );
  }
}
