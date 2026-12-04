import 'package:cherry_mvp/core/config/config.dart';
import 'package:cherry_mvp/core/utils/status.dart';
import 'package:cherry_mvp/features/impact/impact_view_model.dart';
import 'package:cherry_mvp/features/impact/models/impact_summary.dart';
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

  @override
  void initState() {
    super.initState();
    _viewModel = context.read<ImpactViewModel>();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted) {
        _viewModel?.loadImpact();
      }
    });
  }

  @override
  void dispose() {
    _viewModel?.clear(notify: false);
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final viewModel = context.watch<ImpactViewModel>();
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
        _buildChart(viewModel.selectedBreakdown, summary),
      ],
    );
  }

  Widget _buildChart(ImpactBreakdown breakdown, ImpactSummary summary) {
    if (breakdown.isEmpty) {
      return const _ImpactMessage(
        text: 'Nothing here yet. Buy or sell an item to start raising money for charity!',
      );
    }

    final colours = <String, Color>{};
    for (final charity in summary.total.byCharity) {
      colours.putIfAbsent(charity.name, () => _palette[colours.length % _palette.length]);
    }

    final donations = <String, double>{};
    for (final charity in breakdown.byCharity) {
      final pounds = charity.amountMinor / 100;
      donations.update(charity.name, (existing) => existing + pounds, ifAbsent: () => pounds);
      colours.putIfAbsent(charity.name, () => _palette[colours.length % _palette.length]);
    }

    return DonationChart(
      totalAmount: breakdown.totalMinor / 100,
      donations: donations,
      colors: colours,
    );
  }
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
