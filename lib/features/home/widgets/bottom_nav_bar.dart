import 'package:cherry_mvp/core/config/app_images.dart';
import 'package:cherry_mvp/core/config/feature_flags.dart';
import 'package:cherry_mvp/features/search/widgets/search.dart';
import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import 'package:cherry_mvp/features/notifications/notifications_view_model.dart';

/// Footer item positions, shared by every screen that shows [CherryBottomNavBar].
class CherryNavIndices {
  const CherryNavIndices._();

  static const int home = 0;
  static const int discover = 1;
  static const int inbox = 2;
  static const int give = FeatureFlags.showInbox ? 3 : 2;
  static const int search = give + 1;
  static const int profile = give + (FeatureFlags.showSearchNavigation ? 2 : 1);
}

/// A reusable navigation bar widget that be use across the app.
class CherryBottomNavBar extends StatelessWidget {
  final int? selectedIndex;
  final Function(int) onItemSelected;
  final Color? selectedColor;
  final Color? unselectedColor;

  const CherryBottomNavBar({
    super.key,
    required this.selectedIndex,
    required this.onItemSelected,
    this.selectedColor,
    this.unselectedColor,
  });

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final selectedColor = this.selectedColor ?? Theme.of(context).colorScheme.primary;
    final unselectedColor = this.unselectedColor ?? Theme.of(context).colorScheme.onSurfaceVariant;
    final backgroundColor = isDark ? const Color(0xFF18181B) : const Color(0xFFFFF2F6);
    final hasSelectedTab = selectedIndex != null;
    final unreadCount = context.watch<NotificationsViewModel?>()?.unreadCount ?? 0;

    return DecoratedBox(
      decoration: BoxDecoration(
        borderRadius: const BorderRadius.only(
          bottomLeft: Radius.circular(40),
          bottomRight: Radius.circular(20),
        ),
        color: backgroundColor,
      ),
      child: BottomNavigationBar(
        currentIndex: hasSelectedTab ? selectedIndex! : CherryNavIndices.home,
        onTap: onItemSelected,
        type: BottomNavigationBarType.fixed,
        backgroundColor: Colors.transparent,
        selectedItemColor: hasSelectedTab ? selectedColor : unselectedColor,
        unselectedItemColor: unselectedColor,
        selectedFontSize: 12,
        unselectedFontSize: 12,
        showSelectedLabels: true,
        showUnselectedLabels: true,
        elevation: 0,
        items: [
          BottomNavigationBarItem(
            icon: Image.asset(
              AppImages.icHome,
              width: 24,
              height: 24,
              color: selectedIndex == CherryNavIndices.home ? selectedColor : unselectedColor,
            ),
            label: 'Home',
          ),
          BottomNavigationBarItem(
            icon: Icon(
              Icons.public_rounded,
              size: 24,
              color: selectedIndex == CherryNavIndices.discover ? selectedColor : unselectedColor,
            ),
            label: 'Discover',
          ),
          if (FeatureFlags.showInbox)
            BottomNavigationBarItem(
              icon: _InboxIcon(
                color: selectedIndex == CherryNavIndices.inbox ? selectedColor : unselectedColor,
                unreadCount: unreadCount,
              ),
              label: 'Inbox',
            ),
          BottomNavigationBarItem(
            icon: Image.asset(
              AppImages.icAdd,
              width: 24,
              height: 24,
              color: selectedIndex == CherryNavIndices.give ? selectedColor : unselectedColor,
            ),
            label: 'Give',
          ),
          if (FeatureFlags.showSearchNavigation) BottomNavigationBarItem(icon: Search(), label: 'Search'),
          BottomNavigationBarItem(
            icon: Image.asset(
              AppImages.icProfile,
              width: 24,
              height: 24,
              color: selectedIndex == CherryNavIndices.profile ? selectedColor : unselectedColor,
            ),
            label: 'Profile',
          ),
        ],
      ),
    );
  }
}

class _InboxIcon extends StatelessWidget {
  final Color color;
  final int unreadCount;

  const _InboxIcon({required this.color, required this.unreadCount});

  @override
  Widget build(BuildContext context) {
    return Stack(
      clipBehavior: Clip.none,
      children: [
        Image.asset(AppImages.icMessage, width: 24, height: 24, color: color),
        if (unreadCount > 0)
          Positioned(
            right: -8,
            top: -8,
            child: Container(
              constraints: const BoxConstraints(minWidth: 16, minHeight: 16),
              padding: const EdgeInsets.symmetric(horizontal: 4),
              decoration: BoxDecoration(
                color: Theme.of(context).colorScheme.primary,
                borderRadius: BorderRadius.circular(10),
              ),
              child: Text(
                unreadCount > 99 ? '99+' : '$unreadCount',
                textAlign: TextAlign.center,
                style: Theme.of(context).textTheme.labelSmall?.copyWith(
                  color: Theme.of(context).colorScheme.onPrimary,
                  fontSize: 9,
                ),
              ),
            ),
          ),
      ],
    );
  }
}
