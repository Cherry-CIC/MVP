import 'package:cherry_mvp/core/utils/result.dart';
import 'package:cherry_mvp/features/orders/models/order_summary.dart';
import 'package:cherry_mvp/features/orders/orders_repository.dart';
import 'package:cherry_mvp/features/orders/orders_view_model.dart';
import 'package:cherry_mvp/features/orders/widgets/delivery_reminder_dialog.dart';
import 'package:cherry_mvp/features/orders/widgets/delivery_reminder_host.dart';
import 'package:cherry_mvp/features/orders/widgets/delivery_timer_bubble.dart';
import 'package:cherry_mvp/features/orders/widgets/order_status_timeline.dart';
import 'package:cherry_mvp/features/orders/widgets/ready_to_collect_dialog.dart';
import 'package:flutter/material.dart';
import 'package:flutter/semantics.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:provider/provider.dart';
import 'package:shared_preferences/shared_preferences.dart';

class _Repository extends Fake implements IOrdersRepository {
  List<OrderSummary> orders = [];
  String? confirmed;
  String? disputed;

  @override
  Future<Result<List<OrderSummary>>> fetchOrders({bool deliveryRemindersOnly = false}) async {
    expect(deliveryRemindersOnly, isTrue);
    return Result.success(orders);
  }

  @override
  Future<Result<dynamic>> confirmOrderReceived(String orderId) async {
    confirmed = orderId;
    return Result.success(null);
  }

  @override
  Future<Result<dynamic>> submitOrderDispute(String orderId, {required String reason, String? message}) async {
    disputed = orderId;
    return Result.success(null);
  }
}

OrderSummary order(String id, {int? hours = 12, String state = 'awaiting_confirmation'}) =>
    OrderSummary.tryFromOrderJson({
      'id': id,
      'productName': 'Item ${id.toUpperCase()}',
      'deliveryState': state,
      if (hours != null)
        'shipment': {
          'id': 'shipment-$id',
          'status': 'delivered',
          'deliveredAt': DateTime.now().toUtc().add(Duration(hours: hours - 48)).toIso8601String(),
        },
    })!.copyWith(size: 'L');

Future<void> _open(WidgetTester tester, _Repository repo, {String userId = 'buyer'}) async {
  tester.binding.handleAppLifecycleStateChanged(AppLifecycleState.resumed);
  await tester.pumpWidget(
    MultiProvider(
      providers: [
        Provider<IOrdersRepository>.value(value: repo),
        ChangeNotifierProvider(create: (_) => OrdersViewModel(repository: repo)),
      ],
      child: MaterialApp(
        home: DeliveryReminderHost(
          key: ValueKey(userId),
          userId: userId,
          builder: (_, timer) => Scaffold(body: const Text('Home'), floatingActionButton: timer),
        ),
      ),
    ),
  );
  await tester.pumpAndSettle();
}

void background(WidgetTester tester) {
  tester.binding.handleAppLifecycleStateChanged(AppLifecycleState.paused);
}

Future<void> resume(WidgetTester tester) async {
  tester.binding.handleAppLifecycleStateChanged(AppLifecycleState.resumed);
  await tester.pumpAndSettle();
}

Finder get timerBubble => find.byKey(const ValueKey('delivery-timer-bubble'));

Future<void> dismissReminder(WidgetTester tester) async {
  await tester.tapAt(const Offset(10, 10));
  await tester.pumpAndSettle();
  expect(find.byType(DeliveryReminderDialog), findsNothing);
}

Future<void> reopenReminder(WidgetTester tester) async {
  await tester.tap(timerBubble);
  await tester.pumpAndSettle();
  expect(find.byType(DeliveryReminderDialog), findsOneWidget);
}

