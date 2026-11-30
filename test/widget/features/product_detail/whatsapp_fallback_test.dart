import 'package:flutter_test/flutter_test.dart';
import 'package:ipr_mobile/core/config/remote_config.dart';
import 'package:ipr_mobile/core/network/result.dart';
import 'package:ipr_mobile/shared/domain/price_status.dart';
import 'package:material_ui/material_ui.dart';

import 'product_detail_harness.dart';

const _config = RemoteConfig(
  whatsappNumber: '573014021882',
  phoneDial: '+576043604440',
);

const _askLabel = 'Más información';
const _failedTitle = 'No pudimos abrir WhatsApp';
const _webLabel = 'Abrir WhatsApp en el navegador';
const _callLabel = 'Llamar a la línea de atención';

/// `P-SINPRECIO` con un lanzador simulado que responde [results] en orden
/// (`false` = "no se puede abrir"); el resto devuelve `true`.
Future<FakeExternalLauncher> _pumpSinPrecio(
  WidgetTester tester, {
  required List<bool> results,
  ProductDetailLoad? load,
  RemoteConfig config = _config,
}) async {
  final launcher = FakeExternalLauncher(results: results);
  await pumpProduct(
    tester,
    repository: load == null
        ? repoWith('ProductDetail.on-request.json')
        : FakeProductDetailRepository([Ok(load)]),
    launcher: launcher,
    config: config,
  );
  return launcher;
}

Future<void> _askAndFail(WidgetTester tester) async {
  await tester.tap(find.text(_askLabel));
  await tester.pumpAndSettle();
}

