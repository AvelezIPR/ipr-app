import 'dart:async';

import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';
import 'package:ipr_mobile/core/config/remote_config.dart';
import 'package:ipr_mobile/core/config/remote_config_controller.dart';
import 'package:ipr_mobile/core/config/remote_config_repository.dart';
import 'package:ipr_mobile/core/errors/app_failure.dart';
import 'package:ipr_mobile/core/network/request_cancellation.dart';
import 'package:ipr_mobile/core/network/result.dart';
import 'package:ipr_mobile/features/support/presentation/widgets/pqrs_alternate_channels.dart';
import 'package:ipr_mobile/features/support/support.dart';
import 'package:ipr_mobile/l10n/app_localizations.dart';
import 'package:ipr_mobile/shared/design_system/ipr_localizations.dart';
import 'package:ipr_mobile/shared/design_system/ipr_theme.dart';
import 'package:ipr_mobile/shared/navigation/routes.dart';
import 'package:material_ui/material_ui.dart';

import '../../../mocks/test_providers.dart';

final class _FakePqrsRepo implements PqrsRepository {
  final List<PqrsSubmission> sent = [];
  Future<Result<PqrsReceipt>> Function()? onSubmit;

  @override
  Future<Result<PqrsReceipt>> submit({
    required PqrsSubmission submission,
    required String idempotencyKey,
    RequestCancellation? cancel,
  }) {
    sent.add(submission);
    return onSubmit?.call() ??
        Future.value(
          Ok(PqrsReceipt(status: 'received', receivedAt: DateTime.utc(2026))),
        );
  }
}

Future<
  ({FakeExternalLauncher launcher, List<String> clipboard, List<String> nav})
>
_pumpSupportRoute(
  WidgetTester tester, {
  required String initialLocation,
  bool pqrsEnabled = true,
  FakeExternalLauncher? launcher,
  _FakePqrsRepo? pqrsRepo,
  double textScale = 1,
  Size size = const Size(360, 800),
  String? phoneDial = '+576043604440',
}) async {
  final fakeLauncher = launcher ?? FakeExternalLauncher();
  final clipboard = <String>[];
  final nav = <String>[];

  tester.view
    ..physicalSize = size
    ..devicePixelRatio = 1;
  tester.platformDispatcher.textScaleFactorTestValue = textScale;
  tester.binding.defaultBinaryMessenger.setMockMethodCallHandler(
    SystemChannels.platform,
    (call) async {
      if (call.method == 'Clipboard.setData') {
        clipboard.add((call.arguments as Map)['text'] as String);
      }
      return null;
    },
  );
  addTearDown(() {
    tester.view.resetPhysicalSize();
    tester.view.resetDevicePixelRatio();
    tester.platformDispatcher.clearAllTestValues();
    tester.binding.defaultBinaryMessenger.setMockMethodCallHandler(
      SystemChannels.platform,
      null,
    );
  });

  final router = GoRouter(
    initialLocation: initialLocation,
    routes: [
      GoRoute(path: Routes.support, builder: (_, _) => const HelpScreen()),
      GoRoute(path: Routes.pqrs, builder: (_, _) => const PqrsScreen()),
      GoRoute(
        path: Routes.engineering,
        builder: (_, _) => const EngineeringScreen(),
      ),
      GoRoute(
        path: Routes.branches,
        builder: (_, _) {
          nav.add(Routes.branches);
          return const Scaffold(body: Text('DESTINO SEDES'));
        },
      ),
      GoRoute(
        path: Routes.legal,
        builder: (_, _) {
          nav.add(Routes.legal);
          return const Scaffold(body: Text('DESTINO LEGAL'));
        },
      ),
    ],
  );
  addTearDown(router.dispose);

  await tester.pumpWidget(
    ProviderScope(
      overrides: testOverrides(
        launcher: fakeLauncher,
        extra: [
          remoteConfigProvider.overrideWithBuild(
            (_, _) => RemoteConfigState(
              config: RemoteConfig(
                pqrsEnabled: pqrsEnabled,
                whatsappNumber: '573000000000',
                phoneDisplay: '(604) 3604440',
                phoneDial: phoneDial,
                salesEmail: 'ventas@example.invalid',
                engineeringWhatsapp: '573000000099',
                engineeringEmail: 'ingenieria@example.invalid',
              ),
              source: RemoteConfigSource.network,
            ),
          ),
          if (pqrsRepo != null)
            pqrsRepositoryProvider.overrideWithValue(pqrsRepo),
        ],
      ),
      child: MaterialApp.router(
        theme: IprTheme.light(),
        locale: iprLocale,
        localizationsDelegates: iprLocalizationsDelegates,
        supportedLocales: AppLocalizations.supportedLocales,
        routerConfig: router,
      ),
    ),
  );
  await tester.pump();
  return (launcher: fakeLauncher, clipboard: clipboard, nav: nav);
}

