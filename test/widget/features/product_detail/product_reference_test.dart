import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';
import 'package:ipr_mobile/core/network/result.dart';
import 'package:ipr_mobile/features/product_detail/domain/entities/product_detail.dart';
import 'package:ipr_mobile/features/product_detail/presentation/widgets/product_reference.dart';
import 'package:ipr_mobile/l10n/app_localizations.dart';
import 'package:ipr_mobile/shared/design_system/ipr_localizations.dart';
import 'package:ipr_mobile/shared/design_system/ipr_theme.dart';
import 'package:ipr_mobile/shared/navigation/routes.dart';
import 'package:material_ui/material_ui.dart';

import 'product_detail_harness.dart';

List<ProductCategory> _categories(List<(String, String)> pairs) => [
  for (var i = 0; i < pairs.length; i++)
    ProductCategory(id: i + 1, slug: pairs[i].$1, name: pairs[i].$2),
];

/// Monta solo el bloque dentro de un `GoRouter` para comprobar la navegación.
Future<void> _pumpReference(
  WidgetTester tester, {
  String? brand = 'Copeland',
  String sku = '500-0144',
  List<ProductCategory> categories = const [],
  double textScale = 1,
  Size size = const Size(360, 800),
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
    routes: [
      GoRoute(
        path: '/',
        builder: (context, state) => Scaffold(
          body: SingleChildScrollView(
            child: ProductReference(
              brandName: brand,
              sku: sku,
              categories: categories,
            ),
          ),
        ),
      ),
      GoRoute(
        path: Routes.catalogList,
        builder: (context, state) => Scaffold(
          body: Text('LISTADO ${state.uri.queryParameters['category']}'),
        ),
      ),
    ],
  );
  addTearDown(router.dispose);
  await tester.pumpWidget(
    MaterialApp.router(
      theme: IprTheme.light(),
      locale: iprLocale,
      localizationsDelegates: iprLocalizationsDelegates,
      supportedLocales: AppLocalizations.supportedLocales,
      routerConfig: router,
    ),
  );
  await tester.pumpAndSettle();
}

