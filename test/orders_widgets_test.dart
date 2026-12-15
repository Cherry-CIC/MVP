import 'package:cherry_mvp/core/config/app_strings.dart';
import 'package:cherry_mvp/core/utils/result.dart';
import 'package:cherry_mvp/features/orders/models/order_summary.dart';
import 'package:cherry_mvp/features/orders/order_currency_formatter.dart';
import 'package:cherry_mvp/features/orders/orders_page.dart';
import 'package:cherry_mvp/features/orders/orders_repository.dart';
import 'package:cherry_mvp/features/orders/orders_view_model.dart';
import 'package:cherry_mvp/features/orders/widgets/confirm_item_dialog.dart';
import 'package:cherry_mvp/features/orders/widgets/order_card.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:provider/provider.dart';

class _QueuedOrdersRepository implements IOrdersRepository {
  final List<Result<List<OrderSummary>>> responses;
  final Result<dynamic>? confirmationResult;
  final Result<dynamic>? disputeResult;
  String? disputeReason;
  String? disputeMessage;
  int requestCount = 0;

  _QueuedOrdersRepository(
    this.responses, {
    this.confirmationResult,
    this.disputeResult,
  });

  @override
  Future<Result<List<OrderSummary>>> fetchOrders({bool deliveryRemindersOnly = false}) async {
    requestCount++;
    return responses.removeAt(0);
  }

  @override
  Future<Result<dynamic>> confirmOrderReceived(String orderId) async {
    return confirmationResult ?? Result.failure('Not configured for this test');
  }

  @override
  Future<Result<dynamic>> submitOrderDispute(
    String orderId, {
    required String reason,
    String? message,
  }) async {
    disputeReason = reason;
    disputeMessage = message;
    return disputeResult ?? Result.failure('Not configured for this test');
  }
}

OrderSummary _order({
  String id = 'order-1',
  String productName = 'Example shirt',
  String currency = 'GBP',
  int? itemPriceMinor = 400,
  String deliveryState = 'delivered',
  String deliveryLabel = 'Delivered',
  String imageUrl = '',
  String charityLogoUrl = '',
}) {
  return OrderSummary(
    id: id,
    productId: 'product-1',
    productName: productName,
    imageUrl: imageUrl,
    size: 'M',
    charityLogoUrl: charityLogoUrl,
    itemPriceMinor: itemPriceMinor,
    totalAmountMinor: 825,
    currency: currency,
    deliveryState: deliveryState,
    deliveryLabel: deliveryLabel,
  );
}

Future<void> _pumpPage(
  WidgetTester tester, {
  required OrdersViewModel viewModel,
  VoidCallback? onBack,
}) async {
  await tester.pumpWidget(
    ChangeNotifierProvider.value(
      value: viewModel,
      child: MaterialApp(
        home: MyOrdersPage(onBack: onBack ?? () {}),
      ),
    ),
  );
  await tester.pump();
}

