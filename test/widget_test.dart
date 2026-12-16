import 'package:flutter_test/flutter_test.dart';
import 'package:freight_engage_global_network/app.dart';
import 'package:freight_engage_global_network/core/widgets/app_header.dart';
import 'package:freight_engage_global_network/models/user_profile.dart';
import 'package:freight_engage_global_network/providers/profile_provider.dart';
import 'package:freight_engage_global_network/services/sales_repository.dart';
import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';

class _NonAdminSalesRepository extends SalesRepository {
  @override
  Future<UserProfile> fetchProfile() async {
    return const UserProfile(
      id: 'usr_002',
      name: 'Priya S',
      email: 'priya@saas.app',
      role: 'Sales Executive',
      companyName: 'SAAS',
      logoText: 'SAAS',
      isAdmin: false,
      permissions: [],
    );
  }
}

void main() {
  testWidgets(
    'Home dashboard shows date range filter, filtered leads, weekly lead review, calendar, and sliding follow-up history',
    (WidgetTester tester) async {
      tester.view.physicalSize = const Size(360, 800);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);

      await tester.pumpWidget(const SalesApp(initialAuthenticated: true));
      await tester.pumpAndSettle();

      // Header has Logo, Notification bell, and Profile avatar (without profile name text)
      final headerFinder = find.byType(AppHeader);
      expect(
        find.descendant(
          of: headerFinder,
          matching: find.textContaining('SAAS'),
        ),
        findsOneWidget,
      );
      expect(
        find.descendant(
          of: headerFinder,
          matching: find.byIcon(Icons.notifications_rounded),
        ),
        findsOneWidget,
      );
      expect(
        find.descendant(of: headerFinder, matching: find.byTooltip('Profile')),
        findsOneWidget,
      );
      expect(
        find.descendant(of: headerFinder, matching: find.text('Win Web')),
        findsNothing,
      );

      // Top Date Range Bar & Dashboard Overview KPIs
      expect(find.text('Selected Date Range'), findsOneWidget);
      expect(find.text('5 Leads'), findsOneWidget);
      expect(find.text('Dashboard Overview'), findsOneWidget);
      expect(find.text('Total Users'), findsOneWidget);
      expect(find.text('4 Users'), findsOneWidget);

      // Tap Top Date Range Bar -> Select 'Today' -> Apply -> opens Leads in Selected Dates sheet (2 Found)
      await tester.tap(find.text('Selected Date Range'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Today'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Apply Date Filter'));
      await tester.pumpAndSettle();

      expect(find.text('Leads in Selected Dates'), findsOneWidget);
      expect(find.text('PortZo Cargo Pvt Ltd'), findsOneWidget);
      expect(find.text('Global Trade Line'), findsOneWidget);
      await tester.tap(find.byTooltip('Close'));
      await tester.pumpAndSettle();
      expect(find.text('2 Leads'), findsOneWidget);

      // Scroll down to Lead Follow-Ups Calendar & Weekly Leads Review
      await tester.scrollUntilVisible(
        find.text('Lead Follow-Ups Calendar'),
        250,
        scrollable: find.byType(Scrollable).first,
      );
      expect(find.text('Lead Follow-Ups Calendar'), findsOneWidget);

      await tester.scrollUntilVisible(
        find.text('Weekly Leads Review'),
        250,
        scrollable: find.byType(Scrollable).first,
      );
      expect(find.text('Weekly Leads Review'), findsOneWidget);
      expect(find.text('Quick Links'), findsNothing);

      // Navigate to Follow-ups tab and test Lead Follow-Up List + sliding switch + filters
      await tester.tap(find.text('Follow-ups'));
      await tester.pumpAndSettle();
      expect(find.text('Lead Follow-Up List'), findsOneWidget);
      expect(find.text('Download'), findsOneWidget);
      expect(find.text('Start Date -> End Date'), findsOneWidget);
      expect(find.text('Follow-up Date'), findsOneWidget);
      expect(find.text('Reset Filters'), findsOneWidget);
      expect(find.text('My Follow-up History'), findsOneWidget);
      expect(find.text('My Team History'), findsOneWidget);
      expect(find.text('PortZo Cargo Pvt Ltd'), findsOneWidget);
      expect(find.text('Sea Freight (FCL)'), findsOneWidget);

      await tester.tap(find.text('My Team History'));
      await tester.pumpAndSettle();
      expect(find.text('Apex Freight Co'), findsOneWidget);
      expect(
        find.text('Client: Karthik • Followed By Priya S'),
        findsOneWidget,
      );

      // Filter by Company Name -> No data -> Reset Filters
      await tester.enterText(
        find.widgetWithText(TextField, 'Company Name'),
        'NoSuchCompany',
      );
      await tester.pumpAndSettle();
      expect(find.text('No data'), findsOneWidget);

      await tester.tap(find.text('Reset Filters'));
      await tester.pumpAndSettle();
      expect(find.text('Apex Freight Co'), findsOneWidget);
    },
  );

  testWidgets(
    'Admin user can Add, Edit, Search, and Delete employees in My Employees',
    (WidgetTester tester) async {
      tester.view.physicalSize = const Size(360, 800);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);

      await tester.pumpWidget(const SalesApp(initialAuthenticated: true));
      await tester.pumpAndSettle();

      // Navigate to Employee tab (Admin only)
      await tester.tap(find.text('Employee'));
      await tester.pumpAndSettle();
      expect(find.text('My Employees'), findsOneWidget);
      expect(find.text('win web'), findsOneWidget);
      expect(find.text('win@gmail.com'), findsOneWidget);
      expect(find.text('Active'), findsWidgets);
      expect(find.text('Inactive'), findsOneWidget);
      expect(find.text('Add Employee'), findsOneWidget);
      expect(find.text('Download'), findsOneWidget);

      // Toggle to Grid view and verify cards render cleanly
      await tester.tap(find.byTooltip('Grid view'));
      await tester.pumpAndSettle();
      expect(find.byType(GridView), findsOneWidget);
      expect(find.text('Arun Kumar'), findsOneWidget);

      // Tap Arun Kumar to open centered Details dialog with Call & Edit buttons
      await tester.ensureVisible(find.text('Arun Kumar'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Arun Kumar'));
      await tester.pumpAndSettle();
      final detailsDialog = find.byType(Dialog);
      expect(
        find.descendant(of: detailsDialog, matching: find.text('Call')),
        findsOneWidget,
      );
      expect(
        find.descendant(
          of: detailsDialog,
          matching: find.text('+91 97901 44556'),
        ),
        findsOneWidget,
      );
      expect(
        find.descendant(
          of: detailsDialog,
          matching: find.text('arun@saas.app'),
        ),
        findsOneWidget,
      );
      await tester.tap(find.byTooltip('Close'));
      await tester.pumpAndSettle();

      // Switch back to List view
      await tester.ensureVisible(find.byTooltip('List view'));
      await tester.pumpAndSettle();
      await tester.tap(find.byTooltip('List view'));
      await tester.pumpAndSettle();
      expect(find.byType(GridView), findsNothing);

      // Add a new employee
      await tester.tap(find.text('Add Employee'));
      await tester.pumpAndSettle();
      await tester.enterText(
        find.widgetWithText(TextFormField, 'First name *'),
        'Priya',
      );
      await tester.enterText(
        find.widgetWithText(TextFormField, 'Last name *'),
        'S',
      );
      await tester.enterText(
        find.widgetWithText(TextFormField, 'Email *'),
        'priya@gmail.com',
      );
      await tester.enterText(
        find.widgetWithText(TextFormField, 'Phone no.'),
        '9876543210',
      );
      await tester.tap(find.text('Save Employee'));
      await tester.pumpAndSettle();

      expect(find.text('Priya S'), findsOneWidget);
      expect(find.text('priya@gmail.com'), findsOneWidget);

      // Edit first employee (Priya S)
      await tester.tap(find.text('Edit').first);
      await tester.pumpAndSettle();
      await tester.enterText(
        find.widgetWithText(TextFormField, 'Last name *'),
        'Sharma',
      );
      await tester.tap(find.text('Save Changes'));
      await tester.pumpAndSettle();
      expect(find.text('Priya Sharma'), findsOneWidget);

      // Confirm no multi-select checkboxes exist on Employee screen
      expect(find.byType(Checkbox), findsNothing);

      // Delete Priya Sharma from the Edit Employee dialog
      await tester.tap(find.text('Edit').first);
      await tester.pumpAndSettle();
      await tester.tap(find.byTooltip('Delete Employee'));
      await tester.pumpAndSettle();
      await tester.tap(find.widgetWithText(ElevatedButton, 'Delete'));
      await tester.pumpAndSettle();
      expect(find.text('Priya Sharma'), findsNothing);
    },
  );

  testWidgets(
    'Non-admin user does not see Employee management in navigation',
    (WidgetTester tester) async {
      tester.view.physicalSize = const Size(360, 800);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);

      await tester.pumpWidget(
        SalesApp(
          repository: _NonAdminSalesRepository(),
          initialAuthenticated: true,
        ),
      );
      await tester.pumpAndSettle();

      // Confirm loaded profile is non-admin
      final ctx = tester.element(find.byType(AppHeader));
      expect(
        ctx.read<ProfileProvider>().profile.canManageEmployees,
        isFalse,
      );

      // Employee tab is hidden from BottomNavigationBar
      expect(find.text('Employee'), findsNothing);

      // Employee item is hidden from Drawer
      await tester.tap(find.text('More'));
      await tester.pumpAndSettle();
      expect(
        find.descendant(
          of: find.byType(Drawer),
          matching: find.text('Employee'),
        ),
        findsNothing,
      );
    },
  );

  testWidgets(
    'Leads screen displays Remarks, Created, Actions and supports Add/Edit/Delete lead form',
    (WidgetTester tester) async {
      tester.view.physicalSize = const Size(360, 800);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);

      await tester.pumpWidget(const SalesApp(initialAuthenticated: true));
      await tester.pumpAndSettle();

      // Navigate to Leads tab
      await tester.tap(find.text('Leads'));
      await tester.pumpAndSettle();
      expect(find.text('Add lead'), findsOneWidget);
      expect(find.text('Delete selected'), findsOneWidget);
      expect(find.text('Search leads...'), findsOneWidget);
      expect(find.text('PortZo Cargo Pvt Ltd'), findsOneWidget);

      // Open Add lead form
      await tester.tap(find.text('Add lead'));
      await tester.pumpAndSettle();
      expect(find.text('Scan visiting card'), findsOneWidget);

      // Enter Company, Contact, Email, Phone, Address, Remarks
      await tester.enterText(
        find.widgetWithText(TextFormField, 'Enter company name'),
        'BlueWave Shipping',
      );
      await tester.enterText(
        find.widgetWithText(TextFormField, 'Enter contact name'),
        'Ramesh K',
      );
      await tester.enterText(
        find.widgetWithText(TextFormField, 'Enter email address'),
        'ramesh@bluewave.com',
      );
      await tester.enterText(
        find.widgetWithText(TextFormField, 'Enter phone number'),
        '9876501234',
      );
      await tester.enterText(
        find.widgetWithText(TextFormField, 'Enter address'),
        'T. Nagar, Chennai',
      );
      await tester.enterText(
        find.widgetWithText(TextFormField, 'Enter remarks'),
        'Needs FCL quote tomorrow morning',
      );

      // Select Lead Level = High
      await tester.ensureVisible(find.text('High').last);
      await tester.tap(find.text('High').last);
      await tester.pumpAndSettle();

      // Pick Next Follow-up Date (defaults to today -> tap OK)
      await tester.ensureVisible(find.text('Select next follow-up date'));
      await tester.tap(find.text('Select next follow-up date'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('OK'));
      await tester.pumpAndSettle();

      // Enter Follow-up Notes
      await tester.ensureVisible(
        find.widgetWithText(TextFormField, 'Enter follow-up notes'),
      );
      await tester.enterText(
        find.widgetWithText(TextFormField, 'Enter follow-up notes'),
        'Confirm container pricing by 3 PM',
      );

      await tester.ensureVisible(find.text('Save Lead'));
      await tester.tap(find.text('Save Lead'));
      await tester.pumpAndSettle();

      // Verify new lead appears with Company, Lead Level, Remarks, Next Follow-up, Notes & Created
      expect(find.text('BlueWave Shipping'), findsOneWidget);
      expect(find.text('High'), findsWidgets);
      expect(find.textContaining('Needs FCL quote tomorrow morning'), findsOneWidget);
      expect(
        find.textContaining('Note: Confirm container pricing by 3 PM'),
        findsOneWidget,
      );
      expect(find.textContaining('Created:'), findsWidgets);

      // Use quick Follow-up dialog to update follow-up notes
      await tester.tap(find.text('Follow-up').first);
      await tester.pumpAndSettle();
      expect(find.text('Next Follow-up Date'), findsOneWidget);
      await tester.enterText(
        find.widgetWithText(TextField, 'Enter follow-up notes...'),
        'Client confirmed callback tomorrow',
      );
      await tester.tap(find.text('Save Follow-up'));
      await tester.pumpAndSettle();
      expect(
        find.textContaining('Note: Client confirmed callback tomorrow'),
        findsOneWidget,
      );

      // Edit the lead remark
      await tester.tap(find.text('Edit').first);
      await tester.pumpAndSettle();
      await tester.ensureVisible(
        find.widgetWithText(TextFormField, 'Enter remarks'),
      );
      await tester.enterText(
        find.widgetWithText(TextFormField, 'Enter remarks'),
        'Updated quote sent via email',
      );
      await tester.ensureVisible(find.text('Save Changes'));
      await tester.tap(find.text('Save Changes'));
      await tester.pumpAndSettle();
      expect(find.textContaining('Updated quote sent via email'), findsOneWidget);

      // Select checkbox and Delete selected
      await tester.tap(find.byType(Checkbox).at(1));
      await tester.pumpAndSettle();
      expect(find.text('Delete selected (1)'), findsOneWidget);
      await tester.tap(find.text('Delete selected (1)'));
      await tester.pumpAndSettle();
      await tester.tap(find.widgetWithText(ElevatedButton, 'Delete'));
      await tester.pumpAndSettle();
      expect(find.text('BlueWave Shipping'), findsNothing);
    },
  );

  testWidgets(
    'Login screen signs in, My Plan shows 3 plans, Payment shows methods & completes checkout, Sign Out logs out',
    (WidgetTester tester) async {
      tester.view.physicalSize = const Size(360, 800);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);

      await tester.pumpWidget(const SalesApp());
      await tester.pumpAndSettle();

      // App starts on LoginScreen
      expect(find.text('Welcome Back'), findsOneWidget);
      expect(find.text('Sign In'), findsOneWidget);
      await tester.tap(find.text('Sign In'));
      await tester.pumpAndSettle();

      // Lands on Dashboard
      expect(find.text('Dashboard Overview'), findsOneWidget);

      // Open Drawer -> My Plan
      await tester.tap(find.text('More'));
      await tester.pumpAndSettle();
      await tester.tap(
        find.descendant(
          of: find.byType(Drawer),
          matching: find.text('My Plan'),
        ),
      );
      await tester.pumpAndSettle();

      // Verify all 3 plans
      expect(find.text('Free Plan'), findsOneWidget);
      expect(find.text('Add up to 2 Persons'), findsOneWidget);

      await tester.scrollUntilVisible(
        find.text('Add up to 10 Persons'),
        200,
        scrollable: find.byType(Scrollable).first,
      );
      expect(find.text('Growth Plan'), findsOneWidget);
      expect(find.text('Add up to 10 Persons'), findsOneWidget);

      await tester.scrollUntilVisible(
        find.text('Choose AI Ultimate Plan'),
        250,
        scrollable: find.byType(Scrollable).first,
      );
      await tester.ensureVisible(find.text('Choose AI Ultimate Plan'));
      await tester.pumpAndSettle();
      expect(find.text('AI Ultimate Plan'), findsOneWidget);
      expect(find.text('Unlimited Persons'), findsOneWidget);
      expect(find.text('AI Visiting Card OCR Scanner'), findsOneWidget);

      // Tap Choose AI Ultimate Plan -> opens Payment screen
      await tester.tap(find.text('Choose AI Ultimate Plan'));
      await tester.pumpAndSettle();
      expect(find.text('Payment Methods'), findsOneWidget);
      expect(find.text('UPI'), findsOneWidget);
      expect(find.text('Credit / Debit Card'), findsOneWidget);
      expect(find.text('Net Banking'), findsOneWidget);

      // Switch to Credit / Debit Card and Pay
      await tester.tap(find.text('Credit / Debit Card'));
      await tester.pumpAndSettle();
      expect(find.text('Card Number (16 digits)'), findsOneWidget);

      await tester.scrollUntilVisible(
        find.text('Pay ₹2499/mo'),
        200,
        scrollable: find.byType(Scrollable).first,
      );
      await tester.ensureVisible(find.text('Pay ₹2499/mo'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Pay ₹2499/mo'));
      await tester.pumpAndSettle();
      expect(find.text('Payment Successful'), findsOneWidget);
      await tester.tap(find.text('Done'));
      await tester.pumpAndSettle();
      expect(find.text('Recent Transactions'), findsOneWidget);

      // Sign Out via Profile dialog returns to LoginScreen
      await tester.tap(find.byTooltip('Profile'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Sign Out'));
      await tester.pumpAndSettle();
      expect(find.text('Welcome Back'), findsOneWidget);
    },
  );
}
