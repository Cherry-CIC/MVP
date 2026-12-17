import 'package:flutter_test/flutter_test.dart';
import 'package:cherry_mvp/features/impact/models/impact_summary.dart';

void main() {
  test('reads a full impact response from the backend', () {
    final response = {
      'success': true,
      'data': {
        'currency': 'GBP',
        'bought': {
          'total': 3500,
          'byCharity': [
            {'charityId': 'wateraid', 'name': 'WaterAid', 'amount': 2500},
            {'charityId': 'wwf', 'name': 'WWF', 'amount': 1000},
          ],
        },
        'sold': {
          'total': 1200,
          'byCharity': [
            {'charityId': 'wateraid', 'name': 'WaterAid', 'amount': 1200},
          ],
        },
        'total': {
          'total': 4700,
          'byCharity': [
            {'charityId': 'wateraid', 'name': 'WaterAid', 'amount': 3700},
            {'charityId': 'wwf', 'name': 'WWF', 'amount': 1000},
          ],
        },
      },
    };

    final summary = ImpactSummary.tryFromResponse(response);

    expect(summary, isNotNull);
    expect(summary!.currency, 'GBP');
    expect(summary.bought.totalMinor, 3500);
    expect(summary.bought.byCharity.length, 2);
    expect(summary.bought.byCharity.first.name, 'WaterAid');
    expect(summary.sold.totalMinor, 1200);
    expect(summary.total.byCharity.first.amountMinor, 3700);
  });

  test('returns null when the request failed', () {
    expect(ImpactSummary.tryFromResponse({'success': false}), isNull);
    expect(ImpactSummary.tryFromResponse({'success': true}), isNull);
    expect(ImpactSummary.tryFromResponse('not a map'), isNull);
    expect(ImpactSummary.tryFromResponse(null), isNull);
  });

  test('a new user with no orders gets empty pies', () {
    final summary = ImpactSummary.tryFromResponse({
      'success': true,
      'data': {
        'currency': 'GBP',
        'bought': {'total': 0, 'byCharity': []},
        'sold': {'total': 0, 'byCharity': []},
        'total': {'total': 0, 'byCharity': []},
      },
    });

    expect(summary, isNotNull);
    expect(summary!.bought.isEmpty, isTrue);
    expect(summary.sold.isEmpty, isTrue);
    expect(summary.total.isEmpty, isTrue);
  });

  test('skips broken charity entries instead of crashing', () {
    final breakdown = ImpactBreakdown.fromJson({
      'total': 2500,
      'byCharity': [
        {'charityId': 'wateraid', 'name': 'WaterAid', 'amount': 2500},
        {'charityId': '', 'name': 'No ID', 'amount': 100},
        {'charityId': 'wwf', 'name': 'WWF', 'amount': -5},
        {'charityId': 'rspca', 'name': 'RSPCA', 'amount': 'lots'},
        'not even a map',
      ],
    });

    expect(breakdown.byCharity.length, 1);
    expect(breakdown.byCharity.first.charityId, 'wateraid');
  });

  test('uses "Unknown charity" when a name is missing', () {
    final charity = CharityImpact.tryFromJson({'charityId': 'old-charity', 'amount': 500});

    expect(charity, isNotNull);
    expect(charity!.name, 'Unknown charity');
  });

  test('missing parts fall back to safe defaults', () {
    final summary = ImpactSummary.tryFromResponse({
      'success': true,
      'data': {'bought': 'oops'},
    });

    expect(summary, isNotNull);
    expect(summary!.currency, 'GBP');
    expect(summary.bought.isEmpty, isTrue);
    expect(summary.sold.byCharity, isEmpty);
  });

  test('treats breakdown as empty when all charity entries are invalid', () {
    final breakdown = ImpactBreakdown.fromJson({
      'total': 2500,
      'byCharity': [
        {'charityId': '', 'name': 'Missing ID', 'amount': 2500},
      ],
    });

    expect(breakdown.byCharity, isEmpty);
    expect(breakdown.isEmpty, isTrue);
  });

  test('parses hidden public impact response with visibleOnProfile set to false', () {
    final hidden = ImpactSummary.tryFromResponse({
      'success': true,
      'data': {'visibleOnProfile': false},
    });

    expect(hidden, isNotNull);
    expect(hidden!.visibleOnProfile, isFalse);
    expect(hidden.total.isEmpty, isTrue);
  });
}