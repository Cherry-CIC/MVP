import 'package:cherry_mvp/core/config/app_theme.dart';
import 'package:cherry_mvp/core/utils/result.dart';
import 'package:cherry_mvp/core/widgets/empty_state_card.dart';
import 'package:cherry_mvp/features/notifications/models/notification_item.dart';
import 'package:cherry_mvp/features/notifications/notifications_page.dart';
import 'package:cherry_mvp/features/notifications/notifications_repository.dart';
import 'package:cherry_mvp/features/notifications/notifications_view_model.dart';
import 'package:flutter/material.dart';
import 'package:flutter_svg/flutter_svg.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:provider/provider.dart';

class _Repository extends Fake implements INotificationsRepository {
  final List<NotificationItem> items;

  _Repository(this.items);

  @override
  Future<Result<NotificationPageResult>> fetchNotifications({String? cursor}) async {
    return Result.success(NotificationPageResult(notifications: items, nextCursor: null, hasMore: false));
  }

  @override
  Future<Result<int>> fetchUnreadCount() async => Result.success(0);
}

void main() {
  Future<void> showInbox(
    WidgetTester tester,
    Brightness brightness, {
    List<NotificationItem> items = const [],
  }) async {
    await tester.pumpWidget(
      MaterialApp(
        theme: buildTheme(brightness),
        home: ChangeNotifierProvider(
          create: (_) => NotificationsViewModel(repository: _Repository(items)),
          child: const NotificationsPage(),
        ),
      ),
    );
    await tester.pumpAndSettle();
  }

  testWidgets('dark mode shows the illustrated empty inbox without the pale background', (tester) async {
    await showInbox(tester, Brightness.dark);

    expect(find.byType(EmptyStateCard), findsNothing);
    expect(find.byType(SvgPicture), findsOneWidget);
    expect(find.text('No notifications yet 😭🎻'), findsOneWidget);
    expect(find.text('Order and delivery updates\nwill appear here.'), findsOneWidget);
  });

  testWidgets('light mode keeps the original empty inbox', (tester) async {
    await showInbox(tester, Brightness.light);

    expect(find.byType(EmptyStateCard), findsOneWidget);
    expect(find.text('No notifications yet.'), findsOneWidget);
    expect(find.byType(SvgPicture), findsNothing);
  });

  testWidgets('dark mode shows existing notifications instead of the illustration', (tester) async {
    await showInbox(
      tester,
      Brightness.dark,
      items: [
        NotificationItem.fromJson({'id': '1', 'title': 'Order update'}),
      ],
    );

    expect(find.text('Order update'), findsOneWidget);
    expect(find.byType(SvgPicture), findsNothing);
    expect(find.text('No notifications yet 😭🎻'), findsNothing);
  });
}
