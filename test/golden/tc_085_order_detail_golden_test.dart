// `goldenTest` registra la prueba y devuelve un Future que no hay que esperar
// (patrón documentado de alchemist), por eso se ignora `discarded_futures`.
// ignore_for_file: discarded_futures

import 'package:alchemist/alchemist.dart';
import 'package:flutter_riverpod/misc.dart' show Override;
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';
import 'package:ipr_mobile/core/errors/app_failure.dart';
import 'package:ipr_mobile/core/external/screen_protection.dart';
import 'package:ipr_mobile/core/network/request_cancellation.dart';
import 'package:ipr_mobile/core/network/result.dart';
import 'package:ipr_mobile/core/providers.dart';
import 'package:ipr_mobile/features/orders/domain/entities/order_entities.dart';
import 'package:ipr_mobile/features/orders/domain/repositories/orders_repository.dart';
import 'package:ipr_mobile/features/orders/orders.dart';
import 'package:ipr_mobile/features/orders/orders_providers.dart';
import 'package:ipr_mobile/shared/domain/money.dart';
import 'package:ipr_mobile/shared/navigation/routes.dart';
import 'package:material_ui/material_ui.dart';

import '../mocks/test_providers.dart';
import 'support/paridad_goldens_support.dart';

/// Protección de pantalla que no toca el canal de la plataforma.
final class _NoopProtection implements ScreenProtection {
  @override
  Future<void> enable() async {}

  @override
  Future<void> disable() async {}
}

/// Repositorio que entrega siempre el mismo detalle.
final class _FixedOrdersRepository implements OrdersRepository {
  const new(this.detail);

  final OrderDetail detail;

  @override
  Future<Result<OrderPage>> listOrders({
    int page = 1,
    int perPage = OrdersRepository.defaultPerPage,
    RequestCancellation? cancellation,
  }) async => const Err(NotFound());

  @override
  Future<Result<OrderDetail>> getOrder(
    int orderId, {
    RequestCancellation? cancellation,
  }) async => Ok(detail);
}

OrderSummary _summary({
  required String statusLabel,
  required OrderPaymentState paymentState,
  required int total,
  required int itemCount,
}) => OrderSummary(
  id: 1001,
  number: '1001',
  status: 'processing',
  statusLabel: statusLabel,
  paymentState: paymentState,
  createdAt: DateTime.utc(2026, 11, 20, 15, 30),
  currency: 'COP',
  total: Money(total),
  itemCount: itemCount,
);

/// Pedido sintético de 3 líneas: el servidor no entrega envío, descuento ni
/// impuestos, así que la pantalla no debe pintar filas vacías ni ceros.
OrderDetail _threeLines() => OrderDetail(
  summary: _summary(
    statusLabel: 'En preparación',
    paymentState: OrderPaymentState.paid,
    total: 530000,
    itemCount: 4,
  ),
  subtotal: const Money(530000),
  shippingTotal: null,
  discountTotal: null,
  taxTotal: null,
  paymentMethodTitle: 'Wompi',
  items: const [
    OrderItem(
      productId: 501,
      name: 'Compresor rotativo QA 12000 BTU',
      sku: 'QA-COMP-12K',
      quantity: 1,
      total: Money(350000),
      image: null,
    ),
    OrderItem(
      productId: null,
      name: 'Capacitor universal de marcha QA',
      sku: null,
      quantity: 2,
      total: Money(100000),
      image: null,
    ),
    OrderItem(
      productId: 503,
      name: 'Contactor 3 polos 25 A',
      sku: 'QA-0005',
      quantity: 1,
      total: Money(80000),
      image: null,
    ),
  ],
);

/// `P-LARGO` (150 caracteres) con un estado que la app no tiene mapeado.
OrderDetail _longNameUnmappedStatus() => OrderDetail(
  summary: _summary(
    statusLabel: '',
    paymentState: OrderPaymentState.unknown,
    total: 350000,
    itemCount: 1,
  ),
  subtotal: const Money(350000),
  shippingTotal: null,
  discountTotal: null,
  taxTotal: null,
  paymentMethodTitle: 'Wompi',
  items: [
    OrderItem(
      productId: 501,
      name: 'A' * 150,
      sku: 'QA-COMP-12K',
      quantity: 1,
      total: const Money(350000),
      image: null,
    ),
  ],
);

