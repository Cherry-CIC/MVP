import 'package:cherry_mvp/core/config/app_strings.dart';
import 'package:cherry_mvp/core/router/nav_provider.dart';
import 'package:cherry_mvp/core/utils/image_provider_helper.dart';
import 'package:cherry_mvp/features/charity_page/charity_profile_args.dart';
import 'package:cherry_mvp/features/orders/models/order_summary.dart';
import 'package:cherry_mvp/features/orders/order_currency_formatter.dart';
import 'package:flutter/material.dart';

class OrderCard extends StatelessWidget {
  final OrderSummary order;
  final VoidCallback? onTap;

  const OrderCard({
    super.key,
    required this.order,
    this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    final priceLabel = OrderCurrencyFormatter.formatItemPrice(order) ?? AppStrings.myOrdersPriceUnavailable;
    final statusLabel = OrderStatusFormatter.labelFor(order);
    final sizeLabel = order.size.trim().isEmpty ? AppStrings.myOrdersSizeUnavailable : order.size.trim();

    return Semantics(
      container: true,
      explicitChildNodes: true,
      label:
          '${order.productName}. Size $sizeLabel. '
          '$priceLabel. $statusLabel.',
      child: Card(
        margin: EdgeInsets.zero,
        elevation: 0,
        color: Theme.of(context).colorScheme.surfaceContainerLow,
        clipBehavior: Clip.antiAlias,
        child: InkWell(
          onTap: onTap,
          child: Padding(
            padding: const EdgeInsets.all(10),
            child: LayoutBuilder(
              builder: (context, constraints) {
                final textScale = MediaQuery.textScalerOf(context).scale(1);
                final useFlexibleLayout = constraints.maxWidth < 340 || textScale > 1.3;
                final imageSize = useFlexibleLayout
                    ? 104.0
                    : (constraints.maxWidth * 0.34).clamp(104.0, 124.0).toDouble();

                return Row(
                  crossAxisAlignment: CrossAxisAlignment.center,
                  children: [
                    Expanded(
                      child: useFlexibleLayout
                          ? _FlexibleOrderLayout(
                              order: order,
                              imageSize: imageSize,
                              sizeLabel: sizeLabel,
                              priceLabel: priceLabel,
                              statusLabel: statusLabel,
                            )
                          : Row(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                _OrderImage(order: order, size: imageSize),
                                const SizedBox(width: 12),
                                Expanded(
                                  child: ExcludeSemantics(
                                    child: ConstrainedBox(
                                      constraints: BoxConstraints(minHeight: imageSize),
                                      child: _OrderDetails(
                                        order: order,
                                        sizeLabel: sizeLabel,
                                        priceLabel: priceLabel,
                                        statusLabel: statusLabel,
                                      ),
                                    ),
                                  ),
                                ),
                              ],
                            ),
                    ),
                    const SizedBox(width: 4),
                    ExcludeSemantics(
                      child: Icon(
                        Icons.chevron_right,
                        size: 24,
                        color: Theme.of(context).colorScheme.onSurfaceVariant,
                      ),
                    ),
                  ],
                );
              },
            ),
          ),
        ),
      ),
    );
  }
}

class _FlexibleOrderLayout extends StatelessWidget {
  final OrderSummary order;
  final double imageSize;
  final String sizeLabel;
  final String priceLabel;
  final String statusLabel;

  const _FlexibleOrderLayout({
    required this.order,
    required this.imageSize,
    required this.sizeLabel,
    required this.priceLabel,
    required this.statusLabel,
  });

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            _OrderImage(order: order, size: imageSize),
            const SizedBox(width: 16),
            Expanded(
              child: ExcludeSemantics(
                child: _ProductIdentity(
                  order: order,
                  sizeLabel: sizeLabel,
                ),
              ),
            ),
          ],
        ),
        const SizedBox(height: 12),
        ExcludeSemantics(
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.center,
            children: [
              Expanded(child: _PriceLabel(label: priceLabel)),
              const SizedBox(width: 12),
              Flexible(child: _StatusBadge(label: statusLabel)),
            ],
          ),
        ),
      ],
    );
  }
}

