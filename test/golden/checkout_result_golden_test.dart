// `goldenTest` registra la prueba y devuelve un Future que no hay que esperar
// (patrón documentado de alchemist), por eso se ignora `discarded_futures`.
// ignore_for_file: discarded_futures

import 'package:alchemist/alchemist.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:ipr_mobile/core/providers.dart';
import 'package:ipr_mobile/core/session/session_state.dart';
import 'package:ipr_mobile/core/storage/cache_store.dart';
import 'package:ipr_mobile/features/checkout/domain/entities/checkout_status.dart';
import 'package:ipr_mobile/features/checkout/domain/entities/payment_state.dart';
import 'package:ipr_mobile/features/checkout/domain/rules/checkout_flow.dart';
import 'package:ipr_mobile/features/checkout/presentation/controllers/checkout_controller.dart';
import 'package:ipr_mobile/features/checkout/presentation/screens/checkout_result_screen.dart';
import 'package:ipr_mobile/l10n/app_localizations.dart';
import 'package:ipr_mobile/shared/design_system/ipr_localizations.dart';
import 'package:ipr_mobile/shared/design_system/ipr_theme.dart';
import 'package:ipr_mobile/shared/design_system/tokens/typography_tokens.dart';
import 'package:ipr_mobile/shared/navigation/routes.dart';
import 'package:material_ui/material_ui.dart';

import '../unit/features/checkout/support/checkout_fakes.dart';
import '../widget/features/checkout/support/checkout_widget_support.dart';

/// Tema claro con la fuente determinista `'Ahem'` (misma técnica que
/// `design_system_golden_test.dart`) para que el golden de CI sea idéntico en
/// Windows y Ubuntu.
ThemeData _ciTheme() {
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
    appBarTheme: base.appBarTheme.copyWith(
      titleTextStyle: textTheme.titleLarge,
    ),
  );
}

CheckoutFlowState _outcome(CheckoutPhase phase, PaymentState state) =>
    CheckoutFlowState(
      phase: phase,
      checkoutRef: refA,
      order: VerifiedOrder(
        id: 1001,
        number: '1001',
        statusLabel: 'Etiqueta del servidor',
        paymentState: state,
      ),
    );

/// La pantalla real `CheckoutResultScreen` con el controlador en [seed], sin
/// red ni almacenamiento (todo con los dobles del checkout).
Widget _resultScene(CheckoutFlowState seed, {required double textScale}) {
  final router = GoRouter(
    initialLocation: Routes.checkoutResult,
    routes: [
      GoRoute(
        path: Routes.checkoutResult,
        builder: (_, _) => const CheckoutResultScreen(),
      ),
    ],
  );
  return SizedBox(
    width: 360,
    height: 640,
    child: ProviderScope(
      overrides: [
        ...checkoutTestOverrides(
          cart: FakeCheckoutCart(),
          repo: FakeCheckoutRepository(),
          browser: FakeSecureBrowser(),
          cache: MemoryCacheStore(),
          clock: ManualClock(),
          uuids: SequentialUuids(),
          session: FakeSessionController(
            const SessionAuthenticated(userId: 4821),
          ),
          remoteConfig: FakeRemoteConfigController(checkoutOn),
        ),
        screenProtectionProvider.overrideWithValue(FakeScreenProtection()),
        checkoutControllerProvider.overrideWith(
          () => SeededCheckoutController(seed),
        ),
      ],
      child: MaterialApp.router(
        debugShowCheckedModeBanner: false,
        theme: _ciTheme(),
        locale: iprLocale,
        localizationsDelegates: iprLocalizationsDelegates,
        supportedLocales: AppLocalizations.supportedLocales,
        routerConfig: router,
        builder: (context, app) => MediaQuery(
          data: MediaQuery.of(context)
              .copyWith(textScaler: TextScaler.linear(textScale)),
          child: app!,
        ),
      ),
    ),
  );
}

void main() {
  // Solo goldens "CI" (independientes de la plataforma).
  AlchemistConfig.runWithConfig(
    config: const AlchemistConfig(
      platformGoldensConfig: PlatformGoldensConfig(enabled: false),
      ciGoldensConfig: CiGoldensConfig(diffThreshold: 0.01),
    ),
    run: () {
      for (final scale in [1.0, 2.0]) {
        goldenTest(
          'TC-079 · AC-056-9 · los 6 estados del resultado a escala de texto $scale',
          fileName: 'checkout_result_x${scale.toStringAsFixed(1)}',
          constraints: const BoxConstraints(maxWidth: 1200),
          builder: () => GoldenTestGroup(
            columns: 3,
            children: [
              GoldenTestScenario(
                name: 'paid',
                child: _resultScene(
                  _outcome(CheckoutPhase.paid, PaymentState.paid),
                  textScale: scale,
                ),
              ),
              GoldenTestScenario(
                name: 'pending',
                child: _resultScene(
                  _outcome(CheckoutPhase.pending, PaymentState.pending),
                  textScale: scale,
                ),
              ),
              GoldenTestScenario(
                name: 'failed',
                child: _resultScene(
                  _outcome(CheckoutPhase.failed, PaymentState.failed),
                  textScale: scale,
                ),
              ),
              GoldenTestScenario(
                name: 'cancelled',
                child: _resultScene(
                  _outcome(CheckoutPhase.cancelled, PaymentState.cancelled),
                  textScale: scale,
                ),
              ),
              GoldenTestScenario(
                name: 'refunded',
                child: _resultScene(
                  _outcome(CheckoutPhase.failed, PaymentState.refunded),
                  textScale: scale,
                ),
              ),
              GoldenTestScenario(
                name: 'unknown (estado no mapeado)',
                child: _resultScene(
                  _outcome(CheckoutPhase.pending, PaymentState.unknown),
                  textScale: scale,
                ),
              ),
            ],
          ),
        );
      }
    },
  );
}
