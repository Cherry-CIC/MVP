import 'dart:core';
import 'package:flutter/material.dart';
import 'package:cherry_mvp/core/config/config.dart';

class SettingsToggleSection extends StatelessWidget {
  const SettingsToggleSection({
    super.key,
    required this.isSwitchedDark,
    required this.toggleSwitchDark,
    required this.isSwitchedHide,
    required this.toggleSwitchHide,
    this.showImpactVisibilityToggle = false,
    this.isSwitchedImpactVisible = true,
    this.toggleSwitchImpactVisible,
  });

  final bool isSwitchedDark;
  final void Function(bool)? toggleSwitchDark;

  final bool isSwitchedHide;
  final void Function(bool)? toggleSwitchHide;

  final bool showImpactVisibilityToggle;
  final bool isSwitchedImpactVisible;
  final void Function(bool)? toggleSwitchImpactVisible;

  @override
  Widget build(BuildContext context) {
    return SliverList.list(
      children: [
        SwitchListTile.adaptive(
          title: Text(AppStrings.darkModeText),
          value: isSwitchedDark,
          onChanged: toggleSwitchDark,
          inactiveThumbColor: Theme.of(context).colorScheme.onSurfaceVariant,
        ),
        if (showImpactVisibilityToggle) ...[
          const Divider(height: 1),
          SwitchListTile.adaptive(
            title: Text(AppStrings.showImpactTrackerText),
            value: isSwitchedImpactVisible,
            onChanged: toggleSwitchImpactVisible,
            inactiveThumbColor: Theme.of(context).colorScheme.onSurfaceVariant,
          ),
        ],
        if (FeatureFlags.showDeferredControls) ...[
          Divider(height: 1),
          SwitchListTile.adaptive(
            title: Text(AppStrings.listListingsText),
            value: isSwitchedHide,
            onChanged: toggleSwitchHide,
            inactiveThumbColor: Theme.of(context).colorScheme.onSurfaceVariant,
          ),
        ],
      ],
    );
  }
}