class _OrderDetails extends StatelessWidget {
  final OrderSummary order;
  final String sizeLabel;
  final String priceLabel;
  final String statusLabel;

  const _OrderDetails({
    required this.order,
    required this.sizeLabel,
    required this.priceLabel,
    required this.statusLabel,
  });

  @override
  Widget build(BuildContext context) {
    return Column(
      mainAxisSize: MainAxisSize.min,
      mainAxisAlignment: MainAxisAlignment.spaceBetween,
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        _ProductIdentity(order: order, sizeLabel: sizeLabel),
        Row(
          crossAxisAlignment: CrossAxisAlignment.center,
          children: [
            Expanded(child: _PriceLabel(label: priceLabel)),
            const SizedBox(width: 8),
            Flexible(child: _StatusBadge(label: statusLabel)),
          ],
        ),
      ],
    );
  }
}

class _ProductIdentity extends StatelessWidget {
  final OrderSummary order;
  final String sizeLabel;

  const _ProductIdentity({
    required this.order,
    required this.sizeLabel,
  });

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Expanded(
              child: Text(
                order.productName,
                maxLines: 2,
                overflow: TextOverflow.ellipsis,
                style: Theme.of(context).textTheme.titleMedium?.copyWith(
                  fontWeight: FontWeight.w700,
                ),
              ),
            ),
          ],
        ),
        const SizedBox(height: 2),
        Text(
          sizeLabel,
          maxLines: 2,
          overflow: TextOverflow.ellipsis,
          style: Theme.of(context).textTheme.bodyMedium?.copyWith(
            color: order.size.trim().isEmpty
                ? Theme.of(context).colorScheme.onSurfaceVariant
                : Theme.of(context).colorScheme.onSurface,
          ),
        ),
      ],
    );
  }
}

class _PriceLabel extends StatelessWidget {
  final String label;

  const _PriceLabel({required this.label});

  @override
  Widget build(BuildContext context) {
    return Text(
      label,
      maxLines: 2,
      overflow: TextOverflow.ellipsis,
      style: Theme.of(context).textTheme.titleMedium?.copyWith(
        fontWeight: FontWeight.w700,
        color: label == AppStrings.myOrdersPriceUnavailable
            ? Theme.of(context).colorScheme.onSurfaceVariant
            : Theme.of(context).colorScheme.onSurface,
      ),
    );
  }
}

class _StatusBadge extends StatelessWidget {
  final String label;

  const _StatusBadge({required this.label});

  @override
  Widget build(BuildContext context) {
    return Container(
      constraints: const BoxConstraints(minHeight: 32),
      padding: const EdgeInsets.symmetric(horizontal: 11, vertical: 7),
      decoration: BoxDecoration(
        color: Theme.of(context).colorScheme.primaryContainer,
        borderRadius: BorderRadius.circular(10),
      ),
      alignment: Alignment.center,
      child: FittedBox(
        fit: BoxFit.scaleDown,
        child: Text(
          label,
          maxLines: 1,
          softWrap: false,
          style: Theme.of(context).textTheme.labelLarge?.copyWith(
            color: Theme.of(context).colorScheme.onPrimaryContainer,
            fontWeight: FontWeight.w600,
          ),
        ),
      ),
    );
  }
}

class _OrderImage extends StatelessWidget {
  final OrderSummary order;
  final double size;

  const _OrderImage({
    required this.order,
    required this.size,
  });

