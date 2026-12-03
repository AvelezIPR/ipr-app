import 'package:ipr_mobile/shared/domain/money.dart';
import 'package:meta/meta.dart';

/// Línea del carrito tal como la ve el checkout (solo lectura).
///
/// Al BFF solo viajan [productId] y [quantity] (`{id, quantity}`, SC-020);
/// [name] y [unitPrice] son únicamente para mostrar el resumen: **nunca** se
/// envían ni cuentan en la igualdad (el monto lo decide la tienda, AC-052-2).
@immutable
final class CheckoutLine {
  const new({
    required this.productId,
    required this.quantity,
    this.name,
    this.unitPrice,
  });

  final int productId;
  final int quantity;

  /// Nombre para el resumen; puede faltar si el carrito aún no se validó.
  final String? name;

  /// Precio unitario informativo (IVA incluido) para el resumen; `null` si la
  /// línea no tiene precio vigente o no se puede comprar. Solo presentación.
  final Money? unitPrice;

  /// Importe informativo de la línea (`unitPrice × quantity`); `null` sin
  /// precio.
  Money? get lineTotal {
    final price = unitPrice;
    return price == null ? null : price * quantity;
  }

  /// Dos líneas son la misma petición si coinciden producto y cantidad (el
  /// nombre es solo de presentación).
  @override
  bool operator ==(Object other) =>
      other is CheckoutLine &&
      other.productId == productId &&
      other.quantity == quantity;

  @override
  int get hashCode => Object.hash(productId, quantity);

  @override
  String toString() => 'CheckoutLine($productId x$quantity)';
}

/// Subtotal **informativo** de las líneas con precio (IVA incluido). No es un
/// total a pagar ni incluye envío ni impuestos calculados (AC-051-2): el monto
/// final lo confirma la tienda al pagar.
@immutable
final class CheckoutSubtotal {
  const new({required this.amount, required this.excludedLines});

  final Money amount;

  /// Líneas que no suman por no tener precio vigente.
  final int excludedLines;
}

/// Subtotal informativo de [lines]; `null` si ninguna línea tiene precio (no
/// se muestra un «$ 0» inventado).
CheckoutSubtotal? checkoutSubtotalOf(List<CheckoutLine> lines) {
  var sum = Money.zero;
  var priced = 0;
  for (final line in lines) {
    final total = line.lineTotal;
    if (total == null) continue;
    sum = sum + total;
    priced++;
  }
  if (priced == 0) return null;
  return CheckoutSubtotal(amount: sum, excludedLines: lines.length - priced);
}

/// ¿Las dos listas describen exactamente la misma petición (orden incluido)?
bool sameCheckoutLines(List<CheckoutLine> a, List<CheckoutLine> b) {
  if (a.length != b.length) return false;
  for (var i = 0; i < a.length; i++) {
    if (a[i] != b[i]) return false;
  }
  return true;
}