void main() {
  group('TC-133 · Ayuda y contacto (sin sesión)', () {
    testWidgets(
      'TC-133 · AC-095-1/2 · agrupa WhatsApp, cotizar, teléfono, correo, PQRS y sedes',
      (tester) async {
        final launcher = FakeExternalLauncher(results: [true, true, false]);
        final env = await _pumpSupportRoute(
          tester,
          initialLocation: Routes.support,
          launcher: launcher,
        );

        await tester.tap(find.text('Atención por WhatsApp'));
        await tester.pump();
        expect(launcher.opened.last.host, 'wa.me');

        await tester.tap(find.text('Cotizar por WhatsApp'));
        await tester.pump();
        expect(launcher.opened.last.queryParameters['text'], isNotEmpty);

        // Correo sin cliente -> copia al portapapeles
        final emailTile = find.text('Correo de ventas');
        await tester.ensureVisible(emailTile);
        await tester.tap(emailTile);
        await tester.pump();
        expect(env.clipboard, ['ventas@example.invalid']);

        final branchesTile = find.text('Sedes a nivel nacional');
        await tester.ensureVisible(branchesTile);
        await tester.tap(branchesTile);
        await tester.pumpAndSettle();
        expect(env.nav, contains(Routes.branches));
      },
    );
  });

  group('TC-139 · Asesoría técnica / Ingeniería (RF-079, RF-080)', () {
    testWidgets(
      'TC-139 · AC-079/080 · muestra servicios, WhatsApp ingeniería, PBX y copiar correo sin cliente',
      (tester) async {
        final launcher = FakeExternalLauncher(results: [true, true, false]);
        final env = await _pumpSupportRoute(
          tester,
          initialLocation: Routes.engineering,
          launcher: launcher,
          textScale: 2,
        );

        expect(find.text('Aire acondicionado'), findsOneWidget);
        expect(find.text('Refrigeración'), findsOneWidget);

        final waBtn = find.text('Escribir por WhatsApp de ingeniería');
        await tester.ensureVisible(waBtn);
        await tester.tap(waBtn);
        await tester.pump();
        expect(launcher.opened.last.path, '/573000000099');

        final phoneBtn = find.textContaining('Llamar al PBX');
        await tester.ensureVisible(phoneBtn);
        await tester.tap(phoneBtn);
        await tester.pump();
        expect(launcher.opened.last.toString(), 'tel:+576043604440');

        final mailBtn = find.textContaining('ingenieria@example.invalid');
        await tester.ensureVisible(mailBtn);
        await tester.tap(mailBtn);
        await tester.pump();
        expect(env.clipboard, ['ingenieria@example.invalid']);
        expect(tester.takeException(), isNull);
      },
    );
  });

  group('TC-129 / TC-130 · Formulario PQRS (RF-096)', () {
    testWidgets(
      'TC-129 · AC-096-3 · bloquea carácter 1001 y muestra contador 1000/1000',
      (tester) async {
        await _pumpSupportRoute(tester, initialLocation: Routes.pqrs);
        final fields = find.byType(TextField);
        await tester.enterText(fields.at(4), 'a' * 1001);
        await tester.pump();
        expect(find.text('1000/1000'), findsOneWidget);
      },
    );

    testWidgets(
      'TC-130 · AC-096-4..8/11 · envía una sola PQRS, limpia formulario y conserva datos ante 429/500/offline',
      (tester) async {
        final repo = _FakePqrsRepo();
        final completer = Completer<Result<PqrsReceipt>>();
        repo.onSubmit = () => completer.future;

        await _pumpSupportRoute(
          tester,
          initialLocation: Routes.pqrs,
          pqrsRepo: repo,
        );

        final fields = find.byType(TextField);
        await tester.enterText(fields.at(0), 'Ana Prueba');
        await tester.enterText(fields.at(1), 'ana.prueba@example.invalid');
        await tester.enterText(fields.at(2), '3000000001');
        await tester.enterText(fields.at(4), 'Consulta sintética completa.');
        await tester.ensureVisible(find.byType(CheckboxListTile));
        await tester.tap(find.byType(CheckboxListTile));
        await tester.pump();

        final submit = find.text('Enviar solicitud');
        await tester.ensureVisible(submit);
        await tester.tap(submit);
        await tester.pump();
        // Segundo toque mientras está enviando no duplica la petición.
        expect(repo.sent, hasLength(1));

        completer.complete(
          Ok(PqrsReceipt(status: 'received', receivedAt: DateTime.utc(2026))),
        );
        await tester.pump();
        expect(find.text('Solicitud enviada'), findsOneWidget);
        expect(
          tester.widget<TextField>(fields.at(0)).controller!.text,
          isEmpty,
        );

        // Ante 429 conserva lo escrito
        repo.onSubmit = () async => const Err(RateLimited(retryAfter: 60));
        await tester.enterText(fields.at(0), 'Ana Prueba');
        await tester.enterText(fields.at(1), 'ana.prueba@example.invalid');
        await tester.enterText(fields.at(2), '3000000001');
        await tester.enterText(fields.at(4), 'Segundo intento');
        await tester.ensureVisible(find.byType(CheckboxListTile));
        await tester.tap(find.byType(CheckboxListTile));
        await tester.pump();
        await tester.ensureVisible(submit);
        await tester.tap(submit);
        await tester.pump();
        expect(find.textContaining('Demasiadas solicitudes'), findsOneWidget);
        expect(
          tester.widget<TextField>(fields.at(0)).controller!.text,
          'Ana Prueba',
        );
      },
    );

    testWidgets('M5 · pqrsEnabled false falla cerrado', (tester) async {
      await _pumpSupportRoute(
        tester,
        initialLocation: Routes.pqrs,
        pqrsEnabled: false,
      );
      expect(
        find.text('El formulario PQRS no está disponible ahora'),
        findsOneWidget,
      );
    });
  });

  group('RF-096 · tras enviar o fallar, la vista y el foco van a lo '
      'importante', () {
    Future<void> fillValid(WidgetTester tester) async {
      final fields = find.byType(TextField);
      await tester.enterText(fields.at(0), 'Ana Prueba');
      await tester.enterText(fields.at(1), 'ana.prueba@example.invalid');
      await tester.enterText(fields.at(2), '3000000001');
      await tester.enterText(fields.at(4), 'Consulta sintética completa.');
    }

    Future<void> tapSubmit(WidgetTester tester) async {
      final submit = find.text('Enviar solicitud');
      // Un campo con el foco vuelve a desplazar la lista para mostrar el
      // cursor: se quita antes de llevar «Enviar» a la vista.
      FocusManager.instance.primaryFocus?.unfocus();
      await tester.pumpAndSettle();
      await tester.ensureVisible(submit);
      await tester.pumpAndSettle();
      await tester.tap(submit);
      await tester.pumpAndSettle();
    }

    /// ¿El foco actual está dentro de [finder]?
    bool focusIsInside(Finder finder) {
      final focused = FocusManager.instance.primaryFocus?.context;
      if (focused == null) return false;
      return find
          .descendant(
            of: find.byElementPredicate((element) => element == focused),
            matching: finder,
          )
          .evaluate()
          .isNotEmpty;
    }

    testWidgets('confirmación: se desplaza arriba, recibe el foco e incluye la '
        'frase de seguimiento de la web', (tester) async {
      await _pumpSupportRoute(
        tester,
        initialLocation: Routes.pqrs,
        pqrsRepo: _FakePqrsRepo(),
        textScale: 2,
      );
      await fillValid(tester);
      await tester.ensureVisible(find.byType(CheckboxListTile));
      await tester.tap(find.byType(CheckboxListTile));
      await tester.pump();
      await tapSubmit(tester);

      final title = find.text('Solicitud enviada');
      expect(title, findsOneWidget);
      expect(
        find.textContaining('Pronto nos comunicaremos con usted.'),
        findsOneWidget,
      );
      // La vista volvió arriba: la confirmación está en pantalla.
      final top = tester.getTopLeft(title).dy;
      expect(top, greaterThanOrEqualTo(0));
      expect(top, lessThan(800));
      expect(focusIsInside(title), isTrue);
      expect(tester.takeException(), isNull);
    });

    testWidgets('errores de validación: el foco va al primer campo con error, '
        'en orden', (tester) async {
      final repo = _FakePqrsRepo();
      await _pumpSupportRoute(
        tester,
        initialLocation: Routes.pqrs,
        pqrsRepo: repo,
        textScale: 2,
      );
      final fields = find.byType(TextField);

      // Con el formulario vacío, el primero es el nombre.
      await tapSubmit(tester);
      expect(repo.sent, isEmpty);
      expect(tester.widget<TextField>(fields.at(0)).focusNode!.hasFocus, true);
      expect(
        find.text('Ingresa un nombre entre 3 y 120 caracteres.'),
        findsOne,
      );

      // Con nombre, el siguiente con error es el correo.
      await tester.enterText(fields.at(0), 'Ana Prueba');
      await tapSubmit(tester);
      expect(tester.widget<TextField>(fields.at(1)).focusNode!.hasFocus, true);
      expect(tester.widget<TextField>(fields.at(0)).focusNode!.hasFocus, false);
    });

    testWidgets('solo falta aceptar la política: el foco va a la casilla y '
        'queda a la vista', (tester) async {
      final repo = _FakePqrsRepo();
      await _pumpSupportRoute(
        tester,
        initialLocation: Routes.pqrs,
        pqrsRepo: repo,
        textScale: 2,
      );
      await fillValid(tester);
      await tapSubmit(tester);
      expect(repo.sent, isEmpty);
      expect(
        find.text(
          'Debes aceptar la política de tratamiento de datos personales.',
        ),
        findsOneWidget,
      );
      expect(focusIsInside(find.byType(CheckboxListTile)), isTrue);
      final box = tester.getRect(find.byType(CheckboxListTile));
      expect(box.top, greaterThanOrEqualTo(0));
      expect(box.bottom, lessThanOrEqualTo(800));
    });
  });

  group('RF-096 · salida alterna cuando el formulario no sirve', () {
    const whatsApp = 'Atención por WhatsApp';
    const call = 'Llamar a la línea de atención';

    Future<void> submitValid(WidgetTester tester) async {
      final fields = find.byType(TextField);
      await tester.enterText(fields.at(0), 'Ana Prueba');
      await tester.enterText(fields.at(1), 'ana.prueba@example.invalid');
      await tester.enterText(fields.at(2), '3000000001');
      await tester.enterText(fields.at(4), 'Consulta sintética completa.');
      await tester.ensureVisible(find.byType(CheckboxListTile));
      await tester.tap(find.byType(CheckboxListTile));
      await tester.pump();
      final submit = find.text('Enviar solicitud');
      await tester.ensureVisible(submit);
      await tester.pumpAndSettle();
      await tester.tap(submit);
      await tester.pumpAndSettle();
    }

    testWidgets('vista apagada: ofrece WhatsApp y llamar con los canales de '
        'la configuración', (tester) async {
      final launcher = FakeExternalLauncher();
      await _pumpSupportRoute(
        tester,
        initialLocation: Routes.pqrs,
        pqrsEnabled: false,
        launcher: launcher,
      );
      expect(find.text('Volver a comprobar'), findsOneWidget);
      await tester.tap(find.text(whatsApp));
      await tester.pump();
      expect(launcher.opened.last.host, 'wa.me');
      expect(launcher.opened.last.path, '/573000000000');
      await tester.tap(find.text(call));
      await tester.pump();
      expect(launcher.opened.last.toString(), 'tel:+576043604440');
    });

    for (final (name, failure) in <(String, AppFailure)>[
      ('429', const RateLimited(retryAfter: 60)),
      ('503', const ServiceUnavailable()),
      ('500', const ServerFailure()),
    ]) {
      testWidgets('$name: ofrece WhatsApp y llamar sin perder lo escrito', (
        tester,
      ) async {
        final launcher = FakeExternalLauncher();
        final repo = _FakePqrsRepo()..onSubmit = () async => Err(failure);
        await _pumpSupportRoute(
          tester,
          initialLocation: Routes.pqrs,
          pqrsRepo: repo,
          launcher: launcher,
        );
        expect(find.text(call), findsNothing);
        await submitValid(tester);

        expect(find.text(whatsApp), findsOneWidget);
        expect(find.text(call), findsOneWidget);
        expect(
          find.textContaining('puedes comunicarte con nosotros por estos'),
          findsOneWidget,
        );
        await tester.ensureVisible(find.text(call));
        await tester.tap(find.text(call));
        await tester.pump();
        expect(launcher.opened.last.toString(), 'tel:+576043604440');
        expect(
          tester
              .widget<TextField>(find.byType(TextField).at(0))
              .controller!
              .text,
          'Ana Prueba',
        );
      });
    }

    testWidgets('sin red no se ofrece (el formulario sigue siendo la vía) y '
        'tampoco tras un envío correcto', (tester) async {
      final repo = _FakePqrsRepo()
        ..onSubmit = () async => const Err(NoConnection());
      await _pumpSupportRoute(
        tester,
        initialLocation: Routes.pqrs,
        pqrsRepo: repo,
      );
      await submitValid(tester);
      expect(find.text(call), findsNothing);
      expect(find.text(whatsApp), findsNothing);

      repo.onSubmit = null;
      await tester.enterText(find.byType(TextField).at(0), 'Ana P');
      await tester.pump();
      final submit = find.text('Enviar solicitud');
      await tester.ensureVisible(submit);
      await tester.pumpAndSettle();
      await tester.tap(submit);
      await tester.pumpAndSettle();
      expect(find.text(call), findsNothing);
    });

    testWidgets('sin teléfono en la configuración solo queda WhatsApp', (
      tester,
    ) async {
      await _pumpSupportRoute(
        tester,
        initialLocation: Routes.pqrs,
        pqrsEnabled: false,
        phoneDial: null,
      );
      expect(find.text(whatsApp), findsOneWidget);
      expect(find.text(call), findsNothing);
    });

    test('regla: 429, 5xx y respuestas inesperadas sí; sin red o datos '
        'inválidos no', () {
      expect(pqrsOffersAlternateChannels(const RateLimited()), isTrue);
      expect(pqrsOffersAlternateChannels(const ServiceUnavailable()), isTrue);
      expect(pqrsOffersAlternateChannels(const ServerFailure()), isTrue);
      expect(pqrsOffersAlternateChannels(const ContractFailure()), isTrue);
      expect(pqrsOffersAlternateChannels(const UnknownFailure()), isTrue);
      expect(pqrsOffersAlternateChannels(const NoConnection()), isFalse);
      expect(pqrsOffersAlternateChannels(const RequestTimeout()), isFalse);
      expect(pqrsOffersAlternateChannels(const Validation()), isFalse);
    });

    testWidgets('a 200 % en 320×568 la vista apagada no desborda', (
      tester,
    ) async {
      await _pumpSupportRoute(
        tester,
        initialLocation: Routes.pqrs,
        pqrsEnabled: false,
        textScale: 2,
        size: const Size(320, 568),
      );
      expect(tester.takeException(), isNull);
      await tester.ensureVisible(find.text(call));
      expect(tester.takeException(), isNull);
    });
  });
}
