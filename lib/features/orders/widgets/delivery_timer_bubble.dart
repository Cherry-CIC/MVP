import 'dart:async';

import 'package:cherry_mvp/core/config/app_colors.dart';
import 'package:cherry_mvp/features/orders/delivery_countdown.dart';
import 'package:flutter/material.dart';

enum DeliveryTimerPurpose { confirmation, collection }

enum DeliveryTimerUrgency { calm, standard, urgent }

class DeliveryTimerPalette {
  const DeliveryTimerPalette({
    required this.urgency,
    required this.gradientColors,
    required this.borderColor,
    required this.accentColor,
    required this.subtitleColor,
  });

  final DeliveryTimerUrgency urgency;
  final List<Color> gradientColors;
  final Color borderColor;
  final Color accentColor;
  final Color subtitleColor;
}

class DeliveryTimerBubble extends StatefulWidget {
  const DeliveryTimerBubble({
    super.key,
    required this.deadline,
    required this.onTap,
    required this.onExpired,
    this.now = DateTime.now,
    this.purpose = DeliveryTimerPurpose.confirmation,
  });

  final DateTime deadline;
  final DeliveryTimerPurpose purpose;
  final DateTime Function() now;
  final VoidCallback onTap;
  final VoidCallback onExpired;

  static DeliveryTimerUrgency urgencyFor(Duration remaining) {
    if (remaining > const Duration(hours: 24)) return DeliveryTimerUrgency.calm;
    if (remaining > const Duration(hours: 6)) return DeliveryTimerUrgency.standard;
    return DeliveryTimerUrgency.urgent;
  }

  static DeliveryTimerPalette paletteFor({
    required Duration remaining,
    required Brightness brightness,
    required ColorScheme scheme,
    required bool isCollection,
  }) {
    final isDark = brightness == Brightness.dark;
    final urgency = urgencyFor(remaining);
    final minutes = remaining.inMinutes.clamp(0, 72 * 60);

    if (isDark) {
      if (urgency == DeliveryTimerUrgency.calm) {
        // 24h..48h+ blends from neutral dark surface into emerald-mint dark tint.
        final t = ((minutes - 24 * 60) / (18 * 60)).clamp(0.0, 1.0);
        return DeliveryTimerPalette(
          urgency: urgency,
          gradientColors: [
            Color.lerp(const Color(0xFF262024), const Color(0xFF172C22), t)!,
            Color.lerp(const Color(0xFF1F3028), const Color(0xFF1E3F2F), t)!,
          ],
          borderColor: Color.lerp(const Color(0xFF385948), const Color(0xFF2F7A54), t)!,
          accentColor: Color.lerp(scheme.onPrimaryContainer, const Color(0xFF8EF0B5), t)!,
          subtitleColor: isCollection ? scheme.onSurfaceVariant : scheme.onSurface,
        );
      }

      if (urgency == DeliveryTimerUrgency.standard) {
        final t = ((24 * 60 - minutes) / (18 * 60)).clamp(0.0, 1.0);
        return DeliveryTimerPalette(
          urgency: urgency,
          gradientColors: [
            Color.lerp(scheme.surfaceContainerHigh, const Color(0xFF331C24), t)!,
            Color.lerp(scheme.surfaceContainerHigh, const Color(0xFF3F202B), t)!,
          ],
          borderColor: Color.lerp(scheme.outlineVariant, const Color(0xFF7A354B), t)!,
          accentColor: scheme.onPrimaryContainer,
          subtitleColor: isCollection ? scheme.onSurfaceVariant : scheme.onSurface,
        );
      }

      // Urgent (< 6h): deepens toward rich dark crimson as deadline approaches.
      final t = ((6 * 60 - minutes) / (6 * 60)).clamp(0.0, 1.0);
      return DeliveryTimerPalette(
        urgency: urgency,
        gradientColors: [
          Color.lerp(const Color(0xFF381A24), const Color(0xFF4D1424), t)!,
          Color.lerp(const Color(0xFF461D2B), const Color(0xFF63172C), t)!,
        ],
        borderColor: Color.lerp(const Color(0xFF943A56), const Color(0xFFD94B70), t)!,
        accentColor: Color.lerp(scheme.onPrimaryContainer, const Color(0xFFFFB8C6), t)!,
        subtitleColor: scheme.onSurface,
      );
    }

    // Light mode: maintains >= 5.5:1 foreground contrast across every stop.
    if (urgency == DeliveryTimerUrgency.calm) {
      // Matches @alnana1's blush-to-mint gradient pill above 24 hours.
      final t = ((minutes - 24 * 60) / (18 * 60)).clamp(0.25, 1.0);
      return DeliveryTimerPalette(
        urgency: urgency,
        gradientColors: [
          Color.lerp(AppColors.pinkBackground, const Color(0xFFECFDF3), t)!,
          Color.lerp(const Color(0xFFE6FAEE), const Color(0xFFCCF7DC), t)!,
        ],
        borderColor: Color.lerp(const Color(0xFFD1F0DC), const Color(0xFFA3E7BE), t)!,
        accentColor: AppColors.primaryAction,
        subtitleColor: isCollection ? scheme.onSurfaceVariant : scheme.onSurface,
      );
    }

    if (urgency == DeliveryTimerUrgency.standard) {
      final t = ((24 * 60 - minutes) / (18 * 60)).clamp(0.0, 1.0);
      return DeliveryTimerPalette(
        urgency: urgency,
        gradientColors: [
          AppColors.pinkBackground,
          Color.lerp(AppColors.pinkBackground, const Color(0xFFFFDFE8), t)!,
        ],
        borderColor: Color.lerp(const Color(0xFFFFD6E2), const Color(0xFFF9B4C7), t)!,
        accentColor: AppColors.primaryAction,
        subtitleColor: isCollection ? scheme.onSurfaceVariant : scheme.onSurface,
      );
    }

    // Urgent (< 6h): deepens from rose into urgent crimson tint toward deadline.
    final t = ((6 * 60 - minutes) / (6 * 60)).clamp(0.0, 1.0);
    return DeliveryTimerPalette(
      urgency: urgency,
      gradientColors: [
        Color.lerp(const Color(0xFFFFE3EA), const Color(0xFFFFCCD8), t)!,
        Color.lerp(const Color(0xFFFFD1DC), const Color(0xFFFFB3C4), t)!,
      ],
      borderColor: Color.lerp(const Color(0xFFF497B0), const Color(0xFFE05275), t)!,
      accentColor: Color.lerp(const Color(0xFFB30038), const Color(0xFF8A0024), t)!,
      subtitleColor: const Color(0xFF3B0A18),
    );
  }

