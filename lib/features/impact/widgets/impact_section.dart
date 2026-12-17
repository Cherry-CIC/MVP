import 'dart:async';

import 'package:cherry_mvp/core/config/config.dart';
import 'package:cherry_mvp/core/utils/image_provider_helper.dart';
import 'package:cherry_mvp/core/utils/status.dart';
import 'package:cherry_mvp/features/charity_page/charity_model.dart';
import 'package:cherry_mvp/features/charity_page/charity_viewmodel.dart';
import 'package:cherry_mvp/features/charity_page/widgets/charity_logo.dart';
import 'package:cherry_mvp/features/impact/charity_brand_colour.dart';
import 'package:cherry_mvp/features/impact/impact_view_model.dart';
import 'package:cherry_mvp/features/impact/models/impact_summary.dart';
import 'package:cherry_mvp/features/orders/orders_view_model.dart';
import 'package:cherry_mvp/features/profile/widgets/donation_impact_tracker.dart';
import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

class ImpactSection extends StatefulWidget {
  const ImpactSection({super.key});

  @override
  State<ImpactSection> createState() => _ImpactSectionState();
}

class _ImpactSectionState extends State<ImpactSection> {
  static const List<Color> _palette = [
    AppColors.red,
    AppColors.purple,
    AppColors.green,
    AppColors.yellow,
    AppColors.pink,
    AppColors.donationGreen,
  ];

  ImpactViewModel? _viewModel;
  CharityViewModel? _charityViewModel;
  StreamSubscription<String>? _fallbackOrderUpdatesSubscription;
  final Set<String> _pendingLogoPaths = {};
  final Set<String> _failedLogoPaths = {};

