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
    this.isSwitchedImpactVisible,
    this.retryImpactVisibility,
    this.toggleSwitchImpactVisible,
  });

  final bool isSwitchedDark;
  final void Function(bool)? toggleSwitchDark;

  final bool isSwitchedHide;
  final void Function(bool)? toggleSwitchHide;

  final bool showImpactVisibilityToggle;
  final bool? isSwitchedImpactVisible;
  final VoidCallback? retryImpactVisibility;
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
          if (isSwitchedImpactVisible case final visible?)
            SwitchListTile.adaptive(
              title: Text(AppStrings.showImpactTrackerText),
              value: visible,
              onChanged: toggleSwitchImpactVisible,
              inactiveThumbColor: Theme.of(context).colorScheme.onSurfaceVariant,
            )
          else if (retryImpactVisibility != null)
            ListTile(
              title: Text(AppStrings.showImpactTrackerText),
              subtitle: Text(AppStrings.impactVisibilityLoadError),
              trailing: TextButton(
                onPressed: retryImpactVisibility,
                child: Text(AppStrings.retry),
              ),
            )
          else
            ListTile(
              title: Text(AppStrings.showImpactTrackerText),
              trailing: const SizedBox.square(
                dimension: 20,
                child: CircularProgressIndicator(strokeWidth: 2),
              ),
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