  @override
  State<DeliveryTimerBubble> createState() => _DeliveryTimerBubbleState();
}

class _DeliveryTimerBubbleState extends State<DeliveryTimerBubble> {
  Timer? _timer;
  Duration get _remaining => widget.deadline.difference(widget.now());

  @override
  void initState() {
    super.initState();
    _scheduleTick();
  }

  @override
  void didUpdateWidget(DeliveryTimerBubble oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.deadline != widget.deadline) {
      _timer?.cancel();
      _scheduleTick();
    }
  }

  void _scheduleTick() {
    final remaining = _remaining;
    final delay = remaining < const Duration(seconds: 1) ? remaining : const Duration(seconds: 1);
    _timer = Timer(delay, () {
      setState(() {});
      if (_remaining <= Duration.zero) {
        widget.onExpired();
      } else {
        _scheduleTick();
      }
    });
  }

  @override
  void dispose() {
    _timer?.cancel();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final remaining = _remaining;
    if (remaining <= Duration.zero) return const SizedBox.shrink();

    final theme = Theme.of(context);
    final colours = theme.colorScheme;
    final isCollection = widget.purpose == DeliveryTimerPurpose.collection;
    final verb = isCollection ? 'collect' : 'confirm';
    final availableWidth = MediaQuery.sizeOf(context).width - MediaQuery.paddingOf(context).horizontal - 32;
    final palette = DeliveryTimerBubble.paletteFor(
      remaining: remaining,
      brightness: theme.brightness,
      scheme: colours,
      isCollection: isCollection,
    );

    return Semantics(
      button: true,
      label: '${isCollection ? 'Collection' : 'Delivery'} reminder, ${remaining.spokenCountdown} left to $verb',
      hint: isCollection ? 'Open collection details' : 'Open delivery details',
      child: Material(
        shape: const StadiumBorder(),
        color: Colors.transparent,
        elevation: isCollection ? 3 : 4,
        clipBehavior: Clip.antiAlias,
        child: Ink(
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(999),
            gradient: LinearGradient(
              begin: Alignment.centerLeft,
              end: Alignment.centerRight,
              colors: palette.gradientColors,
            ),
            border: Border.all(color: palette.borderColor),
          ),
          child: InkWell(
            customBorder: const StadiumBorder(),
            onTap: () {
              if (_remaining > Duration.zero) widget.onTap();
            },
            child: ExcludeSemantics(
              child: ConstrainedBox(
                constraints: BoxConstraints(
                  minHeight: isCollection ? 56 : 48,
                  // Scaffold offsets an end-floating control from the screen edge.
                  // Leave room for both margins when enlarged text needs to wrap.
                  maxWidth: availableWidth > 0 ? availableWidth : 0,
                ),
                child: Padding(
                  padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 5),
                  child: Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Icon(Icons.timer_outlined, size: isCollection ? 34 : 30, color: palette.accentColor),
                      const SizedBox(width: 6),
                      Flexible(
                        child: Column(
                          mainAxisSize: MainAxisSize.min,
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              remaining.countdownText,
                              style: theme.textTheme.titleMedium?.copyWith(
                                fontWeight: FontWeight.bold,
                                fontSize: isCollection ? 20 : null,
                                color: palette.accentColor,
                                fontFeatures: const [FontFeature.tabularFigures()],
                              ),
                            ),
                            Text(
                              'left to $verb',
                              style: theme.textTheme.bodySmall?.copyWith(color: palette.subtitleColor),
                            ),
                          ],
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}
