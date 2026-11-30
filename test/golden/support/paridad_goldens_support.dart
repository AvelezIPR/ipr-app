import 'package:alchemist/alchemist.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_riverpod/misc.dart' show Override;
import 'package:go_router/go_router.dart';
import 'package:ipr_mobile/l10n/app_localizations.dart';
import 'package:ipr_mobile/shared/design_system/ipr_localizations.dart';
import 'package:ipr_mobile/shared/design_system/ipr_theme.dart';
import 'package:ipr_mobile/shared/design_system/tokens/typography_tokens.dart';
import 'package:material_ui/material_ui.dart';

/// Ancho de la pantalla de referencia de los goldens (360 dp, RNF-068).
const double goldenWidth = 360;

/// Tema claro con la fuente determinista `'Ahem'` en todo [TextTheme], estilos
/// de botones, barra de navegación y [IprTextStyles], para que los goldens
/// sean idénticos en Windows y Ubuntu (CI) aunque el `MaterialApp` interno
/// reemplace el tema que inyecta Alchemist.
ThemeData goldenCiTheme() {
  final base = IprTheme.light();
  const ahem = 'Ahem';
  final textTheme = base.textTheme.apply(fontFamily: ahem);
  final extensions = base.extensions.values
      .map(
        (ext) => ext is IprTextStyles
            ? IprTextStyles(
                priceCard: ext.priceCard.copyWith(fontFamily: ahem),
                monoSku: ext.monoSku.copyWith(fontFamily: ahem),
              )
            : ext,
      )
      .toList(growable: false);
  return base.copyWith(
    platform: TargetPlatform.android,
    textTheme: textTheme,
    extensions: extensions,
    filledButtonTheme: FilledButtonThemeData(
      style: base.filledButtonTheme.style?.copyWith(
        textStyle: WidgetStatePropertyAll(textTheme.labelLarge),
      ),
    ),
    outlinedButtonTheme: OutlinedButtonThemeData(
      style: base.outlinedButtonTheme.style?.copyWith(
        textStyle: WidgetStatePropertyAll(textTheme.labelLarge),
      ),
    ),
    textButtonTheme: TextButtonThemeData(
      style: base.textButtonTheme.style?.copyWith(
        textStyle: WidgetStatePropertyAll(textTheme.labelLarge),
      ),
    ),
    navigationBarTheme: base.navigationBarTheme.copyWith(
      labelTextStyle: WidgetStatePropertyAll(textTheme.labelMedium),
    ),
  );
}

/// Ejecuta [body] con la configuración de goldens "CI" (independientes de la
/// plataforma): solo se generan y comparan los de `goldens/ci/`.
void runCiGoldens(void Function() body) => AlchemistConfig.runWithConfig(
  config: const AlchemistConfig(
    platformGoldensConfig: PlatformGoldensConfig(enabled: false),
    ciGoldensConfig: CiGoldensConfig(diffThreshold: 0.01),
  ),
  run: body,
);

/// Un widget suelto (p. ej. una tarjeta) con tema, localización es-CO, escala
/// de texto y `ProviderScope`, de ancho [width] y alto intrínseco.
Widget goldenWidget(
  Widget child, {
  required double textScale,
  List<Override> overrides = const [],
  double width = goldenWidth,
}) => SizedBox(
  width: width,
  child: ProviderScope(
    overrides: overrides,
    child: Localizations(
      locale: iprLocale,
      delegates: iprLocalizationsDelegates,
      child: Theme(
        data: goldenCiTheme(),
        child: MediaQuery(
          data: MediaQueryData(
            size: Size(width, 800),
            textScaler: TextScaler.linear(textScale),
          ),
          child: Material(type: MaterialType.transparency, child: child),
        ),
      ),
    ),
  ),
);

/// Una pantalla completa de [size] dentro de su propio `MaterialApp`.
///
/// Con [router] se monta `MaterialApp.router` (pantallas que navegan con
/// `go_router`); si no, [home] va dentro de un `Scaffold`.
Widget goldenScreen({
  required Size size,
  required double textScale,
  required List<Override> overrides,
  Widget? home,
  GoRouter? router,
}) {
  assert((home == null) != (router == null), 'Indica home o router, no ambos.');
  Widget scaled(BuildContext context, Widget? app) => MediaQuery(
    data: MediaQuery.of(context)
        .copyWith(size: size, textScaler: TextScaler.linear(textScale)),
    child: app!,
  );
  return SizedBox(
    width: size.width,
    height: size.height,
    child: ProviderScope(
      overrides: overrides,
      child: router != null
          ? MaterialApp.router(
              debugShowCheckedModeBanner: false,
              theme: goldenCiTheme(),
              locale: iprLocale,
              localizationsDelegates: iprLocalizationsDelegates,
              supportedLocales: AppLocalizations.supportedLocales,
              builder: scaled,
              routerConfig: router,
            )
          : MaterialApp(
              debugShowCheckedModeBanner: false,
              theme: goldenCiTheme(),
              locale: iprLocale,
              localizationsDelegates: iprLocalizationsDelegates,
              supportedLocales: AppLocalizations.supportedLocales,
              builder: scaled,
              home: Scaffold(body: home),
            ),
    ),
  );
}