void main() {
  setUp(() => SharedPreferences.setMockInitialValues({}));

  testWidgets('orders without shipment.deliveredAt never start a timer and delivered orders do', (tester) async {
    final missingDeliveredAt = OrderSummary.tryFromOrderJson({
      'id': 'a',
      'productName': 'Item A',
      'deliveryState': 'shipped',
      'shipment': {
        'id': 's-a',
        'status': 'en_route',
      },
    })!;
    final repo = _Repository()..orders = [missingDeliveredAt];
    await _open(tester, repo);
    expect(find.byType(DeliveryReminderDialog), findsNothing);
    expect(timerBubble, findsNothing);

    background(tester);
    repo.orders = [missingDeliveredAt.copyWith(deliveryState: 'awaiting_confirmation')];
    await resume(tester);
    expect(find.byType(DeliveryReminderDialog), findsNothing);
    expect(timerBubble, findsNothing);

    background(tester);
    repo.orders = [order('a', hours: 48)];
    await resume(tester);
    expect(find.text('Your item has been delivered'), findsOneWidget);
    expect(find.text('The 48 hours started when your parcel was delivered.'), findsOneWidget);
    await dismissReminder(tester);
    expect(timerBubble, findsOneWidget);
    await reopenReminder(tester);
    expect(find.text('Item A'), findsOneWidget);
  });

  testWidgets('cold start uses earliest active deadline and outside dismissal survives reopening', (tester) async {
    final first = order('first');
    final repo = _Repository()
      ..orders = [
        order('old', hours: -1),
        order('unknown', hours: null),
        order('confirmed', state: 'confirmed'),
        order('disputed', state: 'disputed'),
        order('later', hours: 24),
        first,
      ];
    await _open(tester, repo);
    expect(find.text('Item FIRST'), findsOneWidget);
    final countdown = tester.widget<Text>(
      find.byWidgetPredicate(
        (widget) => widget is Text && widget.textSpan?.toPlainText().contains('left to check') == true,
      ),
    );
    expect(countdown.textSpan!.toPlainText(includeSemanticsLabels: false), matches(RegExp(r'^(12:00:00|11:59:\d{2})')));
    await dismissReminder(tester);
    expect(timerBubble, findsOneWidget);
    expect(repo.confirmed, isNull);
    await reopenReminder(tester);
    final reopened = tester.widget<DeliveryReminderDialog>(find.byType(DeliveryReminderDialog));
    expect(reopened.order.id, first.id);
    expect(reopened.order.confirmationDeadline, first.confirmationDeadline);
    await dismissReminder(tester);

    repo.orders = [first];
    await tester.pumpWidget(const SizedBox.shrink());
    await _open(tester, repo);
    expect(find.text('Your item has been delivered'), findsNothing);
    expect(timerBubble, findsOneWidget);
    await reopenReminder(tester);
    expect(find.text('Item FIRST'), findsOneWidget);
    await dismissReminder(tester);

    await _open(tester, repo, userId: 'another-buyer');
    expect(find.text('Your item has been delivered'), findsOneWidget);
  });

  testWidgets('delivery while away appears on resume and View item requires explicit confirmation', (tester) async {
    final repo = _Repository();
    await _open(tester, repo);
    expect(find.text('Your item has been delivered'), findsNothing);
    background(tester);
    repo.orders = [order('delivered')];
    await resume(tester);
    await tester.tap(find.text('View item'));
    await tester.pumpAndSettle();
    expect(repo.confirmed, isNull);
    expect(find.text('Item DELIVERED'), findsOneWidget);
    await tester.tap(find.text('Yes, all good'));
    await tester.pumpAndSettle();
    expect(repo.confirmed, 'delivered');
    expect(timerBubble, findsNothing);
  });

  testWidgets('a reminder open in the background is revalidated when the buyer returns', (tester) async {
    final repo = _Repository()..orders = [order('a')];
    await _open(tester, repo);
    expect(find.text('Your item has been delivered'), findsOneWidget);
    background(tester);
    repo.orders = [order('a', hours: -1)];
    await resume(tester);
    expect(find.text('Your item has been delivered'), findsNothing);
  });

  testWidgets('cancelling the receipt action keeps the timer available', (tester) async {
    final repo = _Repository()..orders = [order('a')];
    await _open(tester, repo);
    await dismissReminder(tester);
    await reopenReminder(tester);
    await tester.tap(find.text('View item'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Cancel'));
    await tester.pumpAndSettle();
    expect(repo.confirmed, isNull);
    await reopenReminder(tester);
    expect(find.text('Item A'), findsOneWidget);
  });

  testWidgets('on resume a dismissed timer follows the earliest remaining eligible order', (tester) async {
    SharedPreferences.setMockInitialValues({
      'deliveryReminder.buyer': ['first', 'next'],
    });
    final next = order('next', hours: 24);
    final repo = _Repository()..orders = [next, order('first')];
    await _open(tester, repo);
    await reopenReminder(tester);
    expect(find.text('Item FIRST'), findsOneWidget);
    await dismissReminder(tester);

    background(tester);
    repo.orders = [next, order('first', hours: -1)];
    await resume(tester);
    await reopenReminder(tester);
    expect(find.text('Item NEXT'), findsOneWidget);
    await dismissReminder(tester);

    background(tester);
    repo.orders = [order('next', state: 'confirmed')];
    await resume(tester);
    expect(timerBubble, findsNothing);
    expect(find.byType(DeliveryReminderDialog), findsNothing);
  });

  testWidgets('corner timer ticks down, exposes a tap action at large text sizes and expires once', (tester) async {
    tester.view.physicalSize = const Size(320, 640);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    tester.platformDispatcher.textScaleFactorTestValue = 2;
    addTearDown(tester.platformDispatcher.clearTextScaleFactorTestValue);

    var now = DateTime.utc(2026, 11, 1, 12);
    final deadline = now.add(const Duration(seconds: 3));
    var expires = 0;
    var taps = 0;
    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          floatingActionButton: DeliveryTimerBubble(
            deadline: deadline,
            now: () => now,
            onTap: () => taps++,
            onExpired: () => expires++,
          ),
        ),
      ),
    );
    expect(find.text('00:00:03'), findsOneWidget);
    expect(
      find.semantics.byPredicate((node) {
        final data = node.getSemanticsData();
        return data.label.contains('left to confirm') && data.hasAction(SemanticsAction.tap);
      }),
      findsOne,
    );
    expect(tester.getSize(find.byType(DeliveryTimerBubble)).height, greaterThanOrEqualTo(48));

    now = now.add(const Duration(seconds: 1));
    await tester.pump(const Duration(seconds: 1));
    expect(find.text('00:00:02'), findsOneWidget);
    await tester.tap(find.text('00:00:02'));
    expect(taps, 1);
    now = deadline;
    await tester.tap(find.text('00:00:02'));
    expect(taps, 1);
    await tester.pump(const Duration(seconds: 2));
    expect(find.text('left to confirm'), findsNothing);
    await tester.pump(const Duration(seconds: 5));
    expect(expires, 1);
    expect(tester.takeException(), isNull);
  });

  testWidgets('problem action opens the dispute form for the displayed order', (tester) async {
    final semantics = tester.ensureSemantics();
    final repo = _Repository()..orders = [order('a')];
    await _open(tester, repo);
    expect(find.bySemanticsLabel('View item'), findsOneWidget);
    expect(find.bySemanticsLabel('Something’s not right'), findsOneWidget);
    expect(find.bySemanticsLabel(RegExp(r'^\d+ hours')), findsOneWidget);
    await tester.tap(find.text('Something’s not right'));
    await tester.pumpAndSettle();
    expect(find.text('Raise dispute'), findsOneWidget);
    await tester.tap(find.text('Submit'));
    await tester.pumpAndSettle();
    expect(repo.disputed, 'a');
    expect(timerBubble, findsNothing);
    expect(repo.confirmed, isNull);
    semantics.dispose();
  });

  testWidgets('calculates 48-hour confirmation deadline from shipment.deliveredAt', (tester) async {
    final deliveredAt = DateTime.now().toUtc().subtract(const Duration(hours: 2));
    final deliveredOrder = OrderSummary.tryFromOrderJson({
      'id': 'd1',
      'productName': 'Boots',
      'deliveryState': 'awaiting_confirmation',
      'shipment': {
        'id': 's1',
        'status': 'delivered',
        'deliveredAt': deliveredAt.toIso8601String(),
      },
    })!;

    expect(deliveredOrder.deliveredAt, deliveredAt);
    expect(deliveredOrder.confirmationDeadline, deliveredAt.add(const Duration(hours: 48)));

    final repo = _Repository()..orders = [deliveredOrder];
    await _open(tester, repo);
    expect(find.byType(DeliveryReminderDialog), findsOneWidget);
    expect(find.text('Your item has been delivered'), findsOneWidget);
    expect(find.text('The 48 hours started when your parcel was delivered.'), findsOneWidget);

    await dismissReminder(tester);
    expect(timerBubble, findsOneWidget);

    final expiredDelivered = OrderSummary.tryFromOrderJson({
      'id': 'd2',
      'productName': 'Hat',
      'deliveryState': 'awaiting_confirmation',
      'shipment': {
        'id': 's2',
        'status': 'delivered',
        'deliveredAt': DateTime.now().toUtc().subtract(const Duration(hours: 49)).toIso8601String(),
      },
    })!;
    expect(expiredDelivered.canShowDeliveryReminder(DateTime.now().toUtc()), isFalse);
  });

  testWidgets('shows 72h Ready to collect reminder, pins Home timer, and hands over to 48h confirmation after pickup', (
    tester,
  ) async {
    var now = DateTime.utc(2026, 11, 10, 12);
    final collectionDeadline = now.add(const Duration(hours: 72));
    final arrival = now;
    final collectionOrder = OrderSummary.tryFromOrderJson({
      'id': 'c1',
      'productName': 'InPost Jacket',
      'deliveryState': 'awaiting_collection',
      'deliveryLabel': 'Ready to collect',
      'shipment': {
        'id': 'sc1',
        'status': 'delivered',
        'deliveredAt': arrival.toIso8601String(),
        'pickupStatus': 'awaiting_collection',
        'collectionDeadlineAt': collectionDeadline.toIso8601String(),
        'trackingUrl': 'https://track.example/c1',
        'pickupPoint': {
          'name': 'InPost Locker Kings Cross',
          'addressLine1': '10 Euston Road',
          'city': 'London',
          'postalCode': 'N1C 4QP',
          'country': 'GB',
        },
      },
    })!;

    final repo = _Repository()..orders = [collectionOrder];
    final openedLinks = <Uri>[];

    tester.binding.handleAppLifecycleStateChanged(AppLifecycleState.resumed);
    await tester.pumpWidget(
      MultiProvider(
        providers: [
          Provider<IOrdersRepository>.value(value: repo),
          ChangeNotifierProvider(create: (_) => OrdersViewModel(repository: repo)),
        ],
        child: MaterialApp(
          theme: ThemeData(platform: TargetPlatform.iOS),
          home: DeliveryReminderHost(
            key: const ValueKey('buyer-collection'),
            userId: 'buyer-collection',
            now: () => now,
            openLink: (uri) async {
              openedLinks.add(uri);
              return true;
            },
            builder: (_, timer) => Scaffold(body: const Text('Home'), floatingActionButton: timer),
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();

    expect(find.byType(ReadyToCollectDialog), findsOneWidget);
    expect(find.text('Ready to collect'), findsOneWidget);
    expect(find.text('Time left: 72:00:00', findRichText: true), findsOneWidget);

    // Tapping Open map launches the platform's preferred map URI (Apple Maps on iOS) and pins the Home pill.
    await tester.tap(find.text('Open map'));
    await tester.pumpAndSettle();
    expect(openedLinks, hasLength(1));
    expect(openedLinks.single.host, 'maps.apple.com');
    expect(openedLinks.single.queryParameters['q'], contains('InPost Locker Kings Cross'));
    expect(timerBubble, findsOneWidget);
    expect(find.text('left to collect'), findsOneWidget);

    // Tapping the Home timer reopens the collection dialog with elapsed time preserved.
    now = now.add(const Duration(hours: 4));
    await tester.tap(timerBubble);
    await tester.pumpAndSettle();
    expect(find.byType(ReadyToCollectDialog), findsOneWidget);
    expect(find.text('Time left: 68:00:00', findRichText: true), findsOneWidget);
    await tester.tap(find.text('Not yet'));
    await tester.pumpAndSettle();
    expect(find.text('left to collect'), findsOneWidget);

    // Once collected, dismissing the 72h pickup reminder does NOT suppress the 48h confirmation reminder.
    background(tester);
    final collectedAt = now.add(const Duration(hours: 1));
    now = collectedAt;
    repo.orders = [
      OrderSummary.tryFromOrderJson({
        'id': 'c1',
        'productName': 'InPost Jacket',
        'deliveryState': 'awaiting_confirmation',
        'deliveryLabel': 'Awaiting your confirmation',
        'shipment': {
          'id': 'sc1',
          'status': 'delivered',
          'pickupStatus': 'collected',
          'collectionDeadlineAt': collectionDeadline.toIso8601String(),
          'collectedAt': collectedAt.toIso8601String(),
          'deliveredAt': arrival.toIso8601String(),
        },
      })!,
    ];
    await resume(tester);
    expect(find.byType(DeliveryReminderDialog), findsOneWidget);
    expect(find.text('The 48 hours started when you collected your parcel.'), findsOneWidget);
    final countdown = tester.widget<Text>(
      find.byWidgetPredicate((widget) => widget is Text && widget.textSpan?.toPlainText().contains('left to check') == true),
    );
    expect(countdown.textSpan!.toPlainText(includeSemanticsLabels: false), startsWith('48:00:00'));
    await dismissReminder(tester);
    expect(find.text('left to confirm'), findsOneWidget);
  });

  testWidgets('Android Open map prefers geo: intent and falls back to Google Maps web if unavailable', (tester) async {
    final now = DateTime.utc(2026, 11, 10, 12);
    final collectionOrder = OrderSummary.tryFromOrderJson({
      'id': 'c2',
      'productName': 'InPost Jumper',
      'deliveryState': 'awaiting_collection',
      'shipment': {
        'id': 'sc2',
        'status': 'en_route',
        'pickupStatus': 'awaiting_collection',
        'collectionDeadlineAt': now.add(const Duration(hours: 72)).toIso8601String(),
        'pickupPoint': {
          'name': 'Locker B',
          'addressLine1': '10 High Street',
          'city': 'London',
          'postalCode': 'SW1A 1AA',
          'country': 'GB',
        },
      },
    })!;
    final repo = _Repository()..orders = [collectionOrder];
    final attempted = <Uri>[];

    tester.binding.handleAppLifecycleStateChanged(AppLifecycleState.resumed);
    await tester.pumpWidget(
      MultiProvider(
        providers: [
          Provider<IOrdersRepository>.value(value: repo),
          ChangeNotifierProvider(create: (_) => OrdersViewModel(repository: repo)),
        ],
        child: MaterialApp(
          theme: ThemeData(platform: TargetPlatform.android),
          home: DeliveryReminderHost(
            userId: 'buyer-android',
            now: () => now,
            openLink: (uri) async {
              attempted.add(uri);
              // Simulate geo: handler absent so web fallback succeeds.
              return uri.scheme == 'https';
            },
            builder: (_, timer) => Scaffold(body: const Text('Home'), floatingActionButton: timer),
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();

    await tester.tap(find.text('Open map'));
    await tester.pumpAndSettle();

    expect(attempted, hasLength(2));
    expect(attempted.first.scheme, 'geo');
    expect(attempted.first.queryParameters['q'], 'Locker B, 10 High Street, London, SW1A 1AA, GB');
    expect(attempted.last.host, 'www.google.com');
    expect(find.text('Could not open this link. Please try again.'), findsNothing);
  });

  testWidgets('collection dialog crossing expiry while open records expired dismissal and does not reappear', (
    tester,
  ) async {
    var now = DateTime.utc(2026, 11, 10, 12);
    final deadline = now.add(const Duration(seconds: 1));
    final collectionOrder = OrderSummary.tryFromOrderJson({
      'id': 'c-expire',
      'productName': 'InPost Scarf',
      'deliveryState': 'awaiting_collection',
      'shipment': {
        'id': 'sc-expire',
        'status': 'en_route',
        'pickupStatus': 'awaiting_collection',
        'collectionDeadlineAt': deadline.toIso8601String(),
      },
    })!;
    final repo = _Repository()..orders = [collectionOrder];

    tester.binding.handleAppLifecycleStateChanged(AppLifecycleState.resumed);
    await tester.pumpWidget(
      MultiProvider(
        providers: [
          Provider<IOrdersRepository>.value(value: repo),
          ChangeNotifierProvider(create: (_) => OrdersViewModel(repository: repo)),
        ],
        child: MaterialApp(
          home: DeliveryReminderHost(
            userId: 'buyer-crossing-expiry',
            now: () => now,
            builder: (_, timer) => Scaffold(body: const Text('Home'), floatingActionButton: timer),
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();

    expect(find.text('Ready to collect'), findsOneWidget);

    // Cross expiry while the modal remains open.
    now = deadline;
    await tester.pump(const Duration(seconds: 1));
    expect(find.text('Collection window ended'), findsOneWidget);

    await tester.tap(find.text('I understand'));
    await tester.pumpAndSettle();
    expect(find.byType(ReadyToCollectDialog), findsNothing);
    expect(timerBubble, findsNothing);

    // Refreshing on resume must not show the acknowledged expired dialog again.
    background(tester);
    await resume(tester);
    expect(find.byType(ReadyToCollectDialog), findsNothing);
    expect(timerBubble, findsNothing);
  });

  testWidgets('OrderStatusTimeline shows locker readiness only after arrival', (tester) async {
    final order = OrderSummary.tryFromOrderJson({'id': 'locker', 'deliveryState': 'out_for_delivery'})!
        .copyWith(collectionLocationQuery: 'Test locker, London');

    await tester.pumpWidget(MaterialApp(home: Scaffold(body: OrderStatusTimeline(order: order))));
    expect(find.text('Out for delivery'), findsOneWidget);
    expect(find.text('Ready to collect'), findsNothing);

    final ready = order.copyWith(deliveryState: 'awaiting_collection');
    await tester.pumpWidget(MaterialApp(home: Scaffold(body: OrderStatusTimeline(order: ready))));
    expect(find.text('Ready to collect'), findsOneWidget);
  });

  testWidgets('OrderStatusTimeline excludes terminal orders from pickup collection prompt', (tester) async {
    final activePickup = OrderSummary.tryFromOrderJson({
      'id': 't1',
      'productName': 'Coat',
      'deliveryState': 'awaiting_collection',
      'deliveryLabel': 'Ready to collect',
      'shipment': {
        'id': 'st1',
        'status': 'en_route',
        'pickupStatus': 'awaiting_collection',
        'collectionDeadlineAt': '2026-12-11T15:00:00.000Z',
      },
    })!;

    await tester.pumpWidget(MaterialApp(home: Scaffold(body: OrderStatusTimeline(order: activePickup))));
    expect(
      find.text('Your parcel is waiting at the pickup point. Please collect it before the window ends.'),
      findsOneWidget,
    );

    final terminalPickup = activePickup.copyWith(deliveryState: 'failed', deliveryLabel: 'Delivery issue');
    await tester.pumpWidget(MaterialApp(home: Scaffold(body: OrderStatusTimeline(order: terminalPickup))));
    expect(find.text('This order needs attention.'), findsOneWidget);
    expect(
      find.text('Your parcel is waiting at the pickup point. Please collect it before the window ends.'),
      findsNothing,
    );
  });
}
