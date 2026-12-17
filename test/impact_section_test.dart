import 'dart:async';
import 'dart:ui' as ui;

import 'package:flutter/foundation.dart';

import 'package:cherry_mvp/core/config/app_strings.dart';
import 'package:cherry_mvp/core/config/app_theme.dart';
import 'package:cherry_mvp/core/router/nav_provider.dart';
import 'package:cherry_mvp/core/theme/theme_notifier.dart';
import 'package:cherry_mvp/core/utils/result.dart';
import 'package:cherry_mvp/features/auth/auth_view_model.dart';
import 'package:cherry_mvp/features/charity_page/charity_model.dart';
import 'package:cherry_mvp/features/charity_page/charity_repository.dart';
import 'package:cherry_mvp/features/charity_page/charity_viewmodel.dart';
import 'package:cherry_mvp/features/impact/charity_brand_colour.dart';
import 'package:cherry_mvp/features/impact/impact_repository.dart';
import 'package:cherry_mvp/features/impact/impact_view_model.dart';
import 'package:cherry_mvp/features/impact/models/impact_summary.dart';
import 'package:cherry_mvp/features/impact/widgets/impact_section.dart';
import 'package:cherry_mvp/features/login/login_repository.dart';
import 'package:cherry_mvp/features/orders/models/order_summary.dart';
import 'package:cherry_mvp/features/orders/orders_repository.dart';
import 'package:cherry_mvp/features/orders/orders_view_model.dart';
import 'package:cherry_mvp/features/profile/profile_listings_repository.dart';
import 'package:cherry_mvp/features/profile/profile_listings_view_model.dart';
import 'package:cherry_mvp/features/profile/profile_page.dart';
import 'package:cherry_mvp/features/profile/public_user_profile.dart';
import 'package:cherry_mvp/features/profile/public_user_profile_repository.dart';
import 'package:cherry_mvp/features/profile/widgets/donation_impact_tracker.dart';
import 'package:cherry_mvp/features/settings/settings_page.dart';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:fl_chart/fl_chart.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mockito/mockito.dart';
import 'package:provider/provider.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'support/public_profile_fixtures.dart';
import 'support/unexpected_api_service.dart';

class _FakeImpactRepository implements IImpactRepository {
  final Future<Result<ImpactSummary>> Function() _respond;
  final Future<Result<ImpactSummary>> Function(String userId)? respondUser;
  final Future<Result<bool>> Function(bool visible)? respondVisibility;
  int calls = 0;
  final List<String> userCalls = [];

  _FakeImpactRepository(
    this._respond, {
    this.respondUser,
    this.respondVisibility,
  });

  @override
  Future<Result<ImpactSummary>> fetchMyImpact() {
    calls++;
    return _respond();
  }

  @override
  Future<Result<ImpactSummary>> fetchUserImpact(String userId) {
    userCalls.add(userId);
    if (respondUser != null) {
      return respondUser!(userId);
    }
    return _respond();
  }

  @override
  Future<Result<bool>> updateMyImpactVisibility({
    required bool visibleOnProfile,
  }) {
    if (respondVisibility != null) {
      return respondVisibility!(visibleOnProfile);
    }
    return Future.value(Result.success(visibleOnProfile));
  }
}

class _FakeOrdersRepository implements IOrdersRepository {
  @override
  Future<Result<List<OrderSummary>>> fetchOrders({
    bool deliveryRemindersOnly = false,
  }) async => Result.success(const []);

  @override
  Future<Result<dynamic>> confirmOrderReceived(String orderId) async =>
      Result.success({'success': true});

  @override
  Future<Result<dynamic>> submitOrderDispute(
    String orderId, {
    required String reason,
    String? message,
  }) async => Result.success({'success': true});
}

class _FakeCharityRepository implements ICharityRepository {
  final List<Charity> charities;

  _FakeCharityRepository(this.charities);

  @override
  Future<Result<List<Charity>>> fetchCharities() async =>
      Result.success(charities);
}