  @override
  void initState() {
    super.initState();
    final viewModel = context.read<ImpactViewModel>()..attachSection();
    _viewModel = viewModel;
    _charityViewModel = context.read<CharityViewModel?>();

    if (!viewModel.hasOrderUpdatesSource) {
      _fallbackOrderUpdatesSubscription = context
          .read<OrdersViewModel?>()
          ?.resolvedOrders
          .listen((_) {
            if (mounted) {
              _viewModel?.loadImpact();
            }
          });
    }

    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted) {
        _viewModel?.loadImpact();
        _charityViewModel?.ensureCharitiesLoaded();
      }
    });
  }

  @override
  void dispose() {
    _fallbackOrderUpdatesSubscription?.cancel();
    _viewModel?.detachSection();
    super.dispose();
  }

  void _ensureBrandSwatch(BuildContext context, String logoPath) {
    if (_pendingLogoPaths.contains(logoPath) ||
        _failedLogoPaths.contains(logoPath) ||
        CharityBrandColourCache.peek(logoPath) != null) {
      return;
    }

    _pendingLogoPaths.add(logoPath);
    final configuration = createLocalImageConfiguration(context);

    unawaited(
      CharityBrandColourCache.resolve(
        cacheKey: logoPath,
        provider: ImageProviderHelper.getImageProvider(logoPath),
        configuration: configuration,
      ).then((swatch) {
        _pendingLogoPaths.remove(logoPath);
        if (swatch == null) {
          _failedLogoPaths.add(logoPath);
          return;
        }
        if (mounted) {
          setState(() {});
        }
      }),
    );
  }

  @override
  Widget build(BuildContext context) {
    final viewModel = context.watch<ImpactViewModel>();
    final charities = context.watch<CharityViewModel?>()?.charities ?? const <Charity>[];
    final statusType = viewModel.status.type;
    final summary = viewModel.summary;

    if (statusType == StatusType.failure) {
      return _ImpactMessage(
        text: viewModel.status.message ?? 'Could not load your impact',
        action: TextButton(
          onPressed: viewModel.loadImpact,
          child: const Text('Try again'),
        ),
      );
    }

    if (statusType != StatusType.success || summary == null) {
      return const Padding(
        padding: EdgeInsets.all(32),
        child: Center(child: CircularProgressIndicator()),
      );
    }

    return Column(
      children: [
        SegmentedButton<ImpactView>(
          segments: const [
            ButtonSegment(value: ImpactView.total, label: Text('Total')),
            ButtonSegment(value: ImpactView.bought, label: Text('Bought')),
            ButtonSegment(value: ImpactView.sold, label: Text('Sold')),
          ],
          selected: {viewModel.selectedView},
          onSelectionChanged: (selection) => viewModel.selectView(selection.first),
        ),
        const SizedBox(height: 16),
        _buildChart(context, viewModel.selectedBreakdown, summary, charities),
      ],
    );
  }

  Widget _buildChart(
    BuildContext context,
    ImpactBreakdown breakdown,
    ImpactSummary summary,
    List<Charity> charities,
  ) {
    if (breakdown.isEmpty) {
      return const _ImpactMessage(
        text: 'Nothing here yet. Buy or sell an item to start raising money for charity!',
      );
    }

    final charitiesById = <String, Charity>{
      for (final charity in charities)
        if (charity.id.isNotEmpty) charity.id: charity,
    };

    final aggregatedById = <String, _AggregatedCharity>{};
    for (final charity in breakdown.byCharity) {
      if (charity.amountMinor <= 0) {
        continue;
      }
      final existing = aggregatedById[charity.charityId];
      if (existing == null) {
        aggregatedById[charity.charityId] = _AggregatedCharity(
          charityId: charity.charityId,
          name: charity.name,
          amountMinor: charity.amountMinor,
        );
      } else {
        existing.amountMinor += charity.amountMinor;
      }
    }

    if (aggregatedById.isEmpty) {
      return const _ImpactMessage(
        text: 'Nothing here yet. Buy or sell an item to start raising money for charity!',
      );
    }

    final backgroundColor = Theme.of(context).scaffoldBackgroundColor;
    final fallbackColoursById = <String, Color>{};
    for (final charity in summary.total.byCharity) {
      fallbackColoursById.putIfAbsent(
        charity.charityId,
        () => adaptBrandColourForBackground(
          _palette[fallbackColoursById.length % _palette.length],
          backgroundColor,
        ),
      );
    }
    for (final charityId in aggregatedById.keys) {
      fallbackColoursById.putIfAbsent(
        charityId,
        () => adaptBrandColourForBackground(
          _palette[fallbackColoursById.length % _palette.length],
          backgroundColor,
        ),
      );
    }

    Color resolveCharityColour(String charityId) {
      final imageUrl = charitiesById[charityId]?.imageUrl.trim() ?? '';
      if (imageUrl.isNotEmpty) {
        final logoPath = resolveCharityLogoPath(imageUrl);
        final cached = CharityBrandColourCache.peek(logoPath);
        if (cached != null) {
          return cached.resolveForBackground(backgroundColor);
        }
        _ensureBrandSwatch(context, logoPath);
      }
      return fallbackColoursById[charityId]!;
    }

    final nameCounts = <String, int>{};
    for (final item in aggregatedById.values) {
      nameCounts.update(item.name, (count) => count + 1, ifAbsent: () => 1);
    }

    final seenDuplicateNames = <String, int>{};
    final entries = aggregatedById.values.map((item) {
      final hasDuplicateName = (nameCounts[item.name] ?? 0) > 1;
      final label = hasDuplicateName
          ? '${item.name} (${seenDuplicateNames.update(item.name, (n) => n + 1, ifAbsent: () => 1)})'
          : item.name;
      return DonationChartEntry(
        id: item.charityId,
        label: label,
        amount: item.amountMinor / 100,
        color: resolveCharityColour(item.charityId),
      );
    }).toList(growable: false);

    return DonationChart(
      totalAmount: breakdown.totalMinor / 100,
      entries: entries,
    );
  }
}

class _AggregatedCharity {
  final String charityId;
  final String name;
  int amountMinor;

  _AggregatedCharity({
    required this.charityId,
    required this.name,
    required this.amountMinor,
  });
}

class _ImpactMessage extends StatelessWidget {
  final String text;
  final Widget? action;

  const _ImpactMessage({required this.text, this.action});

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.all(24),
      child: SizedBox(
        width: double.infinity,
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Text(
              text,
              textAlign: TextAlign.center,
              style: Theme.of(context).textTheme.bodyMedium,
            ),
            ?action,
          ],
        ),
      ),
    );
  }
}
