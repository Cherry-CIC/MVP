import 'package:cherry_mvp/core/config/feature_flags.dart';
import 'package:flutter/material.dart';

/// Higher quality uses lighter greens in both themes.
class ProductQualityLabel extends StatelessWidget {
  const ProductQualityLabel(
    this.quality, {
    super.key,
    this.style,
    this.overflow,
  });

  final String quality;
  final TextStyle? style;
  final TextOverflow? overflow;

  static const colours = <String, Color>{
    'NEW': Color(0xFF4F7D24),
    'EXCELLENT': Color(0xFF38732C),
    'GOOD': Color(0xFF285E32),
    'FAIR': Color(0xFF204A30),
    'WORN': Color(0xFF19372A),
    'TEXTILES': Color(0xFF10251C),
  };

  static const darkColours = <String, Color>{
    'NEW': Color(0xFFBEF49E),
    'EXCELLENT': Color(0xFF98E5A1),
    'GOOD': Color(0xFF7CD5A2),
    'FAIR': Color(0xFF76C09C),
    'WORN': Color(0xFF80B49D),
    'TEXTILES': Color(0xFF91A99F),
  };

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final palette = theme.brightness == Brightness.dark ? darkColours : colours;
    final colour = palette[quality.trim().toUpperCase()];
    return Text(
      FeatureFlags.listingCategories && quality.toUpperCase() == 'TEXTILES' ? 'Textiles (for reuse)' : quality,
      overflow: overflow,
      style: (style ?? const TextStyle()).copyWith(
        color: colour ?? theme.colorScheme.onSurface,
      ),
    );
  }
}