void main() {
  group('OrderCurrencyFormatter', () {
    test('formats GBP minor units without widget-level currency text', () {
      expect(
        OrderCurrencyFormatter.formatItemPrice(_order()),
        '£4.00',
      );
    });

    test('formats a trusted non-GBP order amount with its ISO code', () {
      expect(
        OrderCurrencyFormatter.formatItemPrice(
          _order(currency: 'EUR'),
        ),
        'EUR 4.00',
      );
    });

    test('uses an ISO code for an explicitly formatted unknown currency', () {
      expect(
        OrderCurrencyFormatter.formatMinorUnits(
          minorUnits: 400,
          currency: 'ZZZ',
        ),
        'ZZZ 4.00',
      );
    });
  });

  group('OrderStatusFormatter', () {
    test('prefers a non-empty backend delivery label', () {
      expect(
        OrderStatusFormatter.labelFor(
          _order(
            deliveryState: 'unexpected_state',
            deliveryLabel: 'Ready to collect',
          ),
        ),
        'Ready to collect',
      );
    });

    test('maps recognised states and keeps unknown states neutral', () {
      expect(
        OrderStatusFormatter.labelFor(
          _order(deliveryState: 'in_transit', deliveryLabel: ''),
        ),
        'On the way',
      );
      expect(
        OrderStatusFormatter.labelFor(
          _order(deliveryState: 'mystery', deliveryLabel: ''),
        ),
        AppStrings.myOrdersStatusUnavailable,
      );
    });
  });

  testWidgets('ConfirmItemDialog shows item details and omits a missing image', (
    tester,
  ) async {
    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: ConfirmItemDialog(order: _order(imageUrl: '')),
        ),
      ),
    );

    expect(find.text('Confirm this item'), findsOneWidget);
    expect(find.text('Example shirt'), findsOneWidget);
    expect(find.text('Have you received your item as expected?'), findsOneWidget);
    expect(find.text('Yes, all good'), findsOneWidget);
    expect(find.text('Raise dispute'), findsOneWidget);
    expect(find.byType(Image), findsNothing);
  });

  testWidgets('ConfirmItemDialog returns its selected action', (tester) async {
    ConfirmItemAction? selectedAction;

    await tester.pumpWidget(
      MaterialApp(
        home: Builder(
          builder: (context) => Scaffold(
            body: TextButton(
              onPressed: () async {
                selectedAction = await showDialog<ConfirmItemAction>(
                  context: context,
                  builder: (_) => ConfirmItemDialog(order: _order()),
                );
              },
              child: const Text('Open confirmation'),
            ),
          ),
        ),
      ),
    );

    await tester.tap(find.text('Open confirmation'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Raise dispute'));
    await tester.pumpAndSettle();

    expect(selectedAction, ConfirmItemAction.dispute);
  });

  testWidgets('order card matches the required information hierarchy', (
    tester,
  ) async {
    final semantics = tester.ensureSemantics();

    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: Padding(
            padding: const EdgeInsets.all(16),
            child: OrderCard(order: _order()),
          ),
        ),
      ),
    );

    expect(find.text('Example shirt'), findsOneWidget);
    expect(find.text('M'), findsOneWidget);
    expect(find.text('£4.00'), findsOneWidget);
    expect(find.text('Delivered'), findsOneWidget);
    expect(find.byIcon(Icons.favorite), findsNothing);
    expect(find.byIcon(Icons.volunteer_activism_outlined), findsOneWidget);
    expect(
      find.bySemanticsLabel(
        'Example shirt. Size M. £4.00. Delivered.',
      ),
      findsOneWidget,
    );
    expect(tester.takeException(), isNull);

    semantics.dispose();
  });

  testWidgets('order card uses safe fallbacks for partial enrichment', (
    tester,
  ) async {
    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: Padding(
            padding: const EdgeInsets.all(16),
            child: OrderCard(
              order: _order(
                currency: 'EUR',
                itemPriceMinor: null,
                deliveryState: 'unknown',
                deliveryLabel: '',
              ),
            ),
          ),
        ),
      ),
    );

    expect(find.text(AppStrings.myOrdersPriceUnavailable), findsOneWidget);
    expect(find.text(AppStrings.myOrdersStatusUnavailable), findsOneWidget);
    expect(find.byIcon(Icons.image_not_supported_outlined), findsOneWidget);
    expect(find.byIcon(Icons.favorite), findsNothing);
    expect(tester.takeException(), isNull);
  });

  testWidgets('order card tolerates narrow screens and 200 per cent text', (
    tester,
  ) async {
    tester.view.physicalSize = const Size(320, 700);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);

    await tester.pumpWidget(
      MaterialApp(
        home: MediaQuery(
          data: MediaQueryData.fromView(
            tester.view,
          ).copyWith(textScaler: const TextScaler.linear(2)),
          child: Scaffold(
            body: SingleChildScrollView(
              padding: const EdgeInsets.all(16),
              child: OrderCard(order: _order()),
            ),
          ),
        ),
      ),
    );

    expect(find.text('Example shirt'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });

  testWidgets('long product names can grow without overflowing the image row', (
    tester,
  ) async {
    tester.view.physicalSize = const Size(393, 852);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);

    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: Padding(
            padding: const EdgeInsets.all(16),
            child: OrderCard(
              order: _order(
                productName: 'Baggy Beige Men’s Button Shirt',
              ),
            ),
          ),
        ),
      ),
    );

    expect(find.text('Baggy Beige Men’s Button Shirt'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });

  testWidgets('My Orders loads orders and invokes its back callback', (
    tester,
  ) async {
    var wentBack = false;
    final repository = _QueuedOrdersRepository([
      Result.success([_order()]),
    ]);
    final viewModel = OrdersViewModel(repository: repository);

    await _pumpPage(
      tester,
      viewModel: viewModel,
      onBack: () => wentBack = true,
    );
    await tester.pumpAndSettle();

    expect(find.text(AppStrings.myOrdersTitle), findsOneWidget);
    expect(find.text('Example shirt'), findsOneWidget);
    expect(repository.requestCount, 1);

    await tester.tap(find.byTooltip(AppStrings.back));
    expect(wentBack, isTrue);
  });

  testWidgets('My Orders shows an empty state after a successful load', (
    tester,
  ) async {
    final viewModel = OrdersViewModel(
      repository: _QueuedOrdersRepository([
        Result.success(const []),
      ]),
    );

    await _pumpPage(tester, viewModel: viewModel);
    await tester.pumpAndSettle();

    expect(find.text(AppStrings.myOrdersEmpty), findsOneWidget);
    expect(find.byType(RefreshIndicator), findsOneWidget);
  });

  testWidgets('My Orders supports retry after an initial failure', (
    tester,
  ) async {
    final repository = _QueuedOrdersRepository([
      Result.failure('technical failure'),
      Result.success([_order()]),
    ]);
    final viewModel = OrdersViewModel(repository: repository);

    await _pumpPage(tester, viewModel: viewModel);
    await tester.pumpAndSettle();

    expect(find.text(AppStrings.myOrdersLoadFailed), findsOneWidget);
    expect(find.text(AppStrings.retry), findsOneWidget);

    await tester.tap(find.text(AppStrings.retry));
    await tester.pumpAndSettle();

    expect(find.text('Example shirt'), findsOneWidget);
    expect(repository.requestCount, 2);
  });

  testWidgets('Raise dispute opens the dispute dialog from item confirmation', (
    tester,
  ) async {
    final viewModel = OrdersViewModel(
      repository: _QueuedOrdersRepository([
        Result.success([
          _order(
            deliveryState: 'awaiting_confirmation',
            deliveryLabel: 'Awaiting your confirmation',
          ),
        ]),
      ]),
    );

    await _pumpPage(tester, viewModel: viewModel);
    await tester.pumpAndSettle();

    await tester.tap(find.text('Review & confirm'));
    await tester.pumpAndSettle();
    expect(find.text('Confirm this item'), findsOneWidget);

    await tester.tap(find.text('Raise dispute'));
    await tester.pumpAndSettle();

    expect(find.text('Raise dispute'), findsOneWidget);
    expect(find.text('Tell us what went wrong'), findsOneWidget);
  });

  testWidgets('confirmation removes an order from Awaiting confirmation', (
    tester,
  ) async {
    final viewModel = OrdersViewModel(
      repository: _QueuedOrdersRepository(
        [
          Result.success([
            _order(
              deliveryState: 'awaiting_confirmation',
              deliveryLabel: 'Awaiting your confirmation',
            ),
          ]),
        ],
        confirmationResult: Result.success({}),
      ),
    );

    await _pumpPage(tester, viewModel: viewModel);
    await tester.pumpAndSettle();
    expect(find.text(AppStrings.myOrdersAwaitingConfirmation), findsOneWidget);

    await tester.tap(find.text('Review & confirm'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Yes, all good'));
    await tester.pumpAndSettle();

    expect(find.text(AppStrings.myOrdersAwaitingConfirmation), findsNothing);
    expect(find.text(AppStrings.myOrdersOther), findsOneWidget);
    expect(find.text(AppStrings.myOrdersConfirmed), findsOneWidget);
    expect(find.text('Receipt confirmed'), findsOneWidget);
  });

  testWidgets('failed confirmation shows an error snackbar', (tester) async {
    final viewModel = OrdersViewModel(
      repository: _QueuedOrdersRepository(
        [Result.success([_order(deliveryState: 'awaiting_confirmation')])],
        confirmationResult: Result.failure('Confirmation unavailable'),
      ),
    );

    await _pumpPage(tester, viewModel: viewModel);
    await tester.pumpAndSettle();
    await tester.tap(find.text('Review & confirm'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Yes, all good'));
    await tester.pumpAndSettle();

    expect(find.text('Confirmation unavailable'), findsOneWidget);
  });

  testWidgets('submitting a dispute sends its reason and message', (tester) async {
    final repository = _QueuedOrdersRepository(
      [Result.success([_order(deliveryState: 'awaiting_confirmation')])],
      disputeResult: Result.success({}),
    );
    final viewModel = OrdersViewModel(repository: repository);

    await _pumpPage(tester, viewModel: viewModel);
    await tester.pumpAndSettle();
    await tester.tap(find.text('Review & confirm'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Raise dispute'));
    await tester.pumpAndSettle();
    await tester.enterText(find.byType(TextField), 'Wrong size received');
    await tester.tap(find.text('Submit'));
    await tester.pumpAndSettle();

    expect(repository.disputeReason, 'wrong_item');
    expect(repository.disputeMessage, 'Wrong size received');
    expect(find.text('Dispute submitted'), findsOneWidget);
    expect(find.text(AppStrings.myOrdersDisputed), findsOneWidget);
  });

  testWidgets('disposing My Orders clears cached account data', (
    tester,
  ) async {
    final viewModel = OrdersViewModel(
      repository: _QueuedOrdersRepository([
        Result.success([_order()]),
      ]),
    );

    await _pumpPage(tester, viewModel: viewModel);
    await tester.pumpAndSettle();
    expect(viewModel.orders, isNotEmpty);

    await tester.pumpWidget(const MaterialApp(home: SizedBox()));

    expect(viewModel.orders, isEmpty);
  });
}
