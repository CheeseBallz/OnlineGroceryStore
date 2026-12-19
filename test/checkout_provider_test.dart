import 'package:flutter_test/flutter_test.dart';
import 'package:onlinegrocerystore/config/app_config.dart';
import 'package:onlinegrocerystore/models/order.dart';
import 'package:onlinegrocerystore/providers/cart_provider.dart';
import 'package:onlinegrocerystore/providers/checkout_provider.dart';
import 'package:onlinegrocerystore/services/order_service.dart';
import 'package:onlinegrocerystore/services/pricing_service.dart';

import 'fixtures/products.dart';

void main() {
  late FakeOrderService orderService;
  late CheckoutProvider checkout;
  late CartProvider cart;

  const apple = testApple;

  setUp(() {
    orderService = FakeOrderService();
    checkout = CheckoutProvider(
      orderService: orderService,
      pricingService: PricingService(),
    );
    checkout.setCurrentUser('user-1');
    cart = CartProvider(PricingService());
  });

  tearDown(() {
    checkout.dispose();
    cart.dispose();
  });

  void fillValidCheckout() {
    checkout.setCustomer(name: 'Test Customer', phone: '03001234567');
    checkout.setDeliveryLocation(
      lat: 33.71,
      lng: 73.02,
      address: 'House 1, Street 2',
      distanceKm: 7.5,
    );
    checkout.setAddresses(
      delivery: 'House 1, Street 2',
      billing: 'Office 3, Street 4',
    );
    checkout.setPaymentMethod('card');
  }

  test(
    'builds and saves one pending order with calculated fee and TRK id',
    () async {
      cart.addItem(apple, 1.5);
      fillValidCheckout();

      final order = await checkout.placeOrder(cart.items);

      expect(order, isNotNull);
      expect(orderService.calls, 1);

      final saved = orderService.lastOrder!;
      expect(saved.uid, 'user-1');
      expect(saved.status, OrderStatuses.pending);
      expect(saved.paymentMethod, 'card');
      expect(saved.paymentStatus, PaymentStatuses.simulatedPaid);
      expect(saved.effectivePaymentStatus, PaymentStatuses.simulatedPaid);
      expect(saved.subtotal, 300.0);
      expect(saved.deliveryFee, 200.0);
      expect(saved.total, 500.0);
      expect(saved.distanceKm, 7.5);
      expect(saved.deliveryAddress, 'House 1, Street 2');
      expect(saved.billingAddress, 'Office 3, Street 4');
      expect(saved.customerName, 'Test Customer');
      expect(saved.customerPhone, '03001234567');
      expect(saved.deliveryLat, 33.71);
      expect(saved.deliveryLng, 73.02);
      expect(saved.totalWeightKg, 1.5);
      expect(saved.lineCount, 1);
      expect(saved.trackingId, matches(RegExp(r'^TRK\d{12}$')));
      expect(saved.items, hasLength(1));
      expect(saved.items.single.name, 'apple');
      expect(saved.items.single.lineTotal, 300.0);
      expect(checkout.isPlacingOrder, isFalse);
      expect(checkout.errorMessage, isNull);
    },
  );

  test('same-as-delivery copies the delivery address into billing', () async {
    cart.addItem(apple, 1);
    checkout.setCustomer(name: 'Test Customer', phone: '03001234567');
    checkout.setDeliveryLocation(
      lat: 33.71,
      lng: 73.02,
      address: 'House 1, Street 2',
      distanceKm: 2,
    );
    checkout.setAddresses(delivery: 'House 1, Street 2', billing: '');
    checkout.setSameAsDelivery(true);
    checkout.setPaymentMethod('cod');

    final order = await checkout.placeOrder(cart.items);

    expect(order, isNotNull);
    expect(orderService.lastOrder!.billingAddress, 'House 1, Street 2');
    expect(orderService.lastOrder!.paymentStatus, PaymentStatuses.pending);
    expect(orderService.lastOrder!.deliveryFee, 100.0);
    expect(orderService.lastOrder!.total, 300.0);
  });

  test(
    'location outside the delivery radius is rejected before writing an order',
    () async {
      cart.addItem(apple, 1);
      fillValidCheckout();
      checkout.setDistance(AppConfig.maxDeliveryRadiusKm + 0.1);

      final order = await checkout.placeOrder(cart.items);

      expect(order, isNull);
      expect(checkout.errorMessage, contains('20 km delivery area'));
      expect(orderService.calls, 0);
      expect(orderService.lastOrder, isNull);
      expect(checkout.isPlacingOrder, isFalse);
    },
  );

  test('failed placement reuses the same tracking ID on retry', () async {
    orderService.failuresRemaining = 1;
    cart.addItem(apple, 1);
    fillValidCheckout();

    final first = await checkout.placeOrder(cart.items);
    expect(first, isNull);
    expect(checkout.errorMessage, isNotNull);
    expect(orderService.calls, 1);
    expect(orderService.lastOrder, isNull);

    final second = await checkout.placeOrder(cart.items);
    expect(second, isNotNull);
    expect(checkout.errorMessage, isNull);
    expect(orderService.calls, 2);
    expect(orderService.attemptedOrders, hasLength(2));

    final firstTrackingId = orderService.attemptedOrders[0].trackingId;
    expect(firstTrackingId, matches(RegExp(r'^TRK\d{12}$')));
    expect(orderService.attemptedOrders[1].trackingId, firstTrackingId);
    expect(second!.trackingId, firstTrackingId);
    expect(orderService.lastOrder!.trackingId, firstTrackingId);
  });

  test(
    'failure returns null, records a friendly error and keeps the cart',
    () async {
      orderService.shouldFail = true;
      cart.addItem(apple, 1);
      fillValidCheckout();

      final order = await checkout.placeOrder(cart.items);

      expect(order, isNull);
      expect(checkout.errorMessage, contains('Could not place'));
      expect(checkout.isPlacingOrder, isFalse);
      expect(cart.items, hasLength(1));
      expect(orderService.calls, 1);
    },
  );

  test(
    'missing payment method is rejected before calling the service',
    () async {
      cart.addItem(apple, 1);
      checkout.setCustomer(name: 'Test Customer', phone: '03001234567');
      checkout.setDeliveryLocation(
        lat: 33.71,
        lng: 73.02,
        address: 'House 1, Street 2',
        distanceKm: 2,
      );
      checkout.setAddresses(
        delivery: 'House 1, Street 2',
        billing: 'House 1, Street 2',
      );

      final order = await checkout.placeOrder(cart.items);

      expect(order, isNull);
      expect(checkout.errorMessage, contains('payment method'));
      expect(orderService.calls, 0);
    },
  );

  test(
    'missing phone or map pin is rejected before calling the service',
    () async {
      cart.addItem(apple, 1);
      checkout.setCustomer(name: 'Test Customer', phone: '');
      checkout.setAddresses(
        delivery: 'House 1, Street 2',
        billing: 'House 1, Street 2',
      );
      checkout.setDistance(2);
      checkout.setPaymentMethod('cod');

      final order = await checkout.placeOrder(cart.items);

      expect(order, isNull);
      expect(checkout.errorMessage, contains('phone number'));
      expect(orderService.calls, 0);
    },
  );
}

class FakeOrderService extends OrderService {
  Order? lastOrder;
  int calls = 0;
  bool shouldFail = false;
  int failuresRemaining = 0;
  final List<Order> attemptedOrders = [];

  @override
  Future<void> placeOrder({
    required Order order,
    Duration timeout = const Duration(seconds: 15),
  }) async {
    calls++;
    attemptedOrders.add(order);
    if (shouldFail || failuresRemaining > 0) {
      if (failuresRemaining > 0) {
        failuresRemaining--;
      }
      throw const OrderFailure('Could not place your order. Try again.');
    }
    lastOrder = order;
  }
}
