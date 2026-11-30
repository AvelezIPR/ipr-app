import 'dart:async';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:ipr_mobile/core/config/remote_config_controller.dart';
import 'package:ipr_mobile/core/external/external_launcher.dart';
import 'package:ipr_mobile/core/providers.dart';
import 'package:ipr_mobile/l10n/app_localizations.dart';
import 'package:ipr_mobile/shared/design_system/tokens/spacing_tokens.dart';
import 'package:material_ui/material_ui.dart';

/// Texto máximo del término de búsqueda en el mensaje (evita enlaces enormes).
const whatsAppMaxTermLength = 100;

/// Recorta y limpia un texto escrito por el usuario antes de ponerlo en un
/// mensaje de WhatsApp.
String sanitizeWhatsAppTerm(String raw) {
  final collapsed = raw.replaceAll(RegExp(r'\s+'), ' ').trim();
  return collapsed.length <= whatsAppMaxTermLength
      ? collapsed
      : collapsed.substring(0, whatsAppMaxTermLength);
}

/// Número de WhatsApp vigente: el de `/config` y, mientras no se haya cargado,
/// el público de respaldo del flavor.
String whatsAppNumberOf(WidgetRef ref) {
  final remote = ref.read(remoteConfigProvider).config.whatsappNumber;
  return (remote == null || remote.isEmpty)
      ? ref.read(appConfigProvider).supportWhatsApp
      : remote;
}

/// Abre WhatsApp con [message]; si no se puede (RF-063) ofrece llamar a la
/// línea de atención o abrir la versión web.
Future<void> openWhatsApp(
  BuildContext context,
  WidgetRef ref, {
  required String message,
  String? phoneOverride,
}) async {
  final custom = phoneOverride?.trim();
  final number = (custom != null && custom.isNotEmpty)
      ? custom
      : whatsAppNumberOf(ref);
  final launcher = ref.read(externalLauncherProvider);
  final opened = await launcher.open(whatsAppUri(number, text: message));
  if (opened || !context.mounted) return;

  final dial = ref.read(remoteConfigProvider).config.phoneDial;
  // Se toman antes de abrir el diálogo: el aviso de la llamada se muestra
  // cuando el diálogo ya se cerró y quizá la pantalla ya no está montada.
  final messenger = ScaffoldMessenger.maybeOf(context);
  final callFailed = AppLocalizations.of(context).sharedWhatsappCallFailed;
  await showDialog<void>(
    context: context,
    builder: (dialogContext) {
      final l10n = AppLocalizations.of(dialogContext);
      return AlertDialog(
        title: Text(l10n.sharedWhatsappOpenFailedTitle),
        content: Text(l10n.sharedWhatsappOpenFailedBody),
        actions: [
          if (dial != null && dial.isNotEmpty)
            TextButton(
              onPressed: () {
                Navigator.of(dialogContext).pop();
                unawaited(
                  _call(launcher, dial, () {
                    messenger?.showSnackBar(
                      SnackBar(content: Text(callFailed)),
                    );
                  }),
                );
              },
              child: Text(l10n.sharedWhatsappCall),
            ),
          TextButton(
            onPressed: () {
              final web = Uri.https('api.whatsapp.com', '/send', {
                'phone': number.replaceAll(RegExp('[^0-9]'), ''),
                if (message.isNotEmpty) 'text': message,
              });
              unawaited(launcher.open(web));
              Navigator.of(dialogContext).pop();
            },
            child: Text(l10n.sharedWhatsappWeb),
          ),
          TextButton(
            onPressed: () => Navigator.of(dialogContext).pop(),
            child: Text(l10n.sharedWhatsappClose),
          ),
        ],
      );
    },
  );
}

/// Llama a [dial]; si el dispositivo no puede (p. ej. una tableta sin
/// telefonía), lo dice con [onFailed] en vez de no hacer nada.
Future<void> _call(
  ExternalLauncher launcher,
  String dial,
  VoidCallback onFailed,
) async {
  final opened = await launcher.open(Uri(scheme: 'tel', path: dial));
  if (!opened) onFailed();
}

/// Botón que abre WhatsApp con un mensaje prellenado. Un solo objetivo táctil
/// de al menos 48 dp; texto + ícono (RNF-076).
class WhatsAppButton extends ConsumerWidget {
  const new({
    required this.label,
    required this.message,
    super.key,
    this.phoneOverride,
    this.onBeforeOpen,
    this.filled = true,
    this.expand = true,
  });

  final String label;
  final String message;

  /// Número alternativo (p. ej. sede específica o canal de ingeniería).
  final String? phoneOverride;

  /// Gancho opcional ejecutado justo antes de abrir WhatsApp (p. ej. RF-065).
  final VoidCallback? onBeforeOpen;

  /// Primario (relleno) o secundario (contorno).
  final bool filled;

  /// Ocupa todo el ancho disponible (formularios y llamadas a la acción).
  final bool expand;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    void onPressed() {
      onBeforeOpen?.call();
      unawaited(
        openWhatsApp(
          context,
          ref,
          message: message,
          phoneOverride: phoneOverride,
        ),
      );
    }

    const icon = ExcludeSemantics(child: Icon(Icons.chat_outlined));
    final text = Flexible(child: Text(label, textAlign: TextAlign.center));
    final content = Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        icon,
        const SizedBox(width: IprSpace.s2),
        text,
      ],
    );
    final button = filled
        ? FilledButton(onPressed: onPressed, child: content)
        : OutlinedButton(onPressed: onPressed, child: content);
    return expand ? SizedBox(width: double.infinity, child: button) : button;
  }
}
