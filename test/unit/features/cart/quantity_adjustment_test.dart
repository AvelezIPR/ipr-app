import 'package:flutter_test/flutter_test.dart';
import 'package:ipr_mobile/core/network/result.dart';
import 'package:ipr_mobile/core/storage/durable_store.dart';
import 'package:ipr_mobile/features/cart/domain/entities/cart.dart';
import 'package:ipr_mobile/features/cart/domain/entities/cart_overview.dart';
import 'package:ipr_mobile/features/cart/domain/entities/cart_validation.dart';
import 'package:ipr_mobile/features/cart/domain/rules/cart_reconciler.dart';
import 'package:ipr_mobile/features/cart/domain/rules/checkout_gate.dart';
import 'package:ipr_mobile/shared/domain/money.dart';
import 'package:ipr_mobile/shared/domain/price_status.dart';
import 'package:ipr_mobile/shared/domain/quantity_range.dart';

import 'cart_test_support.dart';

/// Validación del servidor donde el producto [id] ya tiene el rango [range].
CartValidation _validationWithRange(
  int id,
  int quantity,
  QuantityRange range,
) => validationOf([
  ValidatedCartLine(
    id: id,
    quantity: quantity,
    status: CartLineStatus.available,
    product: productOf(id: id, range: range),
    lineSubtotal: Money(100000 * quantity),
  ),
]);

QuantityRange _range(int min, int max) =>
    QuantityRange.fromContract(min: min, max: max);