class _ProfileListingsRepositoryStub implements IProfileListingsRepository {
  int calls = 0;

  @override
  Future<Result<ProfileListingsPage>> fetchListings({
    int limit = 20,
    String? cursor,
  }) async {
    calls++;
    return Result.success(
      const ProfileListingsPage(
        listings: [],
        limit: 20,
        nextCursor: null,
        hasMore: false,
      ),
    );
  }
}

class _MockLoginRepository extends Mock implements LoginRepository {}

class _MockNavigationProvider extends Mock implements NavigationProvider {}

class _MockFirebaseAuth extends Mock implements FirebaseAuth {}

class _MockFirebaseFirestore extends Mock implements FirebaseFirestore {}

AuthViewModel _authViewModel() {
  return AuthViewModel(
    loginRepository: _MockLoginRepository(),
    navigator: _MockNavigationProvider(),
    firebaseAuth: _MockFirebaseAuth(),
    firestore: _MockFirebaseFirestore(),
    apiService: const UnexpectedApiService(),
  );
}

Future<ui.Image> _solidLogoImage(Color color) async {
  final recorder = ui.PictureRecorder();
  final canvas = Canvas(recorder);
  canvas.drawRect(
    const Rect.fromLTWH(0, 0, 16, 16),
    Paint()..color = color,
  );
  final picture = recorder.endRecording();
  try {
    return await picture.toImage(16, 16);
  } finally {
    picture.dispose();
  }
}

const _summary = ImpactSummary(
  currency: 'GBP',
  bought: ImpactBreakdown(
    totalMinor: 2500,
    byCharity: [CharityImpact(charityId: 'wateraid', name: 'WaterAid', amountMinor: 2500)],
  ),
  sold: ImpactBreakdown.empty,
  total: ImpactBreakdown(
    totalMinor: 3700,
    byCharity: [
      CharityImpact(charityId: 'wateraid', name: 'WaterAid', amountMinor: 2500),
      CharityImpact(charityId: 'wwf', name: 'WWF', amountMinor: 1200),
    ],
  ),
);

Widget _buildScreen(ImpactViewModel viewModel) {
  return MaterialApp(
    home: Scaffold(
      body: SingleChildScrollView(
        child: ChangeNotifierProvider<ImpactViewModel>.value(
          value: viewModel,
          child: const ImpactSection(),
        ),
      ),
    ),
  );
}