void main() {
  group('TC-057 · AC-063-1 · AC-063-2 · AC-063-3 · WhatsApp no disponible', () {
    testWidgets(
      'AC-063-1 · el primer intento lleva wa.me y el diálogo ofrece las dos alternativas sin texto técnico',
      (tester) async {
        final launcher = await _pumpSinPrecio(tester, results: [false]);
        await _askAndFail(tester);

        expect(launcher.opened, hasLength(1));
        expect(launcher.opened.single.host, 'wa.me');
        expect(find.text(_failedTitle), findsOneWidget);
        expect(find.text(_webLabel), findsOneWidget);
        expect(find.text(_callLabel), findsOneWidget);
        expect(find.text('Cerrar'), findsOneWidget);
        for (final technical in [
          'Exception',
          'null',
          'url_launcher',
          'false',
        ]) {
          expect(find.textContaining(technical), findsNothing);
        }
        expect(tester.takeException(), isNull);
      },
    );

    testWidgets(
      'AC-063-2/3 · "abrir en el navegador" conserva el número y el mensaje, https y sin marcar nada',
      (tester) async {
        final launcher = await _pumpSinPrecio(tester, results: [false, true]);
        await _askAndFail(tester);
        final first = launcher.opened.single;

        await tester.tap(find.text(_webLabel));
        await tester.pumpAndSettle();

        expect(launcher.opened, hasLength(2));
        final web = launcher.opened.last;
        expect(web.scheme, 'https');
        expect(web.queryParameters['phone'], '573014021882');
        expect(web.queryParameters['text'], first.queryParameters['text']);
        expect(
          web.queryParameters['text'],
          'Hola, quiero más información sobre Unidad condensadora especial (SKU 500-0145).',
        );
        // El diálogo se cierra y la ficha sigue ahí.
        expect(find.text(_failedTitle), findsNothing);
        expect(find.text('Unidad condensadora especial'), findsWidgets);
        expect(tester.takeException(), isNull);
      },
    );

    testWidgets(
      'AC-063-3 · un nombre con tildes, comillas, & y # llega idéntico a la alternativa web y sin # crudo',
      (tester) async {
        const name = 'Válvula de expansión 1/4" & tubo #3';
        final launcher = await _pumpSinPrecio(
          tester,
          results: [false, true],
          load: ProductDetailLoad(
            product: customProduct(
              name: name,
              sku: 'ABC-123',
              price: const OnRequest(),
            ),
          ),
        );
        await _askAndFail(tester);
        await tester.tap(find.text(_webLabel));
        await tester.pumpAndSettle();

        final first = launcher.opened.first;
        final web = launcher.opened.last;
        final text = web.queryParameters['text']!;
        expect(text, first.queryParameters['text']);
        expect(text, contains(name));
        expect(web.toString(), isNot(contains('#')));
        expect(web.toString(), isNot(contains('&tubo')));
        expect(web.toString(), isNot(contains('"')));
        expect(web.fragment, isEmpty);
      },
    );

    testWidgets(
      'AC-062-4 · "llamar" abre el marcador con el número de /config escrito, sin marcar por su cuenta',
      (tester) async {
        final launcher = await _pumpSinPrecio(tester, results: [false, true]);
        await _askAndFail(tester);

        await tester.tap(find.text(_callLabel));
        await tester.pumpAndSettle();

        expect(launcher.opened, hasLength(2));
        // Si la llamada sí se abre no hay aviso de fallo.
        expect(
          find.textContaining('No pudimos abrir el marcador'),
          findsNothing,
        );
        // `tel:` deja el número escrito en el marcador; marcar lo decide la
        // persona (la app no usa esquemas de llamada directa).
        expect(launcher.opened.last.toString(), 'tel:+576043604440');
        expect(launcher.opened.last.scheme, 'tel');
        expect(find.text(_failedTitle), findsNothing);
        expect(tester.takeException(), isNull);
      },
    );
  });

  group('TC-057 · AC-063-5 · AC-005-3 · dispositivo sin telefonía', () {
    testWidgets(
      'AC-063-5 · si el sistema no puede llamar, la app no falla ni se cierra y la ficha sigue usable',
      (tester) async {
        // WhatsApp falla y luego `tel:` también ("tableta sin telefonía").
        final launcher = await _pumpSinPrecio(tester, results: [false, false]);
        await _askAndFail(tester);

        await tester.tap(find.text(_callLabel));
        await tester.pumpAndSettle();

        expect(launcher.opened.last.scheme, 'tel');
        expect(tester.takeException(), isNull);
        expect(find.text(_failedTitle), findsNothing);
        expect(find.text('Unidad condensadora especial'), findsWidgets);
        // Mensaje claro: no se queda sin decir nada (TC-057, resultado esperado).
        expect(
          find.text(
            'No pudimos abrir el marcador del teléfono. '
            'Escribe el número en tu teléfono para llamar.',
          ),
          findsOneWidget,
        );

        // Sigue siendo posible volver a intentarlo.
        launcher.result = false;
        await _askAndFail(tester);
        expect(find.text(_failedTitle), findsOneWidget);
        expect(find.text(_webLabel), findsOneWidget);
      },
    );

    testWidgets(
      'AC-005-3 · si fallan WhatsApp, la web y la llamada la app no lanza excepciones',
      (tester) async {
        final launcher = await _pumpSinPrecio(
          tester,
          results: [false, false, false],
        );
        await _askAndFail(tester);
        await tester.tap(find.text(_webLabel));
        await tester.pumpAndSettle();
        expect(launcher.opened.last.host, 'api.whatsapp.com');
        expect(tester.takeException(), isNull);

        await _askAndFail(tester);
        await tester.tap(find.text(_callLabel));
        await tester.pumpAndSettle();
        expect(tester.takeException(), isNull);
        expect(find.byType(Scaffold), findsWidgets);
      },
    );

    testWidgets('"Cerrar" descarta el diálogo sin abrir nada más', (
      tester,
    ) async {
      final launcher = await _pumpSinPrecio(tester, results: [false]);
      await _askAndFail(tester);
      await tester.tap(find.text('Cerrar'));
      await tester.pumpAndSettle();
      expect(find.text(_failedTitle), findsNothing);
      expect(launcher.opened, hasLength(1));
    });
  });
}
