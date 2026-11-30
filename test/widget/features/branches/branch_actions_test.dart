import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';
import 'package:ipr_mobile/core/external/external_url_policy.dart';
import 'package:ipr_mobile/core/network/request_cancellation.dart';
import 'package:ipr_mobile/core/network/result.dart';
import 'package:ipr_mobile/features/branches/branches.dart';
import 'package:ipr_mobile/l10n/app_localizations.dart';
import 'package:ipr_mobile/shared/design_system/ipr_localizations.dart';
import 'package:ipr_mobile/shared/design_system/ipr_theme.dart';
import 'package:ipr_mobile/shared/navigation/routes.dart';
import 'package:material_ui/material_ui.dart';

import '../../../mocks/test_providers.dart';

/// Dirección sintética con tildes, `#`, `&` y comas (TC-125).
const _address = 'Calle 0 # 0-00, Local 1 & 2, Ciudad de Prueba, Medellín';

const _slug = 'sede-prueba-centro';
const _branchName = 'QA-SEDE-1 Centro';

/// Sede sintética operativa: cuatro teléfonos, WhatsApp propio y SIN
/// `mapsQuery`, para que "Cómo llegar" use la dirección.
Branch _branch() => const Branch(
  slug: _slug,
  city: 'Medellín',
  name: _branchName,
  address: _address,
  upcoming: false,
  whatsappNumber: '573000000009',
  phones: [
    BranchPhone(
      type: BranchPhoneType.landline,
      display: '(604) 3604440',
      dial: '+576043604440',
    ),
    BranchPhone(
      type: BranchPhoneType.salesParts,
      display: '300 000 0001',
      dial: '3000000001',
    ),
    BranchPhone(
      type: BranchPhoneType.mobile,
      display: '300 000 0003',
      dial: '3000000003',
    ),
  ],
);

final class _StaticBranchesRepository implements BranchesRepository {
  const new(this.branches);

  final List<Branch> branches;

  @override
  Future<Result<BranchesSnapshot>> stores({
    bool forceRefresh = false,
    RequestCancellation? cancel,
  }) async => Ok(BranchesSnapshot(branches: branches));
}

/// Política real de URL externas: toda URL que la app intenta abrir debe
/// pasarla (si no, `UrlLauncherExternalLauncher` devolvería `false`).
const _policy = ExternalUrlPolicy();

void _expectAllowed(Iterable<Uri> urls) {
  for (final url in urls) {
    expect(_policy.isAllowed(url), isTrue, reason: '$url');
  }
}