List<Override> _overrides(OrderDetail detail) => testOverrides(
  extra: [
    ordersRepositoryProvider.overrideWithValue(_FixedOrdersRepository(detail)),
    screenProtectionProvider.overrideWithValue(_NoopProtection()),
  ],
);

GoRouter _router() => GoRouter(
  initialLocation: Routes.orderDetail(1001),
  routes: [
    GoRoute(
      path: '${Routes.orders}/:orderId',
      builder: (_, state) => OrderDetailScreen(
        orderId: int.parse(state.pathParameters['orderId']!),
      ),
    ),
  ],
);

Widget _scene(OrderDetail detail, {required double textScale}) => goldenScreen(
  size: Size(goldenWidth, textScale > 1 ? 1800 : 900),
  textScale: textScale,
  overrides: _overrides(detail),
  router: _router(),
);

/// Monta el detalle para las verificaciones de texto.
Future<void> _pumpDetail(
  WidgetTester tester,
  OrderDetail detail, {
  double textScale = 1,
}) async {
  tester.view
    ..physicalSize = const Size(goldenWidth, 800)
    ..devicePixelRatio = 1;
  tester.platformDispatcher.textScaleFactorTestValue = textScale;
  addTearDown(() {
    tester.view.resetPhysicalSize();
    tester.view.resetDevicePixelRatio();
    tester.platformDispatcher.clearAllTestValues();
  });
  final router = _router();
  addTearDown(router.dispose);
  await tester.pumpWidget(
    goldenScreen(
      size: const Size(goldenWidth, 800),
      textScale: textScale,
      overrides: _overrides(detail),
      router: router,
    ),
  );
  await tester.pumpAndSettle();
}

void main() {
  runCiGoldens(() {
    for (final scale in [1.0, 2.0]) {
      goldenTest(
        'TC-085 · AC-108-1/2/5 · detalle de pedido a 360 dp y texto x$scale',
        fileName: 'tc_085_order_detail_x${scale.toStringAsFixed(1)}',
        builder: () => GoldenTestGroup(
          columns: 1,
          children: [
            GoldenTestScenario(
              name: '3 líneas, subtotal, total y método de pago',
              child: _scene(_threeLines(), textScale: scale),
            ),
            GoldenTestScenario(
              name: 'P-LARGO (150 caracteres) y estado sin mapear',
              child: _scene(_longNameUnmappedStatus(), textScale: scale),
            ),
          ],
        ),
      );
    }
  });

  group('TC-085 · AC-108-1/2/5/6 · contenido del detalle', () {
    testWidgets(
      '3 líneas con nombre, cantidad y total; subtotal, total y método de '
      'pago; sin envío, descuento ni impuestos vacíos ni ceros',
      (tester) async {
        await _pumpDetail(tester, _threeLines());
        expect(tester.takeException(), isNull);
        for (final name in [
          'Compresor rotativo QA 12000 BTU',
          'Capacitor universal de marcha QA',
          'Contactor 3 polos 25 A',
        ]) {
          expect(find.text(name), findsOneWidget);
        }
        expect(find.text(r'$ 350.000'), findsWidgets);
        expect(find.text(r'$ 100.000'), findsWidgets);
        expect(find.text(r'$ 80.000'), findsWidgets);
        expect(find.text('Subtotal'), findsOneWidget);
        expect(find.text(r'$ 530.000'), findsWidgets);
        expect(find.text('Wompi'), findsOneWidget);
        // El servidor no los entrega: no se inventan filas ni ceros.
        expect(find.text('Envío'), findsNothing);
        expect(find.text('Descuento'), findsNothing);
        expect(find.text('Impuestos'), findsNothing);
        expect(find.textContaining(r'$ 0'), findsNothing);
      },
    );

    for (final scale in [1.0, 2.0]) {
      testWidgets(
        'P-LARGO y estado sin mapear a texto x$scale: ajusta sin desbordar',
        (tester) async {
          await _pumpDetail(
            tester,
            _longNameUnmappedStatus(),
            textScale: scale,
          );
          expect(tester.takeException(), isNull);
          expect(find.text('A' * 150), findsOneWidget);
          // Estado sin etiqueta del servidor ni mapa conocido: texto neutro.
          expect(find.text('En proceso'), findsOneWidget);
        },
      );
    }
  });
}
