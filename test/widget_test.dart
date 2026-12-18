import 'dart:convert';

import 'package:flutter_test/flutter_test.dart';
import 'package:freight_engage_global_network/app.dart';
import 'package:freight_engage_global_network/core/constants/app_colors.dart';
import 'package:freight_engage_global_network/core/widgets/app_dot_loader.dart';
import 'package:freight_engage_global_network/core/widgets/app_header.dart';
import 'package:freight_engage_global_network/core/widgets/app_svg_icon.dart';
import 'package:freight_engage_global_network/models/lead_form_field_model.dart';
import 'package:freight_engage_global_network/models/user_profile.dart';
import 'package:freight_engage_global_network/providers/profile_provider.dart';
import 'package:freight_engage_global_network/services/api_client.dart';
import 'package:freight_engage_global_network/services/sales_repository.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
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
      companyName: 'SalesPro',
      logoText: 'SalesPro',
      isAdmin: false,
      permissions: [],
    );
  }
}

Future<void> _openDrawerAndTap(WidgetTester tester, String label) async {
  await tester.tap(find.text('More'));
  await tester.pumpAndSettle();
  await tester.tap(
    find.descendant(
      of: find.byType(Drawer),
      matching: find.text(label),
    ),
  );
  await tester.pumpAndSettle();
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

      // Header has Logo (Sales + Pro), Notification bell, and Profile avatar (without profile name text)
      final headerFinder = find.byType(AppHeader);
      expect(
        find.descendant(
          of: headerFinder,
          matching: find.text('Sales'),
        ),
        findsOneWidget,
      );
      expect(
        find.descendant(
          of: headerFinder,
          matching: find.text('Pro'),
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

      // BottomNavigationBar uses SVG icons; Drawer hides bottom-bar items and uses SVG icons
      expect(find.byType(NavigationBar), findsOneWidget);
      expect(
        find.descendant(
          of: find.byType(NavigationBar),
          matching: find.byType(AppSvgIcon),
        ),
        findsNWidgets(5),
      );
      expect(find.byTooltip('Back'), findsNothing);
      await tester.tap(find.text('More'));
      await tester.pumpAndSettle();
      expect(
        find.descendant(of: find.byType(Drawer), matching: find.text('Dashboard')),
        findsNothing,
      );
      expect(
        find.descendant(of: find.byType(Drawer), matching: find.text('Leads')),
        findsNothing,
      );
      expect(
        find.descendant(
          of: find.byType(Drawer),
          matching: find.text('My Followup History'),
        ),
        findsNothing,
      );
      expect(
        find.descendant(of: find.byType(Drawer), matching: find.text('Employee')),
        findsNothing,
      );
      await tester.tap(find.byTooltip('Close menu'));
      await tester.pumpAndSettle();

      // Scroll down to Lead Follow-Ups Calendar & Weekly Leads Review
      await tester.scrollUntilVisible(
        find.text('Lead Follow-Ups Calendar'),
        250,
        scrollable: find.byType(Scrollable).first,
      );
      expect(find.text('Lead Follow-Ups Calendar'), findsOneWidget);

      // Long press today's date on the calendar to inspect tasks & pending items
      final todayDay = '${DateTime.now().day}';
      await tester.longPress(find.text(todayDay).last);
      await tester.pumpAndSettle();
      expect(find.textContaining('Tasks on '), findsOneWidget);
      expect(find.textContaining('Pending'), findsWidgets);
      await tester.tap(find.byTooltip('Close'));
      await tester.pumpAndSettle();

      await tester.scrollUntilVisible(
        find.text('Weekly Leads Review'),
        250,
        scrollable: find.byType(Scrollable).first,
      );
      expect(find.text('Weekly Leads Review'), findsOneWidget);
      expect(find.text('Quick Links'), findsNothing);

      // Navigate via Bottom Bar to Follow-ups and test Calendar filter toggle + Apply + sliding switch
      await tester.tap(find.text('Follow-ups'));
      await tester.pumpAndSettle();
      expect(find.byTooltip('Back'), findsNothing);
      expect(find.text('Lead Follow-Up List'), findsOneWidget);
      expect(find.text('Download'), findsOneWidget);
      expect(find.byTooltip('Filter follow-ups'), findsOneWidget);
      // Filters are hidden by default until Calendar icon is tapped
      expect(find.text('Start Date -> End Date'), findsNothing);
      expect(find.text('Follow-up Date'), findsNothing);
      expect(find.text('Reset Filters'), findsNothing);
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
      // South Coast Shipping (fu_203) is past due & Pending -> Overdue badge shown
      expect(find.text('Overdue'), findsOneWidget);

      // Tap Calendar icon next to Download -> shows filters below -> enter Company Name -> Apply -> No data
      await tester.tap(find.byTooltip('Filter follow-ups'));
      await tester.pumpAndSettle();
      expect(find.text('Start Date -> End Date'), findsOneWidget);
      expect(find.text('Follow-up Date'), findsOneWidget);
      expect(find.text('Reset Filters'), findsOneWidget);
      expect(find.text('Apply'), findsOneWidget);

      await tester.enterText(
        find.widgetWithText(TextField, 'Company Name'),
        'NoSuchCompany',
      );
      await tester.pumpAndSettle();
      await tester.tap(find.text('Apply'));
      await tester.pumpAndSettle();
      expect(find.text('No data'), findsOneWidget);
      expect(find.text('Start Date -> End Date'), findsNothing);

      // Re-open filters via Calendar icon -> Reset Filters -> data shows again
      await tester.tap(find.byTooltip('Filter follow-ups'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Reset Filters'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Apply'));
      await tester.pumpAndSettle();
      expect(find.text('Apex Freight Co'), findsOneWidget);

      // Navigate via Drawer to My Team Followup -> Back button appears -> tap Back returns
      await _openDrawerAndTap(tester, 'My Team Followup');
      expect(find.byTooltip('Back'), findsOneWidget);
      await tester.tap(find.byTooltip('Back'));
      await tester.pumpAndSettle();
      expect(find.text('Lead Follow-Up List'), findsOneWidget);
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

      // Navigate to Employee tab via Bottom Bar (Admin only)
      await tester.tap(find.text('Employee'));
      await tester.pumpAndSettle();
      expect(find.text('My Employees'), findsOneWidget);
      expect(find.text('win web'), findsOneWidget);
      expect(find.text('win@gmail.com'), findsOneWidget);
      expect(find.text('Active'), findsWidgets);
      expect(find.text('Inactive'), findsOneWidget);
      expect(find.text('Add Employee'), findsOneWidget);
      expect(find.text('Download'), findsOneWidget);

      // Grid view only (no List toggle, no pagination < 1 >)
      expect(find.byType(GridView), findsOneWidget);
      expect(find.byTooltip('List view'), findsNothing);
      expect(find.byTooltip('Grid view'), findsNothing);
      expect(find.byTooltip('Previous page'), findsNothing);
      expect(find.byTooltip('Next page'), findsNothing);
      expect(find.text('Arun Kumar'), findsOneWidget);

      // Tap Arun Kumar to open full-screen Employee Details with Call & Edit buttons
      await tester.ensureVisible(find.text('Arun Kumar'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Arun Kumar'));
      await tester.pumpAndSettle();
      expect(find.byType(Dialog), findsNothing);
      expect(find.text('Employee Details'), findsOneWidget);
      expect(find.text('Call'), findsOneWidget);
      expect(find.text('+91 97901 44556'), findsOneWidget);
      expect(find.text('arun@saas.app'), findsOneWidget);
      await tester.tap(find.byTooltip('Back'));
      await tester.pumpAndSettle();

      // Add a new employee with photo upload option & full form fields
      await tester.tap(find.text('Add Employee'));
      await tester.pumpAndSettle();
      expect(find.text('Upload Photo'), findsOneWidget);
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
      await tester.enterText(
        find.widgetWithText(TextFormField, 'Department'),
        'Sea Freight',
      );
      await tester.ensureVisible(find.text('Save Employee'));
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
      await tester.ensureVisible(find.text('Save Changes'));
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

      // Tap Meena Devi -> toggle Active to Inactive -> Share her Lead & Follow-up to win web
      await tester.tap(find.text('Meena Devi'));
      await tester.pumpAndSettle();
      expect(find.text('1 Lead(s), 1 Follow-up(s)'), findsOneWidget);
      expect(find.text('Share Tasks (2)'), findsOneWidget);

      await tester.tap(find.byType(Switch));
      await tester.pumpAndSettle();
      expect(find.text('Share Tasks & Deactivate'), findsOneWidget);
      await tester.tap(find.text('Share Tasks & Set Inactive'));
      await tester.pumpAndSettle();

      // Details screen updates live: Meena Devi now has 0 tasks and Inactive badge
      expect(find.text('0 Lead(s), 0 Follow-up(s)'), findsOneWidget);
      expect(find.text('Inactive'), findsOneWidget);
      await tester.tap(find.byTooltip('Back'));
      await tester.pumpAndSettle();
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
    'Leads screen shows clean analytical cards without checkboxes, and tapping a lead opens Follow-up, Reschedule, Edit, and Delete',
    (WidgetTester tester) async {
      tester.view.physicalSize = const Size(360, 800);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);

      await tester.pumpWidget(const SalesApp(initialAuthenticated: true));
      await tester.pumpAndSettle();

      // Navigate to Leads via Bottom Bar
      await tester.tap(find.text('Leads'));
      await tester.pumpAndSettle();
      expect(find.text('Add lead'), findsOneWidget);
      expect(find.text('Delete selected'), findsNothing);
      expect(find.byType(Checkbox), findsNothing);
      expect(find.text('Search leads...'), findsOneWidget);
      expect(find.text('PortZo Cargo Pvt Ltd'), findsOneWidget);

      await tester.scrollUntilVisible(
        find.text('Overdue'),
        250,
        scrollable: find.byType(Scrollable).first,
      );
      expect(find.text('Overdue'), findsOneWidget);
      await tester.scrollUntilVisible(
        find.text('Add lead'),
        -250,
        scrollable: find.byType(Scrollable).first,
      );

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

      // Verify new lead appears cleanly
      expect(find.text('BlueWave Shipping'), findsOneWidget);
      expect(find.text('High'), findsWidgets);
      expect(
        find.textContaining('Needs FCL quote tomorrow morning'),
        findsOneWidget,
      );
      expect(
        find.textContaining('Note: Confirm container pricing by 3 PM'),
        findsOneWidget,
      );
      expect(find.textContaining('Created:'), findsWidgets);

      // Tap the lead card to open full-screen Lead Details & Actions page
      ScaffoldMessenger.of(tester.element(find.text('BlueWave Shipping')))
          .clearSnackBars();
      await tester.pumpAndSettle();
      await tester.tap(find.text('BlueWave Shipping'));
      await tester.pumpAndSettle();
      expect(find.byType(Dialog), findsNothing);
      expect(find.text('Lead Details'), findsOneWidget);
      expect(find.text('Follow-up'), findsOneWidget);
      expect(find.text('Reschedule'), findsOneWidget);
      expect(find.text('Edit Lead'), findsOneWidget);

      // Tap Follow-up -> opens Follow-up Form with Date, Time & Notes
      await tester.ensureVisible(find.text('Follow-up'));
      await tester.tap(find.text('Follow-up'));
      await tester.pumpAndSettle();
      expect(find.text('Follow-up Form'), findsOneWidget);
      expect(find.text('Follow-up Date *'), findsOneWidget);
      expect(find.text('Follow-up Time *'), findsOneWidget);
      await tester.enterText(
        find.widgetWithText(TextFormField, 'Enter follow-up notes...'),
        'Client confirmed callback tomorrow',
      );
      await tester.tap(find.text('Save Follow-up'));
      await tester.pumpAndSettle();
      expect(
        find.text('Client confirmed callback tomorrow'),
        findsOneWidget,
      );

      // Tap Reschedule -> opens Reschedule Follow-up Form with Date, Time & Notes
      await tester.tap(find.text('Reschedule'));
      await tester.pumpAndSettle();
      expect(find.text('Reschedule Follow-up'), findsOneWidget);
      expect(find.text('Follow-up Date *'), findsOneWidget);
      expect(find.text('Follow-up Time *'), findsOneWidget);
      await tester.enterText(
        find.widgetWithText(TextFormField, 'Enter follow-up notes...'),
        'Rescheduled for 4 PM call',
      );
      await tester.tap(find.text('Save Reschedule'));
      await tester.pumpAndSettle();
      expect(find.text('Rescheduled for 4 PM call'), findsOneWidget);

      // Tap Edit Lead -> update remarks -> Save Changes
      ScaffoldMessenger.of(tester.element(find.text('Edit Lead')))
          .clearSnackBars();
      await tester.pumpAndSettle();
      await tester.ensureVisible(find.text('Edit Lead'));
      await tester.tap(find.text('Edit Lead'));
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

      // Delete right from Lead Details screen
      await tester.tap(find.byTooltip('Delete lead'));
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

      final mockClient = MockClient((request) async {
        expect(
          request.url.toString(),
          'https://crm.freightengage.com/auth/jwt/create/',
        );
        expect(request.method, 'POST');
        final payload = jsonDecode(request.body) as Map<String, dynamic>;
        expect(payload['email'], 'win@gmail.com');
        expect(payload['password'], '123456');
        return http.Response(
          jsonEncode({
            'access': 'jwt_access_token_123',
            'refresh': 'jwt_refresh_token_456',
          }),
          200,
        );
      });
      final repo = SalesRepository(
        apiClient: ApiClient(client: mockClient),
      );

      await tester.pumpWidget(SalesApp(repository: repo));
      await tester.pumpAndSettle();

      // App starts on LoginScreen
      expect(find.text('Welcome Back'), findsOneWidget);
      expect(find.text('Sign In'), findsOneWidget);
      await tester.tap(find.text('Sign In'));
      await tester.pumpAndSettle();

      // Tokens stored and Authorization header ready
      expect(repo.accessToken, 'jwt_access_token_123');
      expect(repo.refreshToken, 'jwt_refresh_token_456');
      expect(
        repo.authHeaders['Authorization'],
        'Bearer jwt_access_token_123',
      );

      // Lands on Dashboard
      expect(find.text('Dashboard Overview'), findsOneWidget);

      // Open Drawer -> My Plan (Back button shown for Drawer-opened screen)
      await _openDrawerAndTap(tester, 'My Plan');
      expect(find.byTooltip('Back'), findsOneWidget);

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

      // Open Full-Screen Profile -> verify My Details, Edit (Mobile disabled + TL approval), and Sign Out
      await tester.tap(find.byTooltip('Profile'));
      await tester.pumpAndSettle();
      expect(find.text('My Profile'), findsOneWidget);
      expect(find.text('My Details'), findsOneWidget);
      expect(find.text('Upload Photo'), findsOneWidget);

      // Edit Profile -> verify Mobile field is disabled -> submit changes for TL Approval
      await tester.tap(find.text('Edit Profile'));
      await tester.pumpAndSettle();
      final mobileField = tester.widget<TextFormField>(
        find.widgetWithText(TextFormField, '+91 98401 00001'),
      );
      expect(mobileField.enabled, isFalse);

      await tester.enterText(
        find.widgetWithText(TextFormField, 'Win Web'),
        'Win Web Updated',
      );
      await tester.ensureVisible(find.text('Submit for TL Approval'));
      await tester.tap(find.text('Submit for TL Approval'));
      await tester.pumpAndSettle();
      expect(find.text('Pending TL Approval'), findsOneWidget);

      // Dismiss SnackBar, scroll down to Sign Out and log out
      await tester.pump(const Duration(seconds: 5));
      await tester.pumpAndSettle();
      await tester.scrollUntilVisible(
        find.text('Sign Out'),
        300,
        scrollable: find.byType(Scrollable).first,
      );
      await tester.ensureVisible(find.text('Sign Out'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Sign Out'));
      await tester.pumpAndSettle();
      expect(find.text('Welcome Back'), findsOneWidget);
      expect(repo.accessToken, isNull);
      expect(repo.refreshToken, isNull);
    },
  );

  testWidgets(
    'Lead Settings Form fields creates Text and Number fields that render, validate, and submit in Add lead',
    (WidgetTester tester) async {
      tester.view.physicalSize = const Size(420, 900);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);

      await tester.pumpWidget(const SalesApp(initialAuthenticated: true));
      await tester.pumpAndSettle();

      // Open Drawer -> Lead Settings -> Form fields
      await tester.tap(find.text('More'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Lead Settings'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Form fields'));
      await tester.pumpAndSettle();
      expect(find.byTooltip('Back'), findsOneWidget);

      expect(find.text('Lead form fields'), findsOneWidget);
      expect(find.text('Add field'), findsOneWidget);

      // Create a required Text field under group "Property details"
      await tester.tap(find.text('Add field'));
      await tester.pumpAndSettle();
      expect(find.text('Create field'), findsOneWidget);

      await tester.enterText(
        find.widgetWithText(TextFormField, 'e.g. First name'),
        'Property type',
      );
      await tester.enterText(
        find.widgetWithText(TextFormField, 'e.g. Others'),
        'Property details',
      );
      await tester.tap(find.byType(DropdownButtonFormField<LeadFieldAnswerType>));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Text (Short text answer)').last);
      await tester.pumpAndSettle();

      // Enable "Must be filled when creating a lead" (first Switch in dialog)
      await tester.tap(find.byType(Switch).first);
      await tester.pumpAndSettle();

      await tester.tap(find.text('Create field'));
      await tester.pumpAndSettle();
      expect(find.text('Property type'), findsOneWidget);

      // Create a Number field under same group "Property details"
      await tester.tap(find.text('Add field'));
      await tester.pumpAndSettle();
      await tester.enterText(
        find.widgetWithText(TextFormField, 'e.g. First name'),
        'Budget',
      );
      await tester.enterText(
        find.widgetWithText(TextFormField, 'e.g. Others'),
        'Property details',
      );
      await tester.tap(find.byType(DropdownButtonFormField<LeadFieldAnswerType>));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Number (Numeric value)').last);
      await tester.pumpAndSettle();
      await tester.tap(find.text('Create field'));
      await tester.pumpAndSettle();
      expect(find.text('Budget'), findsOneWidget);

      // Go to Leads via Bottom Bar -> Add lead -> verify dynamic fields appear grouped & validate
      await tester.tap(find.text('Leads'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Add lead'));
      await tester.pumpAndSettle();

      await tester.enterText(
        find.widgetWithText(TextFormField, 'Enter company name'),
        'Metro Cargo Ltd',
      );
      await tester.enterText(
        find.widgetWithText(TextFormField, 'Enter contact name'),
        'Senthil',
      );
      await tester.enterText(
        find.widgetWithText(TextFormField, 'Enter phone number'),
        '9840011223',
      );

      // Scroll to dynamic group and test Number validation + required Text validation
      await tester.ensureVisible(find.text('Property details'));
      await tester.pumpAndSettle();
      expect(find.text('Property details'), findsOneWidget);

      await tester.enterText(
        find.widgetWithText(TextFormField, 'Enter Budget'),
        'abc',
      );
      await tester.ensureVisible(find.text('Save Lead'));
      await tester.tap(find.text('Save Lead'));
      await tester.pumpAndSettle();

      expect(find.text('Property type is required'), findsOneWidget);
      expect(find.text('Enter a valid number for Budget'), findsOneWidget);

      // Fill valid Text and Number values and submit
      await tester.ensureVisible(
        find.widgetWithText(TextFormField, 'Enter Property type'),
      );
      await tester.enterText(
        find.widgetWithText(TextFormField, 'Enter Property type'),
        'Warehouse',
      );
      await tester.enterText(
        find.widgetWithText(TextFormField, 'Enter Budget'),
        '250000',
      );
      await tester.ensureVisible(find.text('Save Lead'));
      await tester.tap(find.text('Save Lead'));
      await tester.pumpAndSettle();

      // Open the saved lead and verify custom fields are stored & displayed
      expect(find.text('Metro Cargo Ltd'), findsOneWidget);
      await tester.tap(find.text('Metro Cargo Ltd'));
      await tester.pumpAndSettle();
      expect(find.text('Additional Form Fields'), findsOneWidget);
      expect(find.text('Property type'), findsOneWidget);
      expect(find.text('Warehouse'), findsOneWidget);
      expect(find.text('Budget'), findsOneWidget);
      expect(find.text('250000'), findsOneWidget);
    },
  );

  testWidgets(
    'My Team History sends reminders to Followed By person for incomplete follow-ups only',
    (WidgetTester tester) async {
      tester.view.physicalSize = const Size(420, 900);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);

      await tester.pumpWidget(const SalesApp(initialAuthenticated: true));
      await tester.pumpAndSettle();

      // Navigate via Drawer to My Team Followup (shows Back button)
      await _openDrawerAndTap(tester, 'My Team Followup');
      expect(find.byTooltip('Back'), findsOneWidget);

      // 3 incomplete team follow-ups (South Coast Shipping [Overdue], Apex Freight Co, Horizon Supply Chain)
      // Oceanic Movers is Completed so it has no Send Reminder button.
      expect(find.text('3 incomplete team follow-ups'), findsOneWidget);
      expect(find.text('Remind All'), findsOneWidget);
      expect(find.text('Overdue'), findsOneWidget);
      expect(find.text('Send Reminder'), findsWidgets);

      // Send reminder for Apex Freight Co (Followed By Priya S)
      final apexCard = find.byKey(const ValueKey('followup_card_fu_204'));
      await tester.ensureVisible(apexCard);
      await tester.pumpAndSettle();
      await tester.tap(
        find.descendant(
          of: apexCard,
          matching: find.text('Send Reminder'),
        ),
      );
      await tester.pumpAndSettle();
      expect(
        find.text('Reminder sent to Priya S for Apex Freight Co'),
        findsOneWidget,
      );
      expect(find.text('Reminder sent (1)'), findsOneWidget);
      expect(find.text('Resend Reminder'), findsOneWidget);

      // Scroll down to Oceanic Movers (Completed) -> no Send Reminder on completed card
      final oceanicCard = find.byKey(const ValueKey('followup_card_fu_205'));
      await tester.scrollUntilVisible(
        oceanicCard,
        200,
        scrollable: find.byType(Scrollable).last,
      );
      expect(
        find.descendant(of: oceanicCard, matching: find.text('Send Reminder')),
        findsNothing,
      );

      // Open full-screen Follow-up Details -> type note -> close via Back safely (no controller dispose crash)
      await tester.ensureVisible(apexCard);
      await tester.pumpAndSettle();
      await tester.tap(find.text('Apex Freight Co'));
      await tester.pumpAndSettle();
      expect(find.byType(Dialog), findsNothing);
      expect(find.text('Follow-up Details'), findsOneWidget);
      await tester.enterText(
        find.widgetWithText(
          TextField,
          'Reminder message for Priya S (optional)',
        ),
        'Please call today',
      );
      await tester.pumpAndSettle();
      await tester.tap(find.byTooltip('Back').last);
      await tester.pumpAndSettle();
      expect(find.text('Lead Follow-Up List'), findsOneWidget);

      // Verify Full-Screen Notifications records the reminder sent to Priya S
      await tester.tap(find.byIcon(Icons.notifications_rounded));
      await tester.pumpAndSettle();
      expect(find.byType(Dialog), findsNothing);
      expect(find.text('Notifications'), findsOneWidget);
      expect(
        find.text('Follow-Up Reminder Sent to Priya S'),
        findsOneWidget,
      );
    },
  );

  testWidgets(
    'Mobile User Mapping selects Parent, assigns multiple users across branches, and allows assigning already-mapped users to another parent',
    (WidgetTester tester) async {
      tester.view.physicalSize = const Size(420, 900);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);

      await tester.pumpWidget(const SalesApp(initialAuthenticated: true));
      await tester.pumpAndSettle();

      // Open Drawer -> Mapping
      await _openDrawerAndTap(tester, 'Mapping');
      expect(find.text('User Mapping'), findsOneWidget);
      expect(find.text('Add Mapping'), findsOneWidget);

      // Add Mapping for Parent "win web" across All Branches
      await tester.tap(find.text('Add Mapping'));
      await tester.pumpAndSettle();
      expect(find.text('Select Parent User'), findsOneWidget);

      await tester.tap(find.byType(DropdownButtonFormField<String>));
      await tester.pumpAndSettle();
      await tester.tap(find.text('win web (Branch 1)').last);
      await tester.pumpAndSettle();

      // Assign Meena Devi and Arun Kumar via quick assign
      await tester.tap(find.byTooltip('Assign user').first);
      await tester.pumpAndSettle();
      await tester.tap(find.byTooltip('Assign user').first);
      await tester.pumpAndSettle();

      expect(find.text('Mapped Users (2)'), findsOneWidget);
      await tester.tap(find.text('Save Mapping (2)'));
      await tester.pumpAndSettle();

      expect(find.text('Parent • 2 Mapped Users'), findsOneWidget);
      expect(find.text('Meena Devi (Branch 1)'), findsOneWidget);
      expect(find.text('Arun Kumar (Branch 2)'), findsOneWidget);

      // Add another Mapping for Parent "Meena Devi" -> Arun Kumar (already mapped) is still assignable!
      await tester.tap(find.text('Add Mapping'));
      await tester.pumpAndSettle();
      await tester.tap(find.byType(DropdownButtonFormField<String>));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Meena Devi (Branch 1)').last);
      await tester.pumpAndSettle();

      expect(
        find.textContaining('Also mapped to win web'),
        findsOneWidget,
      );
      await tester.tap(find.byTooltip('Assign user').last);
      await tester.pumpAndSettle();
      ScaffoldMessenger.of(tester.element(find.text('Save Mapping (1)')))
          .clearSnackBars();
      await tester.pumpAndSettle();
      await tester.tap(find.text('Save Mapping (1)'));
      await tester.pumpAndSettle();

      expect(find.text('Parent • 1 Mapped User'), findsOneWidget);
    },
  );

  testWidgets(
    'AppDotLoader renders three animated dots using brand colors',
    (WidgetTester tester) async {
      await tester.pumpWidget(
        const MaterialApp(
          home: Scaffold(
            body: Center(child: AppDotLoader()),
          ),
        ),
      );
      await tester.pump(const Duration(milliseconds: 200));

      final dotContainers = tester.widgetList<Container>(
        find.descendant(
          of: find.byType(AppDotLoader),
          matching: find.byType(Container),
        ),
      ).toList();

      expect(dotContainers.length, 3);
      final colors = dotContainers
          .map((c) => (c.decoration! as BoxDecoration).color)
          .toList();
      expect(colors, [
        AppColors.growthGreen,
        AppColors.teal,
        AppColors.royalBlue,
      ]);

      await tester.pump(const Duration(milliseconds: 450));
      expect(find.byType(AppDotLoader), findsOneWidget);
    },
  );

  testWidgets(
    'ApiClient attaches Authorization header, refreshes token on 401, and LoginScreen shows error on invalid credentials',
    (WidgetTester tester) async {
      var getCount = 0;
      final apiClient = ApiClient(
        client: MockClient((request) async {
          if (request.url.path == '/auth/jwt/create/') {
            final body = jsonDecode(request.body) as Map<String, dynamic>;
            if (body['password'] == 'wrong') {
              return http.Response(
                jsonEncode({
                  'detail': 'No active account found with the given credentials',
                }),
                401,
              );
            }
            return http.Response(
              jsonEncode({
                'access': 'initial_access',
                'refresh': 'refresh_tok',
              }),
              200,
            );
          }
          if (request.url.path == '/auth/jwt/refresh/') {
            final body = jsonDecode(request.body) as Map<String, dynamic>;
            expect(body['refresh'], 'refresh_tok');
            return http.Response(
              jsonEncode({'access': 'refreshed_access'}),
              200,
            );
          }
          if (request.url.path == '/leads/') {
            getCount++;
            if (getCount == 1) {
              expect(request.headers['Authorization'], 'Bearer initial_access');
              return http.Response('Unauthorized', 401);
            }
            expect(request.headers['Authorization'], 'Bearer refreshed_access');
            return http.Response('[]', 200);
          }
          return http.Response('Not found', 404);
        }),
      );

      // Test login + authenticated header + auto-refresh on 401
      final tokens = await apiClient.login(
        email: 'user@freightengage.com',
        password: 'secret',
      );
      expect(tokens.accessToken, 'initial_access');
      expect(tokens.refreshToken, 'refresh_tok');

      final leadsResp = await apiClient.get('/leads/');
      expect(leadsResp.statusCode, 200);
      expect(getCount, 2);
      expect(apiClient.accessToken, 'refreshed_access');

      // Test LoginScreen error display on 401
      tester.view.physicalSize = const Size(360, 800);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);

      await tester.pumpWidget(
        SalesApp(repository: SalesRepository(apiClient: apiClient)),
      );
      await tester.pumpAndSettle();

      await tester.enterText(
        find.widgetWithText(TextFormField, 'Enter your password'),
        'wrong',
      );
      await tester.tap(find.text('Sign In'));
      await tester.pumpAndSettle();

      expect(
        find.text('No active account found with the given credentials'),
        findsOneWidget,
      );
      expect(find.text('Welcome Back'), findsOneWidget);
    },
  );
}