Future<void> _pumpDetail(
  WidgetTester tester, {
  required FakeExternalLauncher launcher,
}) async {
  tester.view
    ..physicalSize = const Size(360, 1800)
    ..devicePixelRatio = 1;
  addTearDown(() {
    tester.view
      ..resetPhysicalSize()
      ..resetDevicePixelRatio();
  });
  final router = GoRouter(
    initialLocation: Routes.branchDetail(_slug),
    routes: [
      GoRoute(
        path: '${Routes.branches}/:slug',
        builder: (_, state) =>
            BranchDetailScreen(slug: state.pathParameters['slug']!),
      ),
    ],
  );
  addTearDown(router.dispose);
  await tester.pumpWidget(
    ProviderScope(
      overrides: testOverrides(
        launcher: launcher,
        extra: [
          branchesRepositoryProvider.overrideWithValue(
            _StaticBranchesRepository([_branch()]),
          ),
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
  await tester.pump();
}

Future<void> _tap(WidgetTester tester, Finder finder) async {
  await tester.ensureVisible(finder);
  await tester.pump();
  await tester.tap(finder);
  await tester.pumpAndSettle();
}

void main() {
  group('TC-125 · AC-075-1 · AC-075-2 · Cómo llegar', () {
    testWidgets(
      'AC-075-2 · la URL de mapas con tildes, #, & y comas se decodifica igual a la dirección y la política la permite',
      (tester) async {
        final launcher = FakeExternalLauncher();
        await _pumpDetail(tester, launcher: launcher);

        await _tap(tester, find.text('Cómo llegar'));

        final uri = launcher.opened.single;
        _expectAllowed([uri]);
        expect(uri.scheme, 'https');
        expect(uri.host, 'www.google.com');
        expect(uri.path, startsWith('/maps'));
        expect(uri.fragment, isEmpty, reason: 'el # va codificado, no crudo');
        // Solo dos parámetros: el & de la dirección no parte la consulta.
        final params = Uri.splitQueryString(uri.query);
        expect(params.keys, unorderedEquals(['api', 'query']));
        expect(params['query'], _address);
        expect(uri.queryParameters['query'], _address);
        // En la cadena enviada, los separadores del texto van codificados.
        expect(uri.query, contains('%23'));
        expect(uri.query, contains('%26'));
        expect(uri.query, isNot(contains('# ')));
        expect(uri.query.split('&'), hasLength(2));
        expect(tester.takeException(), isNull);
      },
    );

    testWidgets(
      'AC-075-1 · sin app de mapas el destino es https (cae al navegador) y, si nada lo abre, avisa sin fallar',
      (tester) async {
        final launcher = FakeExternalLauncher(result: false);
        await _pumpDetail(tester, launcher: launcher);

        await _tap(tester, find.text('Cómo llegar'));

        // No se usa `geo:` ni un esquema propio de una app de mapas: un https
        // lo resuelve el navegador cuando no hay app de mapas.
        _expectAllowed(launcher.opened);
        expect(launcher.opened.single.scheme, 'https');
        expect(launcher.opened.single.host, 'www.google.com');
        expect(
          find.text('No pudimos abrir el mapa para esta dirección.'),
          findsOneWidget,
        );
        expect(find.text(_branchName), findsOneWidget);
        expect(find.textContaining('Exception'), findsNothing);
        expect(tester.takeException(), isNull);
      },
    );
  });

  group('TC-125 · AC-074-1 · AC-074-2 · Llamar', () {
    testWidgets(
      'AC-074-1 · cada teléfono abre tel: con su número sin formato ni espacios (marcador, sin marcar)',
      (tester) async {
        final launcher = FakeExternalLauncher();
        await _pumpDetail(tester, launcher: launcher);

        for (final (label, dial) in [
          ('(604) 3604440', '+576043604440'),
          ('300 000 0001', '3000000001'),
          ('300 000 0003', '3000000003'),
        ]) {
          await _tap(tester, find.textContaining(label));
          expect(launcher.opened.last.toString(), 'tel:$dial', reason: label);
          expect(launcher.opened.last.scheme, 'tel');
        }
        expect(launcher.opened, hasLength(3));
        _expectAllowed(launcher.opened);
        expect(tester.takeException(), isNull);
      },
    );

    testWidgets(
      'AC-074-2 · si el sistema no puede llamar, avisa con claridad sin cerrar la ficha',
      (tester) async {
        final launcher = FakeExternalLauncher(result: false);
        await _pumpDetail(tester, launcher: launcher);

        await _tap(tester, find.textContaining('(604) 3604440'));

        expect(launcher.opened.single.scheme, 'tel');
        expect(
          find.text('No pudimos abrir el marcador del teléfono.'),
          findsOneWidget,
        );
        expect(find.text(_branchName), findsOneWidget);
        expect(tester.takeException(), isNull);
      },
    );
  });

  group('TC-125 · AC-075-3 · WhatsApp de la sede', () {
    testWidgets(
      'el destino es el número de la sede (no el general) y el mensaje nombra la sede',
      (tester) async {
        final launcher = FakeExternalLauncher();
        await _pumpDetail(tester, launcher: launcher);

        await _tap(tester, find.text('Escribir por WhatsApp'));

        final uri = launcher.opened.single;
        _expectAllowed([uri]);
        expect(uri.host, 'wa.me');
        expect(uri.path, '/573000000009');
        expect(
          uri.queryParameters['text'],
          'Hola IPR, deseo comunicarme con la sede $_branchName.',
        );
        expect(tester.takeException(), isNull);
      },
    );

    testWidgets(
      'sin WhatsApp la alternativa web conserva el número de la sede y el mensaje',
      (tester) async {
        final launcher = FakeExternalLauncher(result: false);
        await _pumpDetail(tester, launcher: launcher);

        await _tap(tester, find.text('Escribir por WhatsApp'));
        expect(find.text('No pudimos abrir WhatsApp'), findsOneWidget);

        launcher.result = true;
        await _tap(tester, find.text('Abrir WhatsApp en el navegador'));

        final web = launcher.opened.last;
        expect(launcher.opened, hasLength(2));
        _expectAllowed(launcher.opened);
        expect(web.host, 'api.whatsapp.com');
        expect(web.queryParameters['phone'], '573000000009');
        expect(
          web.queryParameters['text'],
          'Hola IPR, deseo comunicarme con la sede $_branchName.',
        );
        expect(find.text('No pudimos abrir WhatsApp'), findsNothing);
        expect(tester.takeException(), isNull);
      },
    );
  });
}
