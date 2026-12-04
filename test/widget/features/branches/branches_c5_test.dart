import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';
import 'package:ipr_mobile/core/network/request_cancellation.dart';
import 'package:ipr_mobile/core/network/result.dart';
import 'package:ipr_mobile/features/branches/branches.dart';
import 'package:ipr_mobile/features/branches/branches_providers.dart';
import 'package:ipr_mobile/features/branches/domain/entities/colombia_map.dart';
import 'package:ipr_mobile/l10n/app_localizations.dart';
import 'package:ipr_mobile/shared/design_system/ipr_localizations.dart';
import 'package:ipr_mobile/shared/design_system/ipr_theme.dart';
import 'package:ipr_mobile/shared/navigation/routes.dart';
import 'package:material_ui/material_ui.dart';

import '../../../mocks/test_providers.dart';

final class _Repo implements BranchesRepository {
  new(this.branches);

  final List<Branch> branches;

  @override
  Future<Result<BranchesSnapshot>> stores({
    bool forceRefresh = false,
    RequestCancellation? cancel,
  }) async => Ok(BranchesSnapshot(branches: branches));
}

Branch _b(String slug, String city, String name, {bool upcoming = false}) =>
    Branch(
      slug: slug,
      city: city,
      name: name,
      address: 'Calle $name',
      upcoming: upcoming,
      phones: const [],
    );

List<Branch> _data() => [
  _b('guayabal', 'Medellín', 'Guayabal'),
  _b('centro', 'Medellín', 'Centro'),
  _b('chapinero', 'Bogotá', 'Chapinero'),
  _b('cartagena', 'Cartagena', 'Cartagena', upcoming: true),
];

