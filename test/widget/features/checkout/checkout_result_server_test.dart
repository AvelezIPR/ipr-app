import 'package:flutter_test/flutter_test.dart';
import 'package:ipr_mobile/core/errors/app_failure.dart';
import 'package:ipr_mobile/core/network/result.dart';
import 'package:ipr_mobile/features/checkout/domain/entities/checkout_status.dart';
import 'package:ipr_mobile/features/checkout/domain/entities/payment_state.dart';
import 'package:ipr_mobile/features/checkout/domain/rules/checkout_flow.dart';
import 'package:ipr_mobile/shared/navigation/routes.dart';

import '../../../unit/features/checkout/support/checkout_fakes.dart';
import 'support/checkout_widget_support.dart';

const String _resultRoute = Routes.checkoutResult;

/// La app espera el regreso del pago: lo que se vea sale del servidor.
const _awaiting = CheckoutFlowState(
  phase: CheckoutPhase.awaitingResult,
  checkoutRef: refA,
);

CheckoutStatus _status(
  PaymentState state, {
  String label = 'Etiqueta del servidor',
}) => CheckoutStatus(
  checkoutRef: refA,
  order: VerifiedOrder(
    id: 1001,
    number: '1001',
    statusLabel: label,
    paymentState: state,
  ),
);

void main() {
  group('TC-079 · AC-056-9 · AC-056-1 · el resultado sale de la respuesta del '
      'servidor (GET /checkout/{ref})', () {
    // Estado del servidor -> (título, vacía el carrito).
    const matrix = <PaymentState, (String, bool)>{
      PaymentState.paid: ('Pago confirmado', true),
      PaymentState.pending: ('Pago en verificación', false),
      PaymentState.failed: ('El pago no se completó', false),
      PaymentState.cancelled: ('Pago cancelado', false),
      PaymentState.refunded: ('Pedido reembolsado', false),
      PaymentState.unknown: ('Estado del pedido por confirmar', false),
    };

    for (final entry in matrix.entries) {
      testWidgets(
        '${entry.key.name}: el servidor responde y se pinta "${entry.value.$1}"',
        (tester) async {
          final repo = FakeCheckoutRepository()
            ..statusResults.add(Ok(_status(entry.key)));
          final h = await pumpCheckout(
            tester,
            start: _resultRoute,
            repo: repo,
            seed: _awaiting,
          );

          expect(repo.statusCalls, isNotEmpty);
          expect(repo.statusCalls, everyElement(refA));
          expect(find.text(entry.value.$1), findsOneWidget);
          expect(find.text('Pedido número 1001'), findsOneWidget);
          expect(h.cart.clearCalls, entry.value.$2 ? 1 : 0);
          // Solo el pagado afirma éxito.
          expect(
            find.text('Pago confirmado'),
            entry.key == PaymentState.paid ? findsOneWidget : findsNothing,
          );
        },
      );
    }

    testWidgets(
      'AC-056-8 · estado no mapeado: muestra el statusLabel del servidor, sin éxito ni fallo',
      (tester) async {
        final repo = FakeCheckoutRepository()
          ..statusResults.add(
            Ok(_status(PaymentState.unknown, label: 'En revisión de fraude')),
          );
        final h = await pumpCheckout(
          tester,
          start: _resultRoute,
          repo: repo,
          seed: _awaiting,
        );

        expect(find.text('Estado del pedido por confirmar'), findsOneWidget);
        expect(
          find.text('Estado del pedido: En revisión de fraude'),
          findsOneWidget,
        );
        expect(find.text('Pago confirmado'), findsNothing);
        expect(find.text('El pago no se completó'), findsNothing);
        expect(h.cart.clearCalls, 0);
        expect(anyButtonLabeled('Ver mis pedidos'), findsOneWidget);
        expect(anyButtonLabeled('Reintentar pago'), findsNothing);
      },
    );

    testWidgets(
      'estado no mapeado sin statusLabel: no inventa una etiqueta ni falla',
      (tester) async {
        final repo = FakeCheckoutRepository()
          ..statusResults.add(Ok(_status(PaymentState.unknown, label: '')));
        await pumpCheckout(
          tester,
          start: _resultRoute,
          repo: repo,
          seed: _awaiting,
        );

        expect(find.text('Estado del pedido por confirmar'), findsOneWidget);
        expect(find.textContaining('Estado del pedido:'), findsNothing);
        expect(find.textContaining('null'), findsNothing);
        expect(tester.takeException(), isNull);
      },
    );

    testWidgets(
      'AC-056-1 · el número visible es el del servidor, no el de la semilla ni el del enlace',
      (tester) async {
        final repo = FakeCheckoutRepository()
          ..statusResults.add(
            const Ok(
              CheckoutStatus(
                checkoutRef: refA,
                order: VerifiedOrder(
                  id: 5,
                  number: 'IPR-2026-0042',
                  statusLabel: '',
                  paymentState: PaymentState.paid,
                ),
              ),
            ),
          );
        await pumpCheckout(
          tester,
          start: '$_resultRoute?order=999&status=failed',
          repo: repo,
          seed: _awaiting,
        );

        expect(find.text('Pedido número IPR-2026-0042'), findsOneWidget);
        expect(find.text('Pago confirmado'), findsOneWidget);
        expect(find.textContaining('999'), findsNothing);
      },
    );
  });

  group('TC-079 · AC-056-7 · falla del servidor al consultar el estado', () {
    const unconfirmed =
        'No pudimos confirmar el estado de tu pago. No lo damos por exitoso ni por fallido; vuelve a verificar.';

    final failures = <String, AppFailure>{
      'sin red': const NoConnection(),
      '500': const ServerFailure(),
      '503': const ServiceUnavailable(retryAfter: 30),
      'tiempo agotado': const RequestTimeout(),
    };

    for (final entry in failures.entries) {
      testWidgets(
        '${entry.key}: ni éxito ni fallo, con "Verificar de nuevo", y al volver el servidor confirma',
        (tester) async {
          final repo = FakeCheckoutRepository()
            ..statusResults.add(Err(entry.value));
          final h = await pumpCheckout(
            tester,
            start: _resultRoute,
            repo: repo,
            seed: _awaiting,
          );

          expect(find.text(unconfirmed), findsOneWidget);
          expect(find.text('Pago confirmado'), findsNothing);
          expect(find.text('El pago no se completó'), findsNothing);
          expect(find.textContaining('Pedido número'), findsNothing);
          expect(find.textContaining('500'), findsNothing);
          expect(find.textContaining('503'), findsNothing);
          expect(anyButtonLabeled('Verificar de nuevo'), findsOneWidget);
          expect(h.cart.clearCalls, 0);
          expect(repo.createCalls, isEmpty);
          expect(tester.takeException(), isNull);

          // El servidor se recupera y confirma el pago.
          repo.statusResults
            ..clear()
            ..add(Ok(_status(PaymentState.paid)));
          await tapButton(tester, anyButtonLabeled('Verificar de nuevo'));
          expect(find.text('Pago confirmado'), findsOneWidget);
          expect(find.text(unconfirmed), findsNothing);
          expect(h.cart.clearCalls, 1);
          expect(repo.createCalls, isEmpty);
        },
      );
    }
  });
}