void main() {
  tearDown(CharityBrandColourCache.clear);

  testWidgets('shows a spinner while loading', (tester) async {
    final answer = Completer<Result<ImpactSummary>>();
    final viewModel = ImpactViewModel(
      repository: _FakeImpactRepository(() => answer.future),
    );

    await tester.pumpWidget(_buildScreen(viewModel));
    await tester.pump();

    expect(find.byType(CircularProgressIndicator), findsOneWidget);
  });

  testWidgets('shows the error and Try again loads again', (tester) async {
    final repository = _FakeImpactRepository(
      () async => Result.failure('Could not load your impact'),
    );
    final viewModel = ImpactViewModel(repository: repository);

    await tester.pumpWidget(_buildScreen(viewModel));
    await tester.pumpAndSettle();

    expect(find.text('Could not load your impact'), findsOneWidget);
    expect(repository.calls, 1);

    await tester.tap(find.text('Try again'));
    await tester.pumpAndSettle();

    expect(repository.calls, 2);
  });

  testWidgets('shows the tabs and the total pie', (tester) async {
    final viewModel = ImpactViewModel(
      repository: _FakeImpactRepository(() async => Result.success(_summary)),
    );

    await tester.pumpWidget(_buildScreen(viewModel));
    await tester.pumpAndSettle();

    expect(find.byType(SegmentedButton<ImpactView>), findsOneWidget);
    expect(find.text('Bought'), findsOneWidget);
    expect(find.text('Sold'), findsOneWidget);
    expect(find.text('£37.00'), findsOneWidget);
  });

  testWidgets('tapping Bought shows the bought pie', (tester) async {
    final viewModel = ImpactViewModel(
      repository: _FakeImpactRepository(() async => Result.success(_summary)),
    );

    await tester.pumpWidget(_buildScreen(viewModel));
    await tester.pumpAndSettle();

    await tester.tap(find.text('Bought'));
    await tester.pumpAndSettle();

    expect(find.text('£25.00'), findsOneWidget);
    expect(find.text('£37.00'), findsNothing);
  });

  testWidgets('tapping Sold with no sales shows the empty message', (tester) async {
    final viewModel = ImpactViewModel(
      repository: _FakeImpactRepository(() async => Result.success(_summary)),
    );

    await tester.pumpWidget(_buildScreen(viewModel));
    await tester.pumpAndSettle();

    await tester.tap(find.text('Sold'));
    await tester.pumpAndSettle();

    expect(find.textContaining('Nothing here yet'), findsOneWidget);
  });

  testWidgets('formats individual charity amounts to two decimal places', (tester) async {
    const penceSummary = ImpactSummary(
      currency: 'GBP',
      bought: ImpactBreakdown.empty,
      sold: ImpactBreakdown.empty,
      total: ImpactBreakdown(
        totalMinor: 1998,
        byCharity: [
          CharityImpact(charityId: 'wateraid', name: 'WaterAid', amountMinor: 1249),
          CharityImpact(charityId: 'wwf', name: 'WWF', amountMinor: 749),
        ],
      ),
    );
    final viewModel = ImpactViewModel(
      repository: _FakeImpactRepository(() async => Result.success(penceSummary)),
    );

    await tester.pumpWidget(_buildScreen(viewModel));
    await tester.pumpAndSettle();

    expect(find.text('£19.98'), findsOneWidget);
    expect(find.text('WaterAid £12.49'), findsOneWidget);
    expect(find.text('WWF £7.49'), findsOneWidget);
  });

  testWidgets('preserves separate chart entries when distinct charities share a name', (
    tester,
  ) async {
    const duplicateNameSummary = ImpactSummary(
      currency: 'GBP',
      bought: ImpactBreakdown.empty,
      sold: ImpactBreakdown.empty,
      total: ImpactBreakdown(
        totalMinor: 2500,
        byCharity: [
          CharityImpact(charityId: 'deleted-1', name: 'Unknown charity', amountMinor: 1500),
          CharityImpact(charityId: 'deleted-2', name: 'Unknown charity', amountMinor: 1000),
        ],
      ),
    );
    final viewModel = ImpactViewModel(
      repository: _FakeImpactRepository(
        () async => Result.success(duplicateNameSummary),
      ),
    );

    await tester.pumpWidget(_buildScreen(viewModel));
    await tester.pumpAndSettle();

    expect(find.text('Unknown charity (1) £15.00'), findsOneWidget);
    expect(find.text('Unknown charity (2) £10.00'), findsOneWidget);
    final pieChart = tester.widget<PieChart>(find.byType(PieChart));
    expect(pieChart.data.sections.length, 2);
  });

  testWidgets('closing a second pushed ImpactSection keeps the surviving section loaded', (
    tester,
  ) async {
    final viewModel = ImpactViewModel(
      repository: _FakeImpactRepository(() async => Result.success(_summary)),
    );

    await tester.pumpWidget(
      ChangeNotifierProvider<ImpactViewModel>.value(
        value: viewModel,
        child: MaterialApp(
          home: Builder(
            builder: (context) => Scaffold(
              body: Column(
                children: [
                  const ImpactSection(),
                  TextButton(
                    onPressed: () {
                      Navigator.of(context).push(
                        MaterialPageRoute<void>(
                          builder: (_) => const Scaffold(body: ImpactSection()),
                        ),
                      );
                    },
                    child: const Text('Open second'),
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();
    expect(find.text('£37.00'), findsOneWidget);

    await tester.tap(find.text('Open second'));
    await tester.pumpAndSettle();

    Navigator.of(tester.element(find.byType(ImpactSection).last)).pop();
    await tester.pumpAndSettle();

    // Force a rebuild notification to ensure the surviving section is not stuck spinning.
    viewModel.selectView(ImpactView.bought);
    await tester.pumpAndSettle();

    expect(find.byType(CircularProgressIndicator), findsNothing);
    expect(find.text('£25.00'), findsOneWidget);
  });

  testWidgets('refreshes impact when buyer confirms order receipt', (tester) async {
    var currentSummary = _summary;
    final impactRepository = _FakeImpactRepository(
      () async => Result.success(currentSummary),
    );
    final ordersViewModel = OrdersViewModel(repository: _FakeOrdersRepository());
    addTearDown(ordersViewModel.dispose);
    final impactViewModel = ImpactViewModel(
      repository: impactRepository,
      orderUpdates: ordersViewModel.resolvedOrders,
    );
    addTearDown(impactViewModel.dispose);

    await tester.pumpWidget(
      MultiProvider(
        providers: [
          ChangeNotifierProvider<OrdersViewModel>.value(value: ordersViewModel),
          ChangeNotifierProvider<ImpactViewModel>.value(value: impactViewModel),
        ],
        child: const MaterialApp(
          home: Scaffold(body: SingleChildScrollView(child: ImpactSection())),
        ),
      ),
    );
    await tester.pumpAndSettle();
    expect(find.text('£37.00'), findsOneWidget);

    currentSummary = const ImpactSummary(
      currency: 'GBP',
      bought: ImpactBreakdown(
        totalMinor: 4500,
        byCharity: [CharityImpact(charityId: 'wateraid', name: 'WaterAid', amountMinor: 4500)],
      ),
      sold: ImpactBreakdown.empty,
      total: ImpactBreakdown(
        totalMinor: 5700,
        byCharity: [
          CharityImpact(charityId: 'wateraid', name: 'WaterAid', amountMinor: 4500),
          CharityImpact(charityId: 'wwf', name: 'WWF', amountMinor: 1200),
        ],
      ),
    );

    await ordersViewModel.confirmOrderReceived('order-99');
    await tester.pumpAndSettle();

    expect(impactRepository.calls, 2);
    expect(find.text('£57.00'), findsOneWidget);
  });

  testWidgets('pull-to-refresh on ProfilePage reloads the impact tracker', (tester) async {
    tester.view.physicalSize = const Size(800, 1200);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);

    var currentSummary = _summary;
    final impactRepository = _FakeImpactRepository(
      () async => Result.success(currentSummary),
    );
    final listingsRepository = _ProfileListingsRepositoryStub();
    final impactViewModel = ImpactViewModel(repository: impactRepository);
    addTearDown(impactViewModel.dispose);

    await tester.pumpWidget(
      MultiProvider(
        providers: [
          ChangeNotifierProvider<AuthViewModel>.value(value: _authViewModel()),
          Provider<NavigationProvider>.value(value: NavigationProvider()),
          ChangeNotifierProvider(
            create: (_) => ProfileListingsViewModel(repository: listingsRepository),
          ),
          ChangeNotifierProvider<ImpactViewModel>.value(value: impactViewModel),
        ],
        child: const MaterialApp(home: ProfilePage(showImpactTracker: true)),
      ),
    );
    await tester.pumpAndSettle();
    expect(find.text('£37.00'), findsOneWidget);
    expect(impactRepository.calls, 1);

    currentSummary = const ImpactSummary(
      currency: 'GBP',
      bought: ImpactBreakdown.empty,
      sold: ImpactBreakdown.empty,
      total: ImpactBreakdown(
        totalMinor: 6250,
        byCharity: [
          CharityImpact(charityId: 'wateraid', name: 'WaterAid', amountMinor: 6250),
        ],
      ),
    );

    await tester.fling(find.byType(SingleChildScrollView), const Offset(0, 400), 1000);
    await tester.pump();
    await tester.pump(const Duration(seconds: 1));
    await tester.pumpAndSettle();

    expect(impactRepository.calls, 2);
    expect(find.text('£62.50'), findsOneWidget);
    expect(find.text('WaterAid £62.50'), findsOneWidget);
  });

  testWidgets('uses charity logo brand colours and adapts monochrome logos to light and dark themes', (
    tester,
  ) async {
    const dogsUrl = 'https://example.org/dogs-trust.png';
    const wwfUrl = 'https://example.org/wwf.png';
    const dogsProvider = NetworkImage(dogsUrl);
    const wwfProvider = NetworkImage(wwfUrl);

    final yellowImage = (await tester.runAsync(() => _solidLogoImage(const Color(0xFFFFDC00))))!;
    final monoImage = (await tester.runAsync(() => _solidLogoImage(Colors.black)))!;
    final cache = PaintingBinding.instance.imageCache;
    cache.putIfAbsent(
      dogsProvider,
      () => OneFrameImageStreamCompleter(SynchronousFuture(ImageInfo(image: yellowImage))),
    );
    cache.putIfAbsent(
      wwfProvider,
      () => OneFrameImageStreamCompleter(SynchronousFuture(ImageInfo(image: monoImage))),
    );
    addTearDown(() {
      cache.evict(dogsProvider);
      cache.evict(wwfProvider);
    });

    const dogsAndWwfSummary = ImpactSummary(
      currency: 'GBP',
      bought: ImpactBreakdown.empty,
      sold: ImpactBreakdown.empty,
      total: ImpactBreakdown(
        totalMinor: 3000,
        byCharity: [
          CharityImpact(charityId: 'dogs-trust', name: 'Dogs Trust', amountMinor: 2000),
          CharityImpact(charityId: 'wwf', name: 'WWF', amountMinor: 1000),
        ],
      ),
    );

    final charities = [
      Charity(
        id: 'dogs-trust',
        name: 'Dogs Trust',
        imageUrl: dogsUrl,
        createdAt: DateTime.utc(2025),
        updatedAt: DateTime.utc(2025),
      ),
      Charity(
        id: 'wwf',
        name: 'WWF',
        imageUrl: wwfUrl,
        createdAt: DateTime.utc(2025),
        updatedAt: DateTime.utc(2025),
      ),
    ];

    final charityViewModel = CharityViewModel(
      charityRepository: _FakeCharityRepository(charities),
      navigator: NavigationProvider(),
    );
    final impactViewModel = ImpactViewModel(
      repository: _FakeImpactRepository(
        () async => Result.success(dogsAndWwfSummary),
      ),
    );
    addTearDown(impactViewModel.dispose);

    Widget buildThemedApp(ThemeData theme) {
      return MultiProvider(
        providers: [
          ChangeNotifierProvider<CharityViewModel>.value(value: charityViewModel),
          ChangeNotifierProvider<ImpactViewModel>.value(value: impactViewModel),
        ],
        child: MaterialApp(
          theme: theme,
          home: const Scaffold(
            body: SingleChildScrollView(
              child: ImpactSection(),
            ),
          ),
        ),
      );
    }

    await tester.pumpWidget(buildThemedApp(buildTheme(Brightness.light)));
    await tester.pumpAndSettle();

    for (var i = 0; i < 100; i++) {
      if (CharityBrandColourCache.peek(dogsUrl) != null &&
          CharityBrandColourCache.peek(wwfUrl) != null) {
        break;
      }
      await tester.runAsync(() => Future<void>.delayed(const Duration(milliseconds: 10)));
      await tester.pump();
    }
    await tester.pumpAndSettle();

    var legendDogs = tester.widget<LegendItem>(
      find.widgetWithText(LegendItem, 'Dogs Trust £20.00'),
    );
    var legendWwf = tester.widget<LegendItem>(
      find.widgetWithText(LegendItem, 'WWF £10.00'),
    );

    expect(HSVColor.fromColor(legendDogs.color).hue, closeTo(52, 8));
    expect(legendWwf.color, CharityBrandSwatch.lightModeMonochrome);

    // Switch to dark mode and verify WWF flips to off-white while Dogs Trust stays yellow.
    await tester.pumpWidget(buildThemedApp(buildTheme(Brightness.dark)));
    await tester.pumpAndSettle();

    legendDogs = tester.widget<LegendItem>(
      find.widgetWithText(LegendItem, 'Dogs Trust £20.00'),
    );
    legendWwf = tester.widget<LegendItem>(
      find.widgetWithText(LegendItem, 'WWF £10.00'),
    );

    expect(HSVColor.fromColor(legendDogs.color).hue, closeTo(52, 8));
    expect(legendWwf.color, CharityBrandSwatch.darkModeMonochrome);
  });

  testWidgets('wraps very long charity names in the legend on narrow screens without overflow', (
    tester,
  ) async {
    tester.view.physicalSize = const Size(240, 800);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);

    const longName = 'Royal Society for the Prevention of Cruelty to Animals';
    const longSummary = ImpactSummary(
      currency: 'GBP',
      bought: ImpactBreakdown.empty,
      sold: ImpactBreakdown.empty,
      total: ImpactBreakdown(
        totalMinor: 2500,
        byCharity: [
          CharityImpact(charityId: 'rspca', name: longName, amountMinor: 2500),
        ],
      ),
    );
    final viewModel = ImpactViewModel(
      repository: _FakeImpactRepository(
        () async => Result.success(longSummary),
      ),
    );
    addTearDown(viewModel.dispose);

    await tester.pumpWidget(_buildScreen(viewModel));
    await tester.pumpAndSettle();

    expect(tester.takeException(), isNull);
    expect(find.text('$longName £25.00'), findsOneWidget);
  });

  testWidgets('Settings waits for saved visibility and offers retry after failure', (tester) async {
    SharedPreferences.setMockInitialValues({});
    final preferences = await SharedPreferences.getInstance();
    final first = Completer<Result<ImpactSummary>>();
    var calls = 0;
    final model = ImpactViewModel(
      repository: _FakeImpactRepository(() async {
        if (++calls == 1) return first.future;
        return Result.success(_summary.copyWith(visibleOnProfile: false));
      }),
    );
    addTearDown(model.dispose);
    await tester.pumpWidget(
      MultiProvider(
        providers: [
          ChangeNotifierProvider(create: (_) => ThemeNotifier(preferences)),
          ChangeNotifierProvider.value(value: model),
        ],
        child: const MaterialApp(home: SettingsPage(showImpactTracker: true)),
      ),
    );
    await tester.pump();
    final toggle = find.widgetWithText(SwitchListTile, AppStrings.showImpactTrackerText);
    expect(toggle, findsNothing);
    expect(find.byType(CircularProgressIndicator), findsOneWidget);
    first.complete(Result.failure('Offline'));
    await tester.pumpAndSettle();
    expect(toggle, findsNothing);
    await tester.tap(find.text(AppStrings.retry));
    await tester.pumpAndSettle();
    expect(calls, 2);
    expect(tester.widget<SwitchListTile>(toggle).value, isFalse);
  });

  testWidgets('Settings toggle hides and restores the impact tracker on ProfilePage', (
    tester,
  ) async {
    SharedPreferences.setMockInitialValues({});
    final preferences = await SharedPreferences.getInstance();
    var savedVisible = true;

    final impactViewModel = ImpactViewModel(
      repository: _FakeImpactRepository(
        () async => Result.success(
          _summary.copyWith(visibleOnProfile: savedVisible),
        ),
        respondVisibility: (visible) async {
          savedVisible = visible;
          return Result.success(visible);
        },
      ),
    );
    addTearDown(impactViewModel.dispose);

    await tester.pumpWidget(
      MultiProvider(
        providers: [
          ChangeNotifierProvider<AuthViewModel>.value(value: _authViewModel()),
          Provider<NavigationProvider>.value(value: NavigationProvider()),
          ChangeNotifierProvider<ThemeNotifier>(
            create: (_) => ThemeNotifier(preferences),
          ),
          ChangeNotifierProvider(
            create: (_) => ProfileListingsViewModel(
              repository: _ProfileListingsRepositoryStub(),
            ),
          ),
          ChangeNotifierProvider<ImpactViewModel>.value(value: impactViewModel),
        ],
        child: const MaterialApp(
          home: Column(
            children: [
              Expanded(child: SettingsPage(showImpactTracker: true)),
              Expanded(child: ProfilePage(showImpactTracker: true)),
            ],
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();

    expect(find.text('£37.00'), findsOneWidget);
    expect(find.text(AppStrings.showImpactTrackerText), findsOneWidget);

    await tester.tap(find.text(AppStrings.showImpactTrackerText));
    await tester.pumpAndSettle();

    expect(savedVisible, isFalse);
    expect(find.text('£37.00'), findsNothing);

    await tester.tap(find.text(AppStrings.showImpactTrackerText));
    await tester.pumpAndSettle();

    expect(savedVisible, isTrue);
    expect(find.text('£37.00'), findsOneWidget);
  });

  testWidgets(
    'PublicUserProfile shows another user\'s visible impact tracker without affecting own ImpactViewModel, and hides when hidden',
    (tester) async {
      const publicSummary = ImpactSummary(
        currency: 'GBP',
        visibleOnProfile: true,
        bought: ImpactBreakdown.empty,
        sold: ImpactBreakdown(
          totalMinor: 1850,
          byCharity: [
            CharityImpact(charityId: 'wwf', name: 'WWF', amountMinor: 1850),
          ],
        ),
        total: ImpactBreakdown(
          totalMinor: 1850,
          byCharity: [
            CharityImpact(charityId: 'wwf', name: 'WWF', amountMinor: 1850),
          ],
        ),
      );
      var publicVisible = true;
      final repository = _FakeImpactRepository(
        () async => Result.success(_summary),
        respondUser: (_) async => Result.success(
          publicVisible
              ? publicSummary
              : const ImpactSummary(
                  currency: 'GBP',
                  visibleOnProfile: false,
                  bought: ImpactBreakdown.empty,
                  sold: ImpactBreakdown.empty,
                  total: ImpactBreakdown.empty,
                ),
        ),
      );

      final ownImpactViewModel = ImpactViewModel(repository: repository);
      addTearDown(ownImpactViewModel.dispose);
      await ownImpactViewModel.loadImpact();

      Widget buildPublicProfile(String userId) {
        return MultiProvider(
          providers: [
            Provider<IPublicUserProfileRepository>.value(
              value: FakePublicProfileRepository(
                (id, _) => Result.success(publicProfilePage(userId: id, username: 'Alex')),
              ),
            ),
            Provider<IImpactRepository>.value(value: repository),
            ChangeNotifierProvider<ImpactViewModel>.value(value: ownImpactViewModel),
            Provider<FirebaseAuth>.value(value: _MockFirebaseAuth()),
          ],
          child: MaterialApp(
            home: PublicUserProfile(
              userId: userId,
              showImpactTracker: true,
            ),
          ),
        );
      }

      await tester.pumpWidget(buildPublicProfile('seller-alex'));
      await tester.pumpAndSettle();

      expect(repository.userCalls, ['seller-alex']);
      expect(find.text("Alex's Donation Impact"), findsOneWidget);
      expect(find.text('£18.50'), findsOneWidget);
      expect(find.text('WWF £18.50'), findsOneWidget);
      // Viewer's own ImpactViewModel remains untouched at £37.00.
      expect(ownImpactViewModel.selectedBreakdown.totalMinor, 3700);

      // When another user has hidden their impact tracker, nothing is shown.
      publicVisible = false;
      await tester.pumpWidget(buildPublicProfile('seller-hidden'));
      await tester.pumpAndSettle();

      expect(find.text("Alex's Donation Impact"), findsNothing);
      expect(find.text('£18.50'), findsNothing);
    },
  );
}