  @override
  Widget build(BuildContext context) {
    return SizedBox.square(
      dimension: size,
      child: DecoratedBox(
        decoration: BoxDecoration(
          color: Theme.of(context).colorScheme.surfaceContainerHighest,
          borderRadius: BorderRadius.circular(10),
          border: Border.all(
            color: Theme.of(context).colorScheme.outlineVariant,
            width: 1,
          ),
        ),
        child: ClipRRect(
          borderRadius: BorderRadius.circular(7),
          child: Stack(
            fit: StackFit.expand,
            children: [
              ExcludeSemantics(
                child: _ProductImage(imageUrl: order.imageUrl),
              ),
              Positioned(
                left: 4,
                bottom: 4,
                child: _CharityLogo(
                  orderId: order.id,
                  charityId: order.charityId,
                  imageUrl: order.charityLogoUrl,
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _ProductImage extends StatelessWidget {
  final String imageUrl;

  const _ProductImage({required this.imageUrl});

  @override
  Widget build(BuildContext context) {
    if (imageUrl.trim().isEmpty) {
      return const _ProductImagePlaceholder();
    }

    return ImageProviderHelper.buildImage(
      imagePath: imageUrl,
      width: double.infinity,
      height: double.infinity,
      fit: BoxFit.cover,
      errorWidget: const _ProductImagePlaceholder(),
      loadingWidget: const Center(
        child: SizedBox.square(
          dimension: 24,
          child: CircularProgressIndicator(strokeWidth: 2),
        ),
      ),
    );
  }
}

class _ProductImagePlaceholder extends StatelessWidget {
  const _ProductImagePlaceholder();

  @override
  Widget build(BuildContext context) {
    return ColoredBox(
      color: Theme.of(context).colorScheme.surfaceContainerHighest,
      child: Center(
        child: Icon(
          Icons.image_not_supported_outlined,
          color: Theme.of(context).colorScheme.onSurfaceVariant,
        ),
      ),
    );
  }
}

class _CharityLogo extends StatelessWidget {
  final String orderId;
  final String charityId;
  final String imageUrl;

  const _CharityLogo({
    required this.orderId,
    required this.charityId,
    required this.imageUrl,
  });

  @override
  Widget build(BuildContext context) {
    final badge = Container(
      width: 44,
      height: 30,
      padding: const EdgeInsets.all(3),
      decoration: BoxDecoration(
        color: Theme.of(context).colorScheme.surface,
        borderRadius: BorderRadius.circular(5),
        border: Border.all(
          color: Theme.of(context).colorScheme.outlineVariant,
        ),
      ),
      child: imageUrl.trim().isEmpty
          ? Icon(
              Icons.volunteer_activism_outlined,
              size: 18,
              color: Theme.of(context).colorScheme.onSurfaceVariant,
            )
          : ImageProviderHelper.buildImage(
              imagePath: imageUrl,
              fit: BoxFit.contain,
              errorWidget: Icon(
                Icons.volunteer_activism_outlined,
                size: 18,
                color: Theme.of(context).colorScheme.onSurfaceVariant,
              ),
            ),
    );

    final validCharityId = CharityProfileArgs.safeIdentifier(charityId);
    if (validCharityId == null) {
      return ExcludeSemantics(child: badge);
    }

    return Semantics(
      button: true,
      label: AppStrings.charityProfileViewButton,
      child: GestureDetector(
        key: ValueKey('order-charity-logo-$orderId'),
        behavior: HitTestBehavior.opaque,
        onTap: () => NavigationProvider.openCharityProfileFromContext(
          context,
          CharityProfileArgs(
            charityId: validCharityId,
            charityImageUrl: imageUrl.trim().isEmpty ? null : imageUrl.trim(),
          ),
        ),
        child: ExcludeSemantics(child: badge),
      ),
    );
  }
}

class OrderStatusFormatter {
  const OrderStatusFormatter._();

  static String labelFor(OrderSummary order) {
    final backendLabel = order.deliveryLabel.trim();
    if (backendLabel.isNotEmpty) {
      return backendLabel;
    }

    final state = order.deliveryState.trim().toLowerCase().replaceAll(RegExp(r'[\s-]+'), '_');

    return switch (state) {
      'pending' || 'preparing' || 'processing' => 'Preparing',
      'dispatched' || 'shipped' || 'in_transit' => 'On the way',
      'out_for_delivery' => 'Out for delivery',
      'awaiting_collection' => 'Ready to collect',
      'delivered' => 'Delivered',
      'awaiting_confirmation' => AppStrings.myOrdersAwaitingConfirmation,
      'confirmed' => AppStrings.myOrdersConfirmed,
      'disputed' => AppStrings.myOrdersDisputed,
      'cancelled' || 'canceled' => 'Cancelled',
      'returned' => 'Returned',
      'refunded' => 'Refunded',
      _ => AppStrings.myOrdersStatusUnavailable,
    };
  }
}