void main() {
  group('Ficha · bloque «Referencia» (paridad con la web)', () {
    testWidgets('muestra marca, SKU y categoría con su título', (tester) async {
      await _pumpReference(
        tester,
        categories: _categories([('compresores', 'Compresores')]),
      );
      expect(find.text('Referencia'), findsOneWidget);
      expect(find.text('Marca'), findsOneWidget);
      expect(find.text('Copeland'), findsOneWidget);
      expect(find.text('SKU'), findsOneWidget);
      expect(find.text('500-0144'), findsOneWidget);
      expect(find.text('Categoría'), findsOneWidget);
      expect(find.text('Compresores'), findsOneWidget);
    });

    testWidgets('la categoría abre el listado de esa categoría', (
      tester,
    ) async {
      await _pumpReference(
        tester,
        categories: _categories([('compresores', 'Compresores')]),
      );
      await tester.tap(find.text('Compresores'));
      await tester.pumpAndSettle();
      expect(find.text('LISTADO compresores'), findsOneWidget);
    });

    testWidgets('el enlace mide al menos 48 dp y se anuncia como enlace', (
      tester,
    ) async {
      final handle = tester.ensureSemantics();
      await _pumpReference(
        tester,
        categories: _categories([('compresores', 'Compresores')]),
      );
      final size = tester.getSize(
        find.widgetWithText(TextButton, 'Compresores'),
      );
      expect(size.height, greaterThanOrEqualTo(48));
      expect(size.width, greaterThanOrEqualTo(48));
      expect(
        tester.getSemantics(
          find.bySemanticsLabel('Ver productos de la categoría Compresores'),
        ),
        isSemantics(isLink: true),
      );
      handle.dispose();
    });

    testWidgets('marca y SKU se anuncian como «nombre: valor»', (tester) async {
      final handle = tester.ensureSemantics();
      await _pumpReference(tester);
      expect(find.bySemanticsLabel('Marca: Copeland'), findsOneWidget);
      expect(find.bySemanticsLabel('SKU: 500-0144'), findsOneWidget);
      handle.dispose();
    });

    testWidgets('sin marca, SKU ni categorías no se pinta nada', (
      tester,
    ) async {
      await _pumpReference(tester, brand: null, sku: '  ');
      expect(find.text('Referencia'), findsNothing);
      expect(find.text('Marca'), findsNothing);
    });

    testWidgets('omite las filas sin dato', (tester) async {
      await _pumpReference(
        tester,
        brand: null,
        categories: _categories([('refrigeracion', 'Refrigeración')]),
      );
      expect(find.text('Referencia'), findsOneWidget);
      expect(find.text('Marca'), findsNothing);
      expect(find.text('SKU'), findsOneWidget);
      expect(find.text('Categoría'), findsOneWidget);
    });

    testWidgets('descarta categorías ilegibles y repetidas', (tester) async {
      await _pumpReference(
        tester,
        categories: _categories([
          ('', 'Sin slug'),
          ('con espacios y/barras', 'Slug raro'),
          ('../admin', 'Ruta'),
          ('sin-nombre', '   '),
          ('valida', 'Válida'),
          ('valida', 'Válida repetida'),
        ]),
      );
      expect(find.text('Válida'), findsOneWidget);
      expect(find.text('Sin slug'), findsNothing);
      expect(find.text('Slug raro'), findsNothing);
      expect(find.text('Ruta'), findsNothing);
      expect(find.text('Válida repetida'), findsNothing);
      expect(find.byType(TextButton), findsOneWidget);
    });

    testWidgets('si todas las categorías son ilegibles no hay fila Categoría', (
      tester,
    ) async {
      await _pumpReference(tester, categories: _categories([('', 'Sin slug')]));
      expect(find.text('Categoría'), findsNothing);
      expect(find.text('Copeland'), findsOneWidget);
    });

    testWidgets('limita el número de categorías enlazadas', (tester) async {
      await _pumpReference(
        tester,
        categories: _categories([
          for (var i = 0; i < 9; i++) ('cat-$i', 'Categoría $i'),
        ]),
      );
      expect(
        find.byType(TextButton),
        findsNWidgets(ProductReference.maxCategories),
      );
    });

    testWidgets('texto del servidor con marcado se ve literal', (tester) async {
      await _pumpReference(
        tester,
        brand: '<b>Marca</b>',
        categories: _categories([('x', '<i>Cat</i>')]),
      );
      expect(find.text('<b>Marca</b>'), findsOneWidget);
      expect(find.text('<i>Cat</i>'), findsOneWidget);
    });

    testWidgets('al 200 % en 320x568 no desborda', (tester) async {
      await _pumpReference(
        tester,
        brand: 'Marca con un nombre muy largo para el ancho',
        sku: 'SKU-MUY-LARGO-1234567890-ABCDEFGHIJ',
        categories: _categories([
          ('aire-acondicionado', 'Aire acondicionado residencial'),
          ('mini-splits', 'Mini splits'),
        ]),
        textScale: 2,
        size: const Size(320, 568),
      );
      expect(tester.takeException(), isNull);
    });
  });

  group('Ficha · pantalla completa con «Referencia»', () {
    testWidgets('la ficha pinta SKU y categoría del producto', (tester) async {
      await pumpProduct(
        tester,
        repository: FakeProductDetailRepository([
          Ok(
            ProductDetailLoad(
              product: ProductDetail(
                summary: customProduct(sku: 'REF-9').summary,
                categories: _categories([('compresores', 'Compresores')]),
              ),
            ),
          ),
        ]),
      );
      await tester.scrollUntilVisible(
        find.text('Referencia'),
        200,
        scrollable: find.byType(Scrollable).first,
      );
      expect(find.text('Referencia'), findsOneWidget);
      expect(find.text('REF-9'), findsOneWidget);
      expect(find.text('Compresores'), findsOneWidget);
    });

    testWidgets('sin marca, SKU ni categorías la ficha no muestra el bloque', (
      tester,
    ) async {
      await pumpProduct(
        tester,
        repository: FakeProductDetailRepository([
          Ok(ProductDetailLoad(product: customProduct(sku: ''))),
        ]),
      );
      expect(find.text('Referencia', skipOffstage: false), findsNothing);
    });
  });
}
