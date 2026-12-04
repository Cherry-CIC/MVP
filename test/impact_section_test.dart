import 'dart:async';

import 'package:cherry_mvp/core/utils/result.dart';
import 'package:cherry_mvp/features/impact/impact_repository.dart';
import 'package:cherry_mvp/features/impact/impact_view_model.dart';
import 'package:cherry_mvp/features/impact/models/impact_summary.dart';
import 'package:cherry_mvp/features/impact/widgets/impact_section.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:provider/provider.dart';

class _FakeImpactRepository implements IImpactRepository {
  final Future<Result<ImpactSummary>> Function() _respond;
  int calls = 0;

  _FakeImpactRepository(this._respond);

  @override
  Future<Result<ImpactSummary>> fetchMyImpact() {
    calls++;
    return _respond();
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
}