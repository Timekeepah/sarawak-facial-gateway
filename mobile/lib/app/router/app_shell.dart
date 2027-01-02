import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';
import 'package:sfg_mobile/app/theme/app_colors.dart';
import 'package:sfg_mobile/app/theme/app_tokens.dart';
import 'package:sfg_mobile/core/widgets/sfg_svg.dart';

/// Responsive navigation shell: 76 dp white bottom bar below 600 dp with
/// SVG icons and 56x32 `#FFEDD5` active pill; labelled rail from 600 dp.
class AppShell extends StatelessWidget {
  const AppShell({super.key, required this.navigationShell});

  static const double railBreakpoint = 600;
  final StatefulNavigationShell navigationShell;

  void _onDestinationSelected(int index) {
    navigationShell.goBranch(
      index,
      initialLocation: index == navigationShell.currentIndex,
    );
  }

  @override
  Widget build(BuildContext context) {
    final tokens = context.tokens;
    final useRail = MediaQuery.sizeOf(context).width >= railBreakpoint;

    if (useRail) {
      return Scaffold(
        body: Row(
          children: [
            NavigationRail(
              key: const Key('app_nav_rail'),
              selectedIndex: navigationShell.currentIndex,
              onDestinationSelected: _onDestinationSelected,
              labelType: NavigationRailLabelType.all,
              destinations: const [
                NavigationRailDestination(
                  icon: SfgIcon('tab-home', size: 24, color: AppColors.slate),
                  selectedIcon: SfgIcon(
                    'tab-home',
                    size: 24,
                    color: AppColors.lintel,
                  ),
                  label: Text('Home'),
                ),
                NavigationRailDestination(
                  icon: SfgIcon('tab-kiosks', size: 24, color: AppColors.slate),
                  selectedIcon: SfgIcon(
                    'tab-kiosks',
                    size: 24,
                    color: AppColors.lintel,
                  ),
                  label: Text('Kiosks'),
                ),
                NavigationRailDestination(
                  icon: SfgIcon(
                    'tab-receipts',
                    size: 24,
                    color: AppColors.slate,
                  ),
                  selectedIcon: SfgIcon(
                    'tab-receipts',
                    size: 24,
                    color: AppColors.lintel,
                  ),
                  label: Text('Receipts'),
                ),
                NavigationRailDestination(
                  icon: SfgIcon(
                    'tab-profile',
                    size: 24,
                    color: AppColors.slate,
                  ),
                  selectedIcon: SfgIcon(
                    'tab-profile',
                    size: 24,
                    color: AppColors.lintel,
                  ),
                  label: Text('Profile'),
                ),
              ],
            ),
            const VerticalDivider(width: 1, color: AppColors.grey200),
            Expanded(child: navigationShell),
          ],
        ),
      );
    }

    return Scaffold(
      body: navigationShell,
      bottomNavigationBar: Container(
        decoration: const BoxDecoration(
          color: AppColors.paper,
          border: Border(top: BorderSide(color: AppColors.grey200)),
        ),
        child: NavigationBar(
          key: const Key('app_bottom_nav'),
          height: tokens.bottomBarHeight,
          backgroundColor: AppColors.paper,
          indicatorColor: AppColors.tint,
          selectedIndex: navigationShell.currentIndex,
          onDestinationSelected: _onDestinationSelected,
          destinations: const [
            NavigationDestination(
              icon: SfgIcon('tab-home', size: 24, color: AppColors.slate),
              selectedIcon: SfgIcon(
                'tab-home',
                size: 24,
                color: AppColors.lintel,
              ),
              label: 'Home',
            ),
            NavigationDestination(
              icon: SfgIcon('tab-kiosks', size: 24, color: AppColors.slate),
              selectedIcon: SfgIcon(
                'tab-kiosks',
                size: 24,
                color: AppColors.lintel,
              ),
              label: 'Kiosks',
            ),
            NavigationDestination(
              icon: SfgIcon('tab-receipts', size: 24, color: AppColors.slate),
              selectedIcon: SfgIcon(
                'tab-receipts',
                size: 24,
                color: AppColors.lintel,
              ),
              label: 'Receipts',
            ),
            NavigationDestination(
              icon: SfgIcon('tab-profile', size: 24, color: AppColors.slate),
              selectedIcon: SfgIcon(
                'tab-profile',
                size: 24,
                color: AppColors.lintel,
              ),
              label: 'Profile',
            ),
          ],
        ),
      ),
    );
  }
}
