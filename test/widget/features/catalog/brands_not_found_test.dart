import 'package:flutter_test/flutter_test.dart';
import 'package:ipr_mobile/features/catalog/catalog.dart';
import 'package:ipr_mobile/shared/widgets/whatsapp_button.dart';
import 'package:material_ui/material_ui.dart';

import '../../../fixtures/catalog/fake_catalog_bff.dart';
import '../../../mocks/fake_http_adapter.dart';
import '../../../mocks/test_providers.dart';
import 'catalog_harness.dart';

/// Ciclo 5 · «¿No encuentras tu marca?» al final del directorio (web:
/// `/marcas`), con WhatsApp en vez de `/contacto`.
void main() {
  late FakeCatalogBff bff;

  setUp(() => bff = FakeCatalogBff());

  Future<void> scrollToCard(WidgetTester tester) => tester.scrollUntilVisible(
    find.text('¿No encuentras tu marca?'),
    200,
    scrollable: find.byType(Scrollable).first,
  );

  group('Ciclo 5 · directorio de marcas · ¿No encuentras tu marca?', () {
    testWidgets('muestra el texto de la web y el botón de WhatsApp', (
      tester,
    ) async {
      await pumpCatalog(tester, const BrandsScreen(), bff);
      await scrollToCard(tester);
      expect(find.text('¿No encuentras tu marca?'), findsOneWidget);
      expect(
        find.text(
          'Trabajamos con muchas más marcas. Contáctanos y te ayudamos a '
          'encontrar los repuestos que necesitas.',
        ),
        findsOneWidget,
      );
      expect(find.byType(WhatsAppButton), findsOneWidget);
      expect(find.text('Escribir por WhatsApp'), findsOneWidget);
    });

    testWidgets('el título es un encabezado y el botón mide 48 dp o más', (
      tester,
    ) async {
      final handle = tester.ensureSemantics();
      await pumpCatalog(tester, const BrandsScreen(), bff);
      await scrollToCard(tester);
      final title = tester.getSemantics(find.text('¿No encuentras tu marca?'));
      expect(title.flagsCollection.isHeader, isTrue);
      expect(
        tester.getSize(find.byType(FilledButton)).height,
        greaterThanOrEqualTo(48),
      );
      handle.dispose();
    });

    testWidgets('tocar el botón abre WhatsApp con un mensaje', (tester) async {
      final launcher = FakeExternalLauncher();
      await pumpCatalog(tester, const BrandsScreen(), bff, launcher: launcher);
      await scrollToCard(tester);
      await tester.tap(find.text('Escribir por WhatsApp'));
      await tester.pumpAndSettle();
      expect(launcher.opened, hasLength(1));
      expect(launcher.opened.single.toString(), contains('wa.me'));
    });

    testWidgets('texto al 200 % sin desbordar', (tester) async {
      await pumpCatalog(
        tester,
        const BrandsScreen(),
        bff,
        textScale: 2,
        size: const Size(320, 568),
      );
      await scrollToCard(tester);
      expect(tester.takeException(), isNull);
    });

    testWidgets('sin marcas se muestra el vacío y no la tarjeta', (
      tester,
    ) async {
      bff.on('/brands', (_) => FakeHttpAdapter.json({'data': <Object?>[]}));
      await pumpCatalog(tester, const BrandsScreen(), bff);
      expect(find.text('Aún no hay marcas para mostrar.'), findsOneWidget);
      expect(find.text('¿No encuentras tu marca?'), findsNothing);
    });
  });
}
