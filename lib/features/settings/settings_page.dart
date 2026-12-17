import 'package:cherry_mvp/core/config/config.dart';
import 'package:cherry_mvp/core/theme/theme_notifier.dart';
import 'package:cherry_mvp/core/utils/status.dart';
import 'package:cherry_mvp/features/impact/impact_view_model.dart';
import 'package:cherry_mvp/features/settings/widgets/settings_account.dart';
import 'package:cherry_mvp/features/settings/widgets/settings_footer.dart';
import 'package:cherry_mvp/features/settings/widgets/settings_personal.dart';
import 'package:cherry_mvp/features/settings/widgets/settings_shop.dart';
import 'package:cherry_mvp/features/settings/widgets/settings_support.dart';
import 'package:cherry_mvp/features/settings/widgets/settings_toggle_section.dart';
import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

class SettingsPage extends StatefulWidget {
  final bool? showImpactTracker;

  const SettingsPage({
    super.key,
    this.showImpactTracker,
  });

  @override
  SettingsPageState createState() => SettingsPageState();
}

class SettingsPageState extends State<SettingsPage> {
  bool isSwitchedHide = false;

  bool get _showImpactTracker =>
      widget.showImpactTracker ?? FeatureFlags.showImpactTracker;

  @override
  void initState() {
    super.initState();
    if (_showImpactTracker) {
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (mounted) {
          context.read<ImpactViewModel?>()?.ensureLoaded();
        }
      });
    }
  }

  void toggleSwitchDark(bool value) {
    context.read<ThemeNotifier>().toggleDark(value);
  }

  void toggleSwitchHide(bool value) {
    setState(() {
      isSwitchedHide = value;
    });
  }

  Future<void> toggleSwitchImpactVisible(bool value) async {
    final impactViewModel = context.read<ImpactViewModel?>();
    if (impactViewModel == null) {
      return;
    }

    final result = await impactViewModel.setVisibleOnProfile(value);
    if (!result.isSuccess && mounted) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(result.error ?? AppStrings.impactVisibilityUpdateError),
        ),
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    final themeNotifier = context.watch<ThemeNotifier>();
    final impactViewModel =
        _showImpactTracker ? context.watch<ImpactViewModel?>() : null;

    return Scaffold(
      body: CustomScrollView(
        slivers: [
          SliverAppBar(
            title: Text(AppStrings.settingsText),
            floating: true,
            snap: true,
          ),
          SettingsToggleSection(
            isSwitchedDark: themeNotifier.isDark,
            toggleSwitchDark: toggleSwitchDark,
            isSwitchedHide: isSwitchedHide,
            toggleSwitchHide: toggleSwitchHide,
            showImpactVisibilityToggle: impactViewModel != null,
            isSwitchedImpactVisible: impactViewModel?.status.type == StatusType.success
                ? impactViewModel?.visibleOnProfile
                : null,
            retryImpactVisibility: impactViewModel?.status.type == StatusType.failure
                ? impactViewModel?.ensureLoaded
                : null,
            toggleSwitchImpactVisible: impactViewModel == null ||
                    impactViewModel.isUpdatingVisibility
                ? null
                : toggleSwitchImpactVisible,
          ),
          SettingsSupport(),
          SettingsPersonal(),
          SettingsShop(),
          SettingsAccount(),
          SettingsFooter(),
          SliverPadding(
            padding: EdgeInsets.only(
              bottom: MediaQuery.of(context).padding.bottom + 16,
            ),
          ),
        ],
      ),
    );
  }
}
