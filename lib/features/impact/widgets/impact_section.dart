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
  final ImpactViewModel? viewModel;
  final String? title;
  final EdgeInsetsGeometry padding;

  const ImpactSection({
    super.key,
    this.padding = EdgeInsets.zero,
  }) : viewModel = null,
       title = null;

  const ImpactSection.publicUser({
    super.key,
    required ImpactViewModel this.viewModel,
    this.title,
    this.padding = EdgeInsets.zero,
  });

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

  bool get _usesProvidedViewModel => widget.viewModel != null;

  @override
  void initState() {
    super.initState();
    _charityViewModel = context.read<CharityViewModel?>();
    final viewModel = widget.viewModel ?? context.read<ImpactViewModel?>();
    if (viewModel != null) {
      _attachToViewModel(viewModel);
    }
  }

  @override
  void didUpdateWidget(covariant ImpactSection oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.viewModel != widget.viewModel) {
      _detachFromViewModel();
      final viewModel = widget.viewModel ?? context.read<ImpactViewModel?>();
      if (viewModel != null) {
        _attachToViewModel(viewModel);
      }
    }
  }

  void _attachToViewModel(ImpactViewModel viewModel) {
    viewModel.attachSection();
    _viewModel = viewModel;

    if (!_usesProvidedViewModel && !viewModel.hasOrderUpdatesSource) {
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
      if (mounted && identical(_viewModel, viewModel)) {
        viewModel.loadImpact();
        _charityViewModel?.ensureCharitiesLoaded();
      }
    });
  }

  void _detachFromViewModel() {
    _fallbackOrderUpdatesSubscription?.cancel();
    _fallbackOrderUpdatesSubscription = null;
    _viewModel?.detachSection();
    _viewModel = null;
  }

  @override
  void dispose() {
    _detachFromViewModel();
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
    final explicitViewModel = widget.viewModel;
    if (explicitViewModel != null) {
      return ListenableBuilder(
        listenable: explicitViewModel,
        builder: (context, _) => _buildForViewModel(context, explicitViewModel),
      );
    }
    final providedViewModel = context.watch<ImpactViewModel?>();
    if (providedViewModel == null) {
      return const SizedBox.shrink();
    }
    return _buildForViewModel(context, providedViewModel);
  }

  Widget _buildForViewModel(BuildContext context, ImpactViewModel viewModel) {
    final charities = context.watch<CharityViewModel?>()?.charities ?? const <Charity>[];
    if (!viewModel.visibleOnProfile) {
      return const SizedBox.shrink();
    }

    final statusType = viewModel.status.type;
    final summary = viewModel.summary;

    Widget content;
    if (statusType == StatusType.failure) {
      content = _ImpactMessage(
        text: viewModel.status.message ??
            (viewModel.isPublicUserView
                ? 'Could not load donation impact'
                : 'Could not load your impact'),
        action: TextButton(
          onPressed: viewModel.loadImpact,
          child: const Text('Try again'),
        ),
      );
    } else if (statusType != StatusType.success || summary == null) {
      content = const Padding(
        padding: EdgeInsets.all(32),
        child: Center(child: CircularProgressIndicator()),
      );
    } else {
      content = Column(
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
          _buildChart(
            context,
            viewModel: viewModel,
            breakdown: viewModel.selectedBreakdown,
            summary: summary,
            charities: charities,
          ),
        ],
      );
    }

    if (widget.padding == EdgeInsets.zero) {
      return content;
    }
    return Padding(padding: widget.padding, child: content);
  }

  Widget _buildChart(
    BuildContext context, {
    required ImpactViewModel viewModel,
    required ImpactBreakdown breakdown,
    required ImpactSummary summary,
    required List<Charity> charities,
  }) {
    final emptyText = viewModel.isPublicUserView
        ? AppStrings.publicProfileImpactEmpty
        : 'Nothing here yet. Buy or sell an item to start raising money for charity!';

    if (breakdown.isEmpty) {
      return _ImpactMessage(text: emptyText);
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
      return _ImpactMessage(text: emptyText);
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
      title: viewModel.isPublicUserView
          ? (widget.title ?? AppStrings.publicProfileDonationImpact)
          : widget.title,
      showSubtitle: !viewModel.isPublicUserView,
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