void main() {
  group(
    'M1 · la cantidad ajustada por el servidor no es un cambio silencioso',
    () {
      test(
        'bajar el máximo por debajo de la cantidad genera un aviso 10 → 5',
        () {
          final cart = Cart([lineOf(4521, 10)]);
          final result = reconcileCart(
            cart: cart,
            validation: _validationWithRange(4521, 10, _range(1, 5)),
          );
          expect(result.cart.lineOf(4521)!.quantity, 5);
          final change = result.changes[4521]!;
          expect(change.quantityChanged, isTrue);
          expect(change.previousQuantity, 10);
          expect(change.currentQuantity, 5);
          expect(change.hasChange, isTrue);
          expect(
            change.requiresAcknowledgement,
            isTrue,
            reason: 'el usuario paga otra cantidad: debe aceptarlo',
          );
        },
      );

      test('subir el mínimo por encima de la cantidad también se avisa', () {
        final result = reconcileCart(
          cart: Cart([lineOf(4521, 1)]),
          validation: _validationWithRange(4521, 1, _range(3, 10)),
        );
        expect(result.cart.lineOf(4521)!.quantity, 3);
        expect(result.changes[4521]!.previousQuantity, 1);
        expect(result.changes[4521]!.currentQuantity, 3);
      });

      test('una cantidad dentro del rango no genera aviso', () {
        final result = reconcileCart(
          cart: Cart([lineOf(4521, 4)]),
          validation: _validationWithRange(4521, 4, _range(1, 5)),
        );
        expect(result.cart.lineOf(4521)!.quantity, 4);
        expect(result.changes[4521]?.quantityChanged ?? false, isFalse);
      });

      test('el aviso sobrevive a una segunda revalidación sin aceptarse', () {
        final validation = _validationWithRange(4521, 10, _range(1, 5));
        final first = reconcileCart(
          cart: Cart([lineOf(4521, 10)]),
          validation: validation,
        );
        final second = reconcileCart(
          cart: first.cart,
          validation: _validationWithRange(4521, 5, _range(1, 5)),
          pending: first.changes,
        );
        final change = second.changes[4521]!;
        expect(change.previousQuantity, 10, reason: 'se recuerda lo original');
        expect(change.currentQuantity, 5);
      });

      test(
        'si el usuario cambia la cantidad, el aviso anterior queda atrás',
        () {
          final first = reconcileCart(
            cart: Cart([lineOf(4521, 10)]),
            validation: _validationWithRange(4521, 10, _range(1, 5)),
          );
          // El usuario baja a 3 por su cuenta y se vuelve a validar.
          final edited = first.cart.setQuantity(4521, 3);
          final second = reconcileCart(
            cart: edited,
            validation: _validationWithRange(4521, 3, _range(1, 5)),
            pending: first.changes,
          );
          expect(second.changes[4521]?.quantityChanged ?? false, isFalse);
        },
      );
    },
  );

  group('M1 · "Pagar" con cantidades ajustadas (controlador)', () {
    test(
      'revalida con el carrito ya acotado: no queda "sin verificar" y se pide '
      'aceptar el cambio',
      () async {
        final repo = FakeCartValidationRepository([
          Ok(_validationWithRange(4521, 10, _range(1, 5))),
          Ok(_validationWithRange(4521, 5, _range(1, 5))),
        ]);
        final container = cartContainer(
          durable: MemoryDurableStore(),
          validation: repo,
        );
        addTearDown(container.dispose);
        final cart = await loadedCart(container);
        await cart.add(4521, 10);

        final attempt = await cart.attemptCheckout();

        expect(repo.calls, hasLength(2), reason: 'una segunda pasada acotada');
        expect(repo.calls.first.lines.single.quantity, 10);
        expect(repo.calls.last.lines.single.quantity, 5);
        final state = container.read(cartProvider);
        expect(state.lines.single.quantity, 5);
        expect(state.validatedFor, {4521: 5});
        final change = state.changes[4521]!;
        expect(change.previousQuantity, 10);
        expect(change.currentQuantity, 5);
        // Bloqueado, pero por una razón visible (aceptar el cambio), no por
        // "no verificado" sin explicación.
        expect(attempt, CartCheckoutAttempt.blocked);
        expect(
          container.read(cartReadinessProvider),
          CartReadiness.pendingChanges,
        );

        cart.acceptChanges();
        expect(container.read(cartReadinessProvider), CartReadiness.ready);
        expect(await cart.attemptCheckout(), CartCheckoutAttempt.proceed);
      },
    );

    test('sin ajustes no se hace una segunda llamada', () async {
      final repo = FakeCartValidationRepository([
        Ok(_validationWithRange(4521, 3, _range(1, 5))),
      ]);
      final container = cartContainer(
        durable: MemoryDurableStore(),
        validation: repo,
      );
      addTearDown(container.dispose);
      final cart = await loadedCart(container);
      await cart.add(4521, 3);
      await cart.revalidate();
      expect(repo.calls, hasLength(1));
    });

    test(
      'la segunda pasada es una sola aunque el servidor siga acotando',
      () async {
        // Un servidor incoherente (siempre devuelve máximo 5 para lo que se le
        // mande) no puede provocar un bucle.
        final repo = FakeCartValidationRepository([
          Ok(_validationWithRange(4521, 10, _range(1, 5))),
        ]);
        final container = cartContainer(
          durable: MemoryDurableStore(),
          validation: repo,
        );
        addTearDown(container.dispose);
        final cart = await loadedCart(container);
        await cart.add(4521, 10);
        await cart.revalidate();
        expect(repo.calls.length, lessThanOrEqualTo(2));
      },
    );
  });

  group('M1 · igualdad de CartLineChange con cantidades', () {
    test('compara por valor y por cantidades', () {
      const a = CartLineChange(
        productId: 1,
        previousPrice: Priced(Money(100)),
        currentPrice: Priced(Money(100)),
        previousQuantity: 10,
        currentQuantity: 5,
      );
      const b = CartLineChange(
        productId: 1,
        previousPrice: Priced(Money(100)),
        currentPrice: Priced(Money(100)),
        previousQuantity: 10,
        currentQuantity: 5,
      );
      const c = CartLineChange(
        productId: 1,
        previousPrice: Priced(Money(100)),
        currentPrice: Priced(Money(100)),
        previousQuantity: 10,
        currentQuantity: 6,
      );
      expect(a, b);
      expect(a.hashCode, b.hashCode);
      expect(a == c, isFalse);
    });
  });
}