Future<void> _pump(
  WidgetTester tester, {
  String location = Routes.branches,
  double textScale = 1,
  Size size = const Size(360, 1800),
}) async {
  tester.view
    ..physicalSize = size
    ..devicePixelRatio = 1;
  tester.platformDispatcher.textScaleFactorTestValue = textScale;
  addTearDown(() {
    tester.view.resetPhysicalSize();
    tester.view.resetDevicePixelRatio();
    tester.platformDispatcher.clearAllTestValues();
  });
  final router = GoRouter(
    initialLocation: location,
    routes: [
      GoRoute(path: Routes.branches, builder: (_, _) => const BranchesScreen()),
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
        extra: [
          branchesRepositoryProvider.overrideWithValue(_Repo(_data())),
          colombiaMapProvider.overrideWith((ref) => ColombiaMap.empty),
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
  for (var i = 0; i < 4; i++) {
    await tester.pump();
  }
}

void main() {
  group('Ciclo 5 · Sedes · buscador de texto (web: SedesExplorador)', () {
    testWidgets('campo con etiqueta y conteo total «N sedes y sucursales»', (
      tester,
    ) async {
      await _pump(tester);
      expect(find.text('Busca la sede más cercana'), findsOneWidget);
      expect(
        find.text('3 sedes y sucursales en 2 ciudades de Colombia'),
        findsOneWidget,
      );
    });

    testWidgets('filtra por nombre de sede sin importar tildes ni mayúsculas', (
      tester,
    ) async {
      await _pump(tester);
      await tester.enterText(find.byType(TextField), 'GUAYABAL');
      await tester.pump();
      expect(find.text('Guayabal'), findsWidgets);
      expect(find.text('Centro'), findsNothing);
      expect(find.text('Chapinero'), findsNothing);
      expect(find.text('Coincide 1 sede con «GUAYABAL»'), findsOneWidget);
    });

    testWidgets('filtra por ciudad y conserva todas sus sedes', (tester) async {
      await _pump(tester);
      await tester.enterText(find.byType(TextField), 'bogota');
      await tester.pump();
      expect(find.text('Chapinero'), findsOneWidget);
      expect(find.text('Guayabal'), findsNothing);
      expect(find.text('Coincide 1 sede con «bogota»'), findsOneWidget);

      await tester.enterText(find.byType(TextField), 'medellin');
      await tester.pump();
      expect(find.text('Guayabal'), findsOneWidget);
      expect(find.text('Centro'), findsOneWidget);
      expect(find.text('Coinciden 2 sedes con «medellin»'), findsOneWidget);
    });

    testWidgets('sin coincidencias muestra el estado vacío', (tester) async {
      await _pump(tester);
      await tester.enterText(find.byType(TextField), 'zzz');
      await tester.pump();
      expect(find.text('Sin resultados para «zzz»'), findsOneWidget);
      expect(
        find.textContaining('Prueba con otro nombre de ciudad o sede'),
        findsOneWidget,
      );
      expect(find.text('Coinciden 0 sedes con «zzz»'), findsOneWidget);
    });

    testWidgets('borrar limpia el campo y vuelve a mostrar todo', (
      tester,
    ) async {
      await _pump(tester);
      expect(find.byTooltip('Borrar búsqueda'), findsNothing);
      await tester.enterText(find.byType(TextField), 'zzz');
      await tester.pump();
      final clear = find.byTooltip('Borrar búsqueda');
      expect(clear, findsOneWidget);
      expect(
        tester.getSize(clear).shortestSide,
        greaterThanOrEqualTo(48),
        reason: 'el botón de borrar mide 48 dp',
      );
      await tester.tap(clear);
      await tester.pump();
      expect(find.text('Sin resultados para «zzz»'), findsNothing);
      expect(find.text('Chapinero'), findsOneWidget);
      expect(find.byTooltip('Borrar búsqueda'), findsNothing);
    });

    testWidgets('el conteo es una región viva', (tester) async {
      final handle = tester.ensureSemantics();
      await _pump(tester);
      final node = tester.getSemantics(
        find.text('3 sedes y sucursales en 2 ciudades de Colombia'),
      );
      expect(node.flagsCollection.isLiveRegion, isTrue);
      handle.dispose();
    });

    testWidgets('texto al 200 % en 320 px sin desbordar', (tester) async {
      await _pump(tester, textScale: 2, size: const Size(320, 1800));
      await tester.enterText(find.byType(TextField), 'medellin');
      await tester.pump();
      expect(tester.takeException(), isNull);
    });
  });

  group('Ciclo 5 · Sede · «Otras sedes en {ciudad}»', () {
    testWidgets('lista las otras sedes abiertas de la ciudad, sin la actual', (
      tester,
    ) async {
      await _pump(tester, location: Routes.branchDetail('guayabal'));
      expect(find.text('¿Otras sedes en Medellín?'), findsOneWidget);
      expect(
        find.text(
          'Encuentra el punto de venta IPR más cercano a tu negocio en Medellín.',
        ),
        findsOneWidget,
      );
      // La actual aparece como título; la otra, como tile.
      expect(find.text('Centro'), findsOneWidget);
      expect(find.text('Chapinero'), findsNothing);
    });

    testWidgets('sin otras sedes en la ciudad el bloque no aparece', (
      tester,
    ) async {
      await _pump(tester, location: Routes.branchDetail('chapinero'));
      expect(find.textContaining('¿Otras sedes en'), findsNothing);
    });

    testWidgets('el tile mide 48 dp, tiene etiqueta y abre la otra ficha', (
      tester,
    ) async {
      final handle = tester.ensureSemantics();
      await _pump(tester, location: Routes.branchDetail('guayabal'));
      final tile = find.bySemanticsLabel('Abrir ficha de la sede Centro');
      expect(tile, findsOneWidget);
      expect(tester.getSize(tile).height, greaterThanOrEqualTo(48));
      await tester.ensureVisible(tile);
      await tester.tap(tile);
      await tester.pumpAndSettle();
      expect(find.text('Detalle de sede'), findsOneWidget);
      expect(find.text('¿Otras sedes en Medellín?'), findsOneWidget);
      handle.dispose();
    });

    testWidgets('200 % sin desbordar', (tester) async {
      await _pump(
        tester,
        location: Routes.branchDetail('guayabal'),
        textScale: 2,
        size: const Size(320, 1800),
      );
      expect(tester.takeException(), isNull);
    });
  });
}
