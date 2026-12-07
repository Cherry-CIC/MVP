import 'package:flutter/material.dart';
import 'package:cherry_mvp/core/config/feature_flags.dart';
import 'package:cherry_mvp/core/config/app_strings.dart';
import 'package:cherry_mvp/core/utils/image_provider_helper.dart';
import 'package:cherry_mvp/features/charity_page/charity_model.dart';

class CharityCard extends StatefulWidget {
  const CharityCard({
    super.key,
    required this.charity,
    this.pickerDescription,
  });
  final Charity charity;
  final String? pickerDescription;

  @override
  CharityCardState createState() => CharityCardState();
}

class CharityCardState extends State<CharityCard> {
  @override
  Widget build(BuildContext context) {
    return Column(
      children: [
        Container(
          padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 16),
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Container(
                decoration: BoxDecoration(
                  color: Theme.of(context).scaffoldBackgroundColor,
                  borderRadius: BorderRadius.circular(12),
                  boxShadow: [
                    BoxShadow(
                      color: Colors.black.withValues(alpha: .08),
                      blurRadius: 8,
                      offset: const Offset(0, 2),
                    ),
                  ],
                ),
                child: widget.charity.imageUrl.isNotEmpty
                    ? ImageProviderHelper.buildImage(
                        imagePath: widget.charity.imageUrl,
                        height: 80,
                        width: 80,
                        borderRadius: BorderRadius.circular(12),
                      )
                    : SizedBox(height: 80, width: 80),
              ),
              const SizedBox(width: 15),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      widget.charity.name,
                      style: Theme.of(context).textTheme.titleSmall,
                    ),
                    Text(
                      widget.pickerDescription ??
                          widget.charity.description ??
                          AppStrings.charityDescription,
                      style: Theme.of(context).textTheme.bodySmall?.copyWith(
                        color: Theme.of(context).colorScheme.onSurfaceVariant,
                      ),
                      maxLines: widget.pickerDescription == null ? 3 : null,
                      overflow: widget.pickerDescription == null
                          ? TextOverflow.ellipsis
                          : TextOverflow.visible,
                      softWrap: true,
                    ),
                    if (FeatureFlags.showDeferredControls)
                      Padding(
                        padding: const EdgeInsets.only(right: 10),
                        child: InkWell(
                          onTap: () {},
                          child: Text(
                            AppStrings.seeMore,
                            style: Theme.of(context).textTheme.labelMedium?.copyWith(
                              color: Theme.of(context).colorScheme.primary,
                            ),
                          ),
                        ),
                      ),
                  ],
                ),
              ),
            ],
          ),
        ),
        Padding(
          padding: EdgeInsets.symmetric(horizontal: 10, vertical: 12),
          child: Divider(
            color: Theme.of(context).colorScheme.shadow.withValues(alpha: 0.15),
          ),
        ),
      ],
    );
  }
}
