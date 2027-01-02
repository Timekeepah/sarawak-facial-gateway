import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:sfg_mobile/app/app.dart';
import 'package:sfg_mobile/app/app_dependencies.dart';
import 'package:sfg_mobile/app/config/app_config.dart';

import '../helpers/fake_tile_provider.dart';

void main() {
  testWidgets(
    'navigates across auth, dashboard, tabs, receipts, notifications, and logout',
    (WidgetTester tester) async {
      final dependencies = AppDependencies.fake(
        const AppConfig(
          supabaseUrl: '',
          supabasePublishableKey: '',
          faceApiBaseUrl: '',
          environment: 'test',
        ),
      );
      addTearDown(dependencies.dispose);

      await tester.pumpWidget(
        SfgApp(dependencies: dependencies, mapTileProvider: FakeTileProvider()),
      );
      await tester.pumpAndSettle();

      // Unauthenticated users start at Welcome -> Login.
      expect(find.byKey(const Key('welcome_login_button')), findsOneWidget);
      await tester.tap(find.byKey(const Key('welcome_login_button')));
      await tester.pumpAndSettle();

      // Sign in with synthetic demo credentials.
      await tester.enterText(
        find.byKey(const Key('login_ic_field')),
        '000000-00-0001',
      );
      await tester.enterText(
        find.byKey(const Key('login_password_field')),
        'demo-pass',
      );
      final loginButton = find.byKey(const Key('login_submit_button'));
      await tester.ensureVisible(loginButton);
      await tester.tap(loginButton);
      await tester.pumpAndSettle();

      // Dashboard renders and reacts to top-up sheet.
      expect(find.text('MYR 245.50'), findsOneWidget);
      final topUpButton = find.byKey(const Key('dashboard_topup_button'));
      await tester.ensureVisible(topUpButton);
      await tester.tap(topUpButton);
      await tester.pumpAndSettle();
      await tester.tap(find.byKey(const Key('topup_preset_20')));
      await tester.pumpAndSettle();
      final confirmTopUp = find.byKey(const Key('topup_confirm_button'));
      await tester.ensureVisible(confirmTopUp);
      await tester.tap(confirmTopUp);
      await tester.pumpAndSettle();
      expect(find.text('MYR 265.50'), findsOneWidget);

      // Open notifications route from dashboard app bar.
      await tester.tap(find.byKey(const Key('dashboard_notifications_button')));
      await tester.pumpAndSettle();
      expect(
        find.text('Payment of MYR 14.50 at Demo Waterfront Kiosk'),
        findsOneWidget,
      );
      await tester.pageBack();
      await tester.pumpAndSettle();

      // Switch to Kiosks tab.
      await tester.tap(find.text('Kiosks'));
      await tester.pumpAndSettle();
      expect(find.text('Kiosks'), findsWidgets);
      expect(find.text('Demo Waterfront Kiosk'), findsWidgets);

      // Switch to Receipts tab and open receipt detail route.
      await tester.tap(find.text('Receipts'));
      await tester.pumpAndSettle();
      final receiptItem = find.byKey(const Key('receipt_item_rcp-001'));
      expect(receiptItem, findsOneWidget);
      await tester.ensureVisible(receiptItem);
      await tester.tap(receiptItem);
      await tester.pumpAndSettle();
      expect(find.text('Balance after'), findsOneWidget);
      expect(find.text('SFG-DEMO-1001'), findsOneWidget);
      expect(find.byKey(const Key('app_bottom_nav')), findsNothing);

      // Detail pages have no tab bar: go back before switching to Profile.
      await tester.pageBack();
      await tester.pumpAndSettle();

      // Switch to Profile tab and sign out back to Login.
      await tester.tap(find.text('Profile'));
      await tester.pumpAndSettle();
      expect(find.text('Demo Citizen'), findsOneWidget);
      final signOutButton = find.byKey(const Key('profile_signout_button'));
      await tester.ensureVisible(signOutButton);
      await tester.tap(signOutButton);
      await tester.pumpAndSettle();
      expect(find.byKey(const Key('login_submit_button')), findsOneWidget);
    },
  );
}
