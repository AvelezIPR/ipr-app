import 'package:flutter_test/flutter_test.dart';
import 'package:ipr_mobile/core/network/result.dart';
import 'package:ipr_mobile/features/cart/domain/entities/cart_validation.dart';
import 'package:ipr_mobile/features/cart/domain/rules/checkout_gate.dart';
import 'package:ipr_mobile/shared/domain/money.dart';
import 'package:ipr_mobile/shared/domain/quantity_range.dart';

import 'cart_harness.dart';

/// Revisión M1: si el servidor acota una cantidad a los límites vigentes del
/// producto, la pantalla lo dice y pide aceptarlo; no cambia nada en silencio.
Result<CartValidation> _validationWithMax(int quantity, int max) => Ok(
  validationOf([
    ValidatedCartLine(
      id: 4521,
      quantity: quantity,
      status: CartLineStatus.available,
      product: productOf(range: QuantityRange.fromContract(min: 1, max: max)),
      lineSubtotal: Money(100000 * quantity),
    ),
  ]),
);

void main() {
  group('M1 · cantidad ajustada por el servidor, a la vista', () {
    testWidgets(
      '"Pagar" avisa el ajuste (antes 10, ahora 5) y pide aceptarlo',
      (tester) async {
        final validation = FakeCartValidationRepository([
          _validationWithMax(10, 5),
          _validationWithMax(5, 5),
        ]);
        final env = await pumpCart(
          tester,
          lines: [lineOf(4521, 10)],
          validation: validation,
        );

        await tester.tap(payButton);
        await tester.pumpAndSettle();

        // No se avanza, y la razón es visible (no «sin verificar»).
        expect(destination('/checkout'), findsNothing);
        expect(
          env.container.read(cartReadinessProvider),
          CartReadiness.pendingChanges,
        );
        expect(
          find.text(
            'Cantidad ajustada a los límites del producto: antes 10, ahora 5',
          ),
          findsOneWidget,
        );
        // El banner y el aviso del botón no hablan solo de precios.
        expect(find.text('Cambió 1 producto de tu carrito'), findsOneWidget);
        expect(find.textContaining('El precio de'), findsNothing);
        expect(
          find.text('Acepta los cambios (Ajustar) para continuar.'),
          findsOneWidget,
        );
        expect(isEnabled(tester, payButton), isFalse);
        // La cantidad mostrada es la ajustada, y lo validado coincide con ella.
        expect(env.state.lines.single.quantity, 5);
        expect(validation.calls.last.lines.single.quantity, 5);

        // Aceptado el ajuste, se puede pagar.
        await tester.tap(find.text('Ajustar'));
        await tester.pumpAndSettle();
        expect(isEnabled(tester, payButton), isTrue);
        await tester.tap(payButton);
        await tester.pumpAndSettle();
        expect(destination('/checkout'), findsOneWidget);
      },
    );
  });
}
