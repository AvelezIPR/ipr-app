import 'package:flutter_test/flutter_test.dart';
import 'package:ipr_mobile/core/network/result.dart';
import 'package:ipr_mobile/features/cart/domain/entities/cart_validation.dart';
import 'package:ipr_mobile/features/cart/domain/rules/checkout_gate.dart';
import 'package:ipr_mobile/shared/widgets/state_widgets.dart';

import 'cart_harness.dart';

/// TC-105 · RNF-022 · flutter_app_architecture §7.4 (parte de carrito): con
/// datos guardados que pueden estar desactualizados (instantánea de la línea
/// o revalidación caída) la pantalla lo avisa y la revalidación sigue siendo
/// obligatoria: no se paga con el precio guardado.
const staleBannerText =
    'Mostrando información guardada; puede no estar actualizada.';

FakeCartValidationRepository _repo(List<Result<CartValidation>> results) =>
    FakeCartValidationRepository(results);

Result<CartValidation> _ok(String fixture) => Ok(cartFixture(fixture));

void main() {
  group('TC-105 · RNF-022 · carrito con datos guardados', () {
    testWidgets('sin poder revalidar: aviso de obsoleto, precio guardado solo '
        'informativo y "Pagar" no avanza sin verificar', (tester) async {
      final validation = _repo([failureOffline, failureOffline]);
      final env = await pumpCart(
        tester,
        lines: [lineOf(4521, 1)],
        validation: validation,
      );

      expect(find.byType(StaleBanner), findsOneWidget);
      expect(find.text(staleBannerText), findsOneWidget);
      // Se ve lo guardado, pero el carrito no está verificado.
      expect(find.text('Producto 4521'), findsOneWidget);
      expect(
        env.container.read(cartReadinessProvider),
        CartReadiness.unverified,
      );

      await tester.tap(payButton);
      await tester.pumpAndSettle();

      // Se intentó revalidar (obligatorio) y, al fallar, no se navega.
      expect(validation.calls, hasLength(2));
      expect(
        find.text('Para pagar necesitas conexión a internet.'),
        findsOneWidget,
      );
      expect(destination('/checkout'), findsNothing);
      expect(env.state.lines.single.quantity, 1);
    });

    testWidgets(
      'precio guardado desactualizado: al revalidar se muestra el del '
      'servidor, se exige aceptar el cambio y solo entonces se paga',
      (tester) async {
        // Apertura sin red; luego "Pagar" con red → el servidor dice 110.000.
        final validation = _repo([
          failureOffline,
          _ok('CartValidation.price-changed.json'),
          _ok('CartValidation.price-changed.json'),
        ]);
        final env = await pumpCart(
          tester,
          lines: [lineOf(4521, 1)], // instantánea guardada: $ 100.000
          validation: validation,
        );
        expect(find.text(staleBannerText), findsOneWidget);
        expect(find.text(r'$ 100.000'), findsWidgets);

        // Primer "Pagar": revalida; el precio cambió → bloquea y avisa.
        await tester.tap(payButton);
        await tester.pumpAndSettle();
        expect(validation.calls, hasLength(2));
        expect(destination('/checkout'), findsNothing);
        expect(
          find.text('Hay cambios en tu carrito. Revísalos antes de pagar.'),
          findsOneWidget,
        );
        expect(find.text('El precio de 1 producto cambió'), findsOneWidget);
        expect(
          find.text(r'Precio actualizado: antes $ 100.000, ahora $ 110.000'),
          findsOneWidget,
        );
        expect(find.text(r'$ 110.000'), findsWidgets);
        expect(find.text(staleBannerText), findsNothing);
        expect(
          env.container.read(cartReadinessProvider),
          CartReadiness.pendingChanges,
        );
        expect(isEnabled(tester, payButton), isFalse);

        // Aceptado el cambio ("Ajustar"), "Pagar" revalida otra vez y avanza.
        await tester.tap(find.text('Ajustar'));
        await tester.pumpAndSettle();
        expect(isEnabled(tester, payButton), isTrue);
        await tester.tap(payButton);
        await tester.pumpAndSettle();
        expect(validation.calls, hasLength(3));
        expect(destination('/checkout'), findsOneWidget);
      },
    );
  });
}
