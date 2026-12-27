import 'dart:convert';
import 'dart:typed_data';

import 'package:flutter_test/flutter_test.dart';
import 'package:freight_engage_global_network/app.dart';
import 'package:freight_engage_global_network/core/constants/app_colors.dart';
import 'package:freight_engage_global_network/core/widgets/app_dot_loader.dart';
import 'package:freight_engage_global_network/core/widgets/app_header.dart';
import 'package:freight_engage_global_network/core/widgets/app_svg_icon.dart';
import 'package:freight_engage_global_network/models/lead_form_field_model.dart';
import 'package:freight_engage_global_network/models/lead_model.dart';
import 'package:freight_engage_global_network/models/user_profile.dart';
import 'package:freight_engage_global_network/providers/profile_provider.dart';
import 'package:freight_engage_global_network/services/api_client.dart';
import 'package:freight_engage_global_network/services/auth_session_storage.dart';
import 'package:freight_engage_global_network/services/location_service.dart';
import 'package:freight_engage_global_network/services/sales_repository.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';
import 'package:shared_preferences/shared_preferences.dart';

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
  setUp(() {
    LocationService.testOverride = () async => const LocationFetchResult(
          errorMessage: 'Location unavailable',
        );
  });

  tearDown(() {
    LocationService.testOverride = null;
  });

  testWidgets(
    'Home dashboard shows date range filter, filtered leads, weekly lead review, calendar, and sliding follow-up history',
    (WidgetTester tester) async {
      tester.view.physicalSize = const Size(360, 800);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);

      final now = DateTime.now();
      final todayIso = DateTime(now.year, now.month, now.day, 10)
          .toUtc()
          .toIso8601String();
      final apiClient = ApiClient(
        client: MockClient((request) async {
          if (request.url.path == '/dashboard/stats/') {
            return http.Response(
              jsonEncode({
                'total_leads': 5,
                'monthly_leads': 5,
                'weekly_leads': 3,
                'daily_leads': 2,
                'today_followups': 1,
                'leads_per_day': [
                  {'day': todayIso, 'count': 2},
                ],
                'total_users': 4,
                'active_users': 3,
                'scope': 'client',
                'followups_calendar': {
                  'today': [
                    {
                      'id': 1,
                      'followup_type': 'call',
                      'subject': 'Follow up today',
                      'remarks': 'Call back with quotation',
                      'record_status': 'pending',
                      'calendar_date': todayIso,
                      'calendar_status': 'pending',
                      'is_overdue': false,
                      'lead': {
                        'id': 1,
                        'name': 'Aravind',
                        'company_name': 'PortZo Cargo Pvt Ltd',
                        'phone': '9840111223',
                      },
                      'owner': {
                        'id': 2,
                        'email': 'win@gmail.com',
                        'first_name': 'Win',
                        'last_name': 'Web',
                        'is_self': true,
                        'is_team_member': false,
                      },
                    },
                  ],
                  'missed': [],
                  'upcoming': [],
                  'summary': {
                    'today_count': 1,
                    'missed_count': 0,
                    'upcoming_count': 0,
                  },
                },
                'delegated_leads_count': 0,
                'transferred_leads_count': 0,
              }),
              200,
            );
          }
          if (request.url.path == '/leads/') {
            return http.Response(
              jsonEncode([
                {
                  'id': 1,
                  'company_name': 'PortZo Cargo Pvt Ltd',
                  'name': 'Aravind',
                  'phone': '9840111223',
                  'status': 'qualified',
                  'created_at': todayIso,
                },
                {
                  'id': 2,
                  'company_name': 'Global Trade Line',
                  'name': 'Meena',
                  'phone': '9840233445',
                  'status': 'new',
                  'created_at': todayIso,
                },
                {
                  'id': 3,
                  'company_name': 'Apex Freight Co',
                  'name': 'Karthik',
                  'phone': '9884055667',
                  'status': 'contacted',
                  'created_at': now
                      .subtract(const Duration(days: 1))
                      .toUtc()
                      .toIso8601String(),
                },
                {
                  'id': 4,
                  'company_name': 'Oceanic Movers',
                  'name': 'Suresh',
                  'phone': '9790177889',
                  'status': 'won',
                  'created_at': now
                      .subtract(const Duration(days: 2))
                      .toUtc()
                      .toIso8601String(),
                },
                {
                  'id': 5,
                  'company_name': 'South Coast Shipping',
                  'name': 'Lakshmi',
                  'phone': '9444199001',
                  'status': 'qualified',
                  'created_at': now
                      .subtract(const Duration(days: 4))
                      .toUtc()
                      .toIso8601String(),
                },
              ]),
              200,
            );
          }
          return http.Response('[]', 200);
        }),
      )..setTokens(
          accessToken: 'dash_ui_access',
          refreshToken: 'dash_ui_refresh',
        );

      await tester.pumpWidget(
        SalesApp(
          repository: SalesRepository(apiClient: apiClient),
          initialAuthenticated: true,
        ),
      );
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
      await tester.tap(
        find.descendant(
          of: find.byType(Dialog),
          matching: find.text('Today'),
        ),
      );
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
      await tester.ensureVisible(find.text(todayDay).last);
      await tester.pumpAndSettle();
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
      await tester.scrollUntilVisible(
        find.text('Save Changes'),
        200,
        scrollable: find.byType(Scrollable).first,
      );
      await tester.ensureVisible(find.text('Save Changes'));
      await tester.pumpAndSettle();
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
        find.text('Search leads...'),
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
      expect(find.text('Reschedule'), findsNothing);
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
      await tester.ensureVisible(find.text('Save Follow-up'));
      await tester.tap(find.text('Save Follow-up'));
      await tester.pumpAndSettle();
      expect(
        find.text('Client confirmed callback tomorrow'),
        findsOneWidget,
      );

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
      await tester.scrollUntilVisible(
        find.text('Save Changes'),
        200,
        scrollable: find.byType(Scrollable).first,
      );
      await tester.ensureVisible(find.text('Save Changes'));
      await tester.pumpAndSettle();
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
        if (request.url.path == '/auth/users/me/') {
          expect(
            request.headers['Authorization'],
            'Bearer jwt_access_token_123',
          );
          if (request.method == 'PATCH') {
            expect(
              request.headers['content-type']?.toLowerCase(),
              startsWith('multipart/form-data'),
            );
            return http.Response(
              jsonEncode({
                'id': 1,
                'email': 'win@gmail.com',
                'phone': '9999999999',
                'first_name': 'John',
                'last_name': 'Web',
                'profile_picture': null,
                'is_active': true,
                'is_staff': true,
                'is_superuser': false,
                'groups': [1],
                'group_names': ['Admin'],
                'client': 'SalesPro',
              }),
              200,
            );
          }
          expect(request.method, 'GET');
          return http.Response(
            jsonEncode({
              'id': 1,
              'email': 'win@gmail.com',
              'phone': '+91 98401 00001',
              'first_name': 'Win',
              'last_name': 'Web',
              'profile_picture': null,
              'is_active': true,
              'is_staff': true,
              'is_superuser': false,
              'groups': [1],
              'group_names': ['Admin'],
              'client': 'SalesPro',
            }),
            200,
          );
        }
        if (request.url.path == '/auth/jwt/create/') {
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
        }
        if (request.url.path == '/leads/') {
          expect(request.method, 'GET');
          expect(
            request.headers['Authorization'],
            'Bearer jwt_access_token_123',
          );
          return http.Response(
            jsonEncode([
              {
                'id': 'ld_api_1',
                'company_name': 'PortZo Cargo Pvt Ltd',
                'contact_name': 'Aravind',
                'phone': '+91 98401 11223',
                'status': 'new',
                'lead_level': 'High',
                'source': 'Website',
                'created_at': DateTime.now().toIso8601String(),
              },
            ]),
            200,
          );
        }
        return http.Response('Not found', 404);
      });
      final repo = SalesRepository(
        apiClient: ApiClient(client: mockClient),
      );

      await tester.pumpWidget(SalesApp(repository: repo));
      await tester.pumpAndSettle();

      // App starts on LoginScreen without Admin/Staff quick login buttons
      expect(find.text('Welcome Back'), findsOneWidget);
      expect(find.text('Sign In'), findsOneWidget);
      expect(find.text('Quick Role Login'), findsNothing);
      expect(find.text('Admin Login'), findsNothing);
      expect(find.text('Staff Login'), findsNothing);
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
      expect(find.text('Upload Photo'), findsNothing);
      expect(find.text('Change Photo'), findsNothing);

      // Edit Profile -> update First Name & Phone via multipart PATCH /auth/users/me/
      await tester.tap(find.text('Edit Profile'));
      await tester.pumpAndSettle();
      expect(find.text('Select Picture'), findsOneWidget);
      await tester.enterText(
        find.widgetWithText(TextFormField, 'Enter first name'),
        'John',
      );
      await tester.enterText(
        find.widgetWithText(TextFormField, 'Enter phone number'),
        '9999999999',
      );
      await tester.scrollUntilVisible(
        find.text('Save Changes'),
        200,
        scrollable: find.byType(Scrollable).first,
      );
      await tester.ensureVisible(find.text('Save Changes'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Save Changes'));
      await tester.pumpAndSettle();
      expect(find.text('Profile updated successfully'), findsOneWidget);
      expect(find.text('John Web'), findsWidgets);
      expect(find.text('9999999999'), findsOneWidget);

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
      final reminderField = find.widgetWithText(
        TextField,
        'Reminder message for Priya S (optional)',
      );
      await tester.scrollUntilVisible(
        reminderField,
        200,
        scrollable: find.byType(Scrollable).last,
      );
      await tester.enterText(reminderField, 'Please call today');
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

  testWidgets(
    'Reset Password sends OTP via POST /auth/users/reset_password/, confirms reset via POST /password-reset/confirm/, and returns to LoginScreen',
    (WidgetTester tester) async {
      var sendOtpCount = 0;
      var confirmCount = 0;
      String? lastAuthHeader;
      String? lastEmail;
      String? lastOtp;
      Map<String, dynamic>? lastConfirmBody;

      final apiClient = ApiClient(
        client: MockClient((request) async {
          expect(request.method, 'POST');
          lastAuthHeader = request.headers['Authorization'];
          final body = jsonDecode(request.body) as Map<String, dynamic>;

          if (request.url.toString() ==
              'https://crm.freightengage.com/auth/users/reset_password/') {
            lastEmail = body['email'] as String?;
            sendOtpCount++;
            if (lastEmail == 'missing@example.com') {
              return http.Response(
                jsonEncode({
                  'email': ['User with given email does not exist.'],
                }),
                400,
              );
            }
            return http.Response(
              jsonEncode({
                'status': 'success',
                'message': 'OTP sent to your email.',
                'email': lastEmail,
                'expires_in_seconds': 600,
              }),
              200,
            );
          }

          if (request.url.toString() ==
              'https://crm.freightengage.com/password-reset/confirm/') {
            lastEmail = body['email'] as String?;
            lastOtp = body['otp'] as String?;
            lastConfirmBody = body;
            confirmCount++;
            if (lastOtp != '123456') {
              return http.Response(
                jsonEncode({'detail': 'Invalid or expired OTP.'}),
                400,
              );
            }
            return http.Response('', 204);
          }

          return http.Response('Not found', 404);
        }),
      );

      tester.view.physicalSize = const Size(360, 800);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);

      await tester.pumpWidget(
        SalesApp(repository: SalesRepository(apiClient: apiClient)),
      );
      await tester.pumpAndSettle();

      // Open Reset Password screen from LoginScreen
      expect(find.text('Reset Password'), findsOneWidget);
      await tester.tap(find.text('Reset Password'));
      await tester.pumpAndSettle();

      // No "Have Reset UID & Token?" link
      expect(
        find.text('Have Reset UID & Token? Set New Password'),
        findsNothing,
      );
      // Pre-filled with login screen email
      expect(find.text('win@gmail.com'), findsOneWidget);

      // Validation check on invalid email
      await tester.enterText(
        find.widgetWithText(TextFormField, 'Enter your registered email'),
        'not-an-email',
      );
      await tester.tap(find.text('Send Reset OTP'));
      await tester.pumpAndSettle();
      expect(find.text('Enter a valid email address'), findsOneWidget);
      expect(sendOtpCount, 0);

      // Server error check
      await tester.enterText(
        find.widgetWithText(TextFormField, 'Enter your registered email'),
        'missing@example.com',
      );
      await tester.tap(find.text('Send Reset OTP'));
      await tester.pumpAndSettle();
      expect(sendOtpCount, 1);
      expect(lastAuthHeader, isNull);
      expect(
        find.text('User with given email does not exist.'),
        findsOneWidget,
      );

      // Successful Send Reset OTP -> Verify Your Email (OTP step)
      await tester.enterText(
        find.widgetWithText(TextFormField, 'Enter your registered email'),
        'client@example.com',
      );
      await tester.tap(find.text('Send Reset OTP'));
      await tester.pumpAndSettle();

      expect(sendOtpCount, 2);
      expect(lastEmail, 'client@example.com');
      expect(lastAuthHeader, isNull);
      expect(find.text('Set New Password'), findsOneWidget);
      expect(find.text('client@example.com'), findsOneWidget);
      expect(find.text('Expires in 10:00'), findsOneWidget);
      expect(
        find.text('Have Reset UID & Token? Set New Password'),
        findsNothing,
      );

      // Resend OTP calls /auth/users/reset_password/ again
      await tester.ensureVisible(find.text('Resend OTP'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Resend OTP'));
      await tester.pumpAndSettle();
      expect(sendOtpCount, 3);
      ScaffoldMessenger.of(tester.element(find.text('Submit')))
          .clearSnackBars();
      await tester.pumpAndSettle();

      // Invalid OTP length validation
      await tester.enterText(
        find.widgetWithText(TextFormField, 'Enter 6-digit OTP'),
        '123',
      );
      await tester.enterText(
        find.widgetWithText(TextFormField, 'Enter new password'),
        'NewPassword123',
      );
      await tester.enterText(
        find.widgetWithText(TextFormField, 'Re-enter new password'),
        'NewPassword123',
      );
      await tester.ensureVisible(find.text('Submit'));
      await tester.tap(find.text('Submit'));
      await tester.pumpAndSettle();
      expect(find.text('Enter a valid 6-digit OTP'), findsOneWidget);
      expect(confirmCount, 0);

      // Mismatch validation on new_password & re_new_password
      await tester.enterText(
        find.widgetWithText(TextFormField, 'Enter 6-digit OTP'),
        '000000',
      );
      await tester.enterText(
        find.widgetWithText(TextFormField, 'Re-enter new password'),
        'Mismatch123',
      );
      await tester.ensureVisible(find.text('Submit'));
      await tester.tap(find.text('Submit'));
      await tester.pumpAndSettle();
      expect(find.text('Passwords do not match'), findsOneWidget);
      expect(confirmCount, 0);

      // Wrong OTP shows API error from POST /password-reset/confirm/
      await tester.enterText(
        find.widgetWithText(TextFormField, 'Re-enter new password'),
        'NewPassword123',
      );
      await tester.ensureVisible(find.text('Submit'));
      await tester.tap(find.text('Submit'));
      await tester.pumpAndSettle();
      expect(confirmCount, 1);
      expect(lastEmail, 'client@example.com');
      expect(lastOtp, '000000');
      expect(lastAuthHeader, isNull);
      expect(find.text('Invalid or expired OTP.'), findsOneWidget);

      // Valid OTP & password resets password via POST /password-reset/confirm/ and returns to LoginScreen
      await tester.enterText(
        find.widgetWithText(TextFormField, 'Enter 6-digit OTP'),
        '123456',
      );
      await tester.ensureVisible(find.text('Submit'));
      await tester.tap(find.text('Submit'));
      await tester.pumpAndSettle();

      expect(confirmCount, 2);
      expect(lastAuthHeader, isNull);
      expect(lastConfirmBody, {
        'email': 'client@example.com',
        'otp': '123456',
        'new_password': 'NewPassword123',
      });
      expect(find.text('Welcome Back'), findsOneWidget);
      expect(
        find.text('Password reset successful. Please sign in.'),
        findsOneWidget,
      );
      expect(find.text('client@example.com'), findsOneWidget);
    },
  );

  testWidgets(
    'Profile Change Password calls POST /auth/users/set_password/ with Authorization header and password payload',
    (WidgetTester tester) async {
      var requestCount = 0;
      String? lastAuthHeader;
      Map<String, dynamic>? lastBody;

      final apiClient = ApiClient(
        client: MockClient((request) async {
          if (request.url.toString() ==
              'https://crm.freightengage.com/auth/users/me/') {
            expect(request.method, 'GET');
            expect(request.headers['Authorization'], 'Bearer access_tok_abc');
            return http.Response(
              jsonEncode({
                'id': 7,
                'email': 'win@gmail.com',
                'phone': '+91 98401 00001',
                'first_name': 'Win',
                'last_name': 'Web',
                'profile_picture': null,
                'is_active': true,
                'is_staff': true,
                'is_superuser': false,
                'groups': [1],
                'group_names': ['Admin'],
                'client': 'SalesPro',
              }),
              200,
            );
          }
          if (request.url.toString() ==
              'https://crm.freightengage.com/auth/users/set_password/') {
            expect(request.method, 'POST');
            lastAuthHeader = request.headers['Authorization'];
            lastBody = jsonDecode(request.body) as Map<String, dynamic>;
            requestCount++;
            if (lastBody!['current_password'] == 'WrongPass123') {
              return http.Response(
                jsonEncode({
                  'current_password': ['Invalid password.'],
                }),
                400,
              );
            }
            return http.Response('', 204);
          }
          return http.Response('Not found', 404);
        }),
      );
      apiClient.setTokens(
        accessToken: 'access_tok_abc',
        refreshToken: 'refresh_tok_xyz',
      );

      tester.view.physicalSize = const Size(360, 800);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);

      await tester.pumpWidget(
        SalesApp(
          repository: SalesRepository(apiClient: apiClient),
          initialAuthenticated: true,
        ),
      );
      await tester.pumpAndSettle();

      // Open Profile -> scroll to Change Password -> tap
      await tester.tap(find.byTooltip('Profile'));
      await tester.pumpAndSettle();
      await tester.scrollUntilVisible(
        find.text('Change Password'),
        200,
        scrollable: find.byType(Scrollable).first,
      );
      await tester.ensureVisible(find.text('Change Password'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Change Password'));
      await tester.pumpAndSettle();
      expect(find.text('Update Your Password'), findsOneWidget);

      // Mismatched confirm password validation
      await tester.enterText(
        find.widgetWithText(TextFormField, 'Enter current password'),
        'OldPassword123',
      );
      await tester.enterText(
        find.widgetWithText(TextFormField, 'Enter new password'),
        'NewPassword123',
      );
      await tester.enterText(
        find.widgetWithText(TextFormField, 'Re-enter new password'),
        'Different123',
      );
      await tester.ensureVisible(find.text('Update Password'));
      await tester.tap(find.text('Update Password'));
      await tester.pumpAndSettle();
      expect(find.text('Passwords do not match'), findsOneWidget);
      expect(requestCount, 0);

      // Wrong current password error from server
      await tester.enterText(
        find.widgetWithText(TextFormField, 'Enter current password'),
        'WrongPass123',
      );
      await tester.enterText(
        find.widgetWithText(TextFormField, 'Re-enter new password'),
        'NewPassword123',
      );
      await tester.ensureVisible(find.text('Update Password'));
      await tester.tap(find.text('Update Password'));
      await tester.pumpAndSettle();
      expect(requestCount, 1);
      expect(lastAuthHeader, 'Bearer access_tok_abc');
      expect(find.text('Invalid password.'), findsOneWidget);

      // Valid password update
      await tester.enterText(
        find.widgetWithText(TextFormField, 'Enter current password'),
        'OldPassword123',
      );
      await tester.ensureVisible(find.text('Update Password'));
      await tester.tap(find.text('Update Password'));
      await tester.pumpAndSettle();

      expect(requestCount, 2);
      expect(lastAuthHeader, 'Bearer access_tok_abc');
      expect(lastBody, {
        'current_password': 'OldPassword123',
        'new_password': 'NewPassword123',
        're_new_password': 'NewPassword123',
      });
      expect(find.text('My Profile'), findsOneWidget);
      expect(find.text('Password changed successfully'), findsOneWidget);
    },
  );

  testWidgets(
    'Opening Profile page calls GET /auth/users/me/ and maps all User object fields',
    (WidgetTester tester) async {
      String? authHeader;
      final apiClient = ApiClient(
        client: MockClient((request) async {
          expect(request.method, 'GET');
          expect(
            request.url.toString(),
            'https://crm.freightengage.com/auth/users/me/',
          );
          authHeader = request.headers['Authorization'];
          return http.Response(
            jsonEncode({
              'id': 42,
              'email': 'arun@freightengage.com',
              'phone': '+91 98765 43210',
              'first_name': 'Arun',
              'last_name': 'Kumar',
              'profile_picture': '/media/profiles/arun.jpg',
              'is_active': true,
              'is_staff': true,
              'is_superuser': false,
              'groups': [1, 3],
              'group_names': ['Admin', 'Sales'],
              'client': 'FreightEngage Pvt Ltd',
            }),
            200,
          );
        }),
      );
      apiClient.setTokens(
        accessToken: 'me_access_token',
        refreshToken: 'me_refresh_token',
      );

      tester.view.physicalSize = const Size(360, 800);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);

      await tester.pumpWidget(
        SalesApp(
          repository: SalesRepository(apiClient: apiClient),
          initialAuthenticated: true,
        ),
      );
      await tester.pumpAndSettle();

      await tester.tap(find.byTooltip('Profile'));
      await tester.pumpAndSettle();

      expect(authHeader, 'Bearer me_access_token');
      expect(find.text('Arun Kumar'), findsWidgets);
      expect(find.text('arun@freightengage.com'), findsWidgets);
      expect(find.text('+91 98765 43210'), findsOneWidget);
      expect(find.text('Admin'), findsWidgets);
      expect(find.text('Active'), findsOneWidget);
      // Hidden elements per Profile layout rules: no Refresh/More/Settings icons, no Client ID
      expect(find.byIcon(Icons.refresh_rounded), findsNothing);
      expect(find.byIcon(Icons.more_horiz_rounded), findsNothing);
      expect(find.byIcon(Icons.settings_rounded), findsNothing);
      expect(find.text('FreightEngage Pvt Ltd'), findsNothing);
      expect(find.text('Client'), findsNothing);
      // My Plan & Payment are positioned below My Details
      final myDetailsY = tester.getTopLeft(find.text('My Details')).dy;
      await tester.scrollUntilVisible(
        find.text('My Plan'),
        200,
        scrollable: find.byType(Scrollable).first,
      );
      expect(
        tester.getTopLeft(find.text('My Plan')).dy,
        greaterThan(myDetailsY),
      );

      final ctx = tester.element(find.text('My Profile'));
      final profile = ctx.read<ProfileProvider>().profile;
      expect(profile.id, '42');
      expect(profile.email, 'arun@freightengage.com');
      expect(profile.phone, '+91 98765 43210');
      expect(profile.firstName, 'Arun');
      expect(profile.lastName, 'Kumar');
      expect(
        profile.avatarUrl,
        'https://crm.freightengage.com/media/profiles/arun.jpg',
      );
      expect(profile.isActive, isTrue);
      expect(profile.isStaff, isTrue);
      expect(profile.isSuperuser, isFalse);
      expect(profile.groups, [1, 3]);
      expect(profile.groupNames, ['Admin', 'Sales']);
      expect(profile.client, 'FreightEngage Pvt Ltd');
      expect(profile.canManageEmployees, isTrue);
    },
  );

  testWidgets(
    'Profile edit sends multipart/form-data PATCH /auth/users/me/ with Authorization header, first_name, phone, and profile_picture file',
    (WidgetTester tester) async {
      String? lastMethod;
      String? lastAuthHeader;
      String? lastContentType;
      String? lastBody;

      final apiClient = ApiClient(
        client: MockClient((request) async {
          lastMethod = request.method;
          lastAuthHeader = request.headers['Authorization'];
          lastContentType = request.headers['content-type'];
          lastBody = latin1.decode(request.bodyBytes);

          expect(
            request.url.toString(),
            'https://crm.freightengage.com/auth/users/me/',
          );
          if (request.method == 'PATCH') {
            return http.Response(
              jsonEncode({
                'id': 42,
                'email': 'john@freightengage.com',
                'phone': '9999999999',
                'first_name': 'John',
                'last_name': 'Doe',
                'profile_picture': '/media/profiles/john.jpg',
                'is_active': true,
                'is_staff': true,
                'is_superuser': false,
                'groups': [1],
                'group_names': ['Admin'],
                'client': 'FreightEngage Pvt Ltd',
              }),
              200,
            );
          }
          return http.Response(
            jsonEncode({
              'id': 42,
              'email': 'john@freightengage.com',
              'phone': '8888888888',
              'first_name': 'Old',
              'last_name': 'Doe',
              'profile_picture': null,
              'is_active': true,
              'is_staff': true,
              'is_superuser': false,
              'groups': [1],
              'group_names': ['Admin'],
              'client': 'FreightEngage Pvt Ltd',
            }),
            200,
          );
        }),
      );
      apiClient.setTokens(
        accessToken: 'patch_access_token',
        refreshToken: 'patch_refresh_token',
      );

      // Verify multipart file upload directly via ApiClient
      final fakeImageBytes = Uint8List.fromList([137, 80, 78, 71, 13, 10, 26]);
      final apiResult = await apiClient.updateCurrentUserProfile(
        firstName: 'John',
        phone: '9999999999',
        profilePictureBytes: fakeImageBytes,
        profilePictureFilename: 'avatar.png',
      );
      expect(lastMethod, 'PATCH');
      expect(lastAuthHeader, 'Bearer patch_access_token');
      expect(
        lastContentType?.toLowerCase(),
        startsWith('multipart/form-data'),
      );
      expect(lastBody, contains('name="first_name"'));
      expect(lastBody, contains('John'));
      expect(lastBody, contains('name="phone"'));
      expect(lastBody, contains('9999999999'));
      expect(lastBody, contains('name="profile_picture"'));
      expect(lastBody, contains('filename="avatar.png"'));
      expect(
        apiResult['profile_picture'],
        'https://crm.freightengage.com/media/profiles/john.jpg',
      );

      // Verify UI edit flow in ProfileSheet
      tester.view.physicalSize = const Size(360, 800);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);

      await tester.pumpWidget(
        SalesApp(
          repository: SalesRepository(apiClient: apiClient),
          initialAuthenticated: true,
        ),
      );
      await tester.pumpAndSettle();

      await tester.tap(find.byTooltip('Profile'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Edit Profile'));
      await tester.pumpAndSettle();

      await tester.enterText(
        find.widgetWithText(TextFormField, 'Enter first name'),
        'John',
      );
      await tester.enterText(
        find.widgetWithText(TextFormField, 'Enter phone number'),
        '9999999999',
      );
      await tester.scrollUntilVisible(
        find.text('Save Changes'),
        200,
        scrollable: find.byType(Scrollable).first,
      );
      await tester.ensureVisible(find.text('Save Changes'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Save Changes'));
      await tester.pumpAndSettle();

      expect(lastMethod, 'PATCH');
      expect(lastAuthHeader, 'Bearer patch_access_token');
      expect(
        lastContentType?.toLowerCase(),
        startsWith('multipart/form-data'),
      );
      expect(find.text('Profile updated successfully'), findsOneWidget);
      expect(find.text('John Doe'), findsWidgets);
      expect(find.text('9999999999'), findsOneWidget);
    },
  );

  testWidgets(
    'Register screen checks email status, sends/verifies OTP via /register/* APIs, completes registration via POST /register/complete/, and signs in',
    (WidgetTester tester) async {
      var emailStatusCount = 0;
      var sendOtpCount = 0;
      var verifyOtpCount = 0;
      var registerCount = 0;
      var loginCount = 0;
      String? lastAuthHeader;
      Map<String, dynamic>? lastRegisterBody;

      final apiClient = ApiClient(
        client: MockClient((request) async {
          if (request.url.path == '/register/email-status/') {
            expect(request.method, 'GET');
            lastAuthHeader = request.headers['Authorization'];
            emailStatusCount++;
            final email = request.url.queryParameters['email'];
            if (email == 'already@example.com') {
              return http.Response(
                jsonEncode({
                  'status': 'success',
                  'message': 'This email is already registered.',
                  'email': email,
                  'already_registered': true,
                  'otp_pending': false,
                  'verified_ready_to_register': false,
                }),
                200,
              );
            }
            if (email == 'exists@example.com') {
              return http.Response('Gateway timeout', 504);
            }
            return http.Response(
              jsonEncode({
                'status': 'success',
                'message': 'Complete OTP verification first.',
                'email': email,
                'already_registered': false,
                'otp_pending': false,
                'verified_ready_to_register': false,
              }),
              200,
            );
          }
          if (request.url.path == '/register/send-otp/') {
            expect(request.method, 'POST');
            lastAuthHeader = request.headers['Authorization'];
            final body = jsonDecode(request.body) as Map<String, dynamic>;
            sendOtpCount++;
            return http.Response(
              jsonEncode({
                'status': 'success',
                'message': 'OTP sent to your email.',
                'email': body['email'],
                'expires_in_seconds': 600,
              }),
              200,
            );
          }
          if (request.url.path == '/register/verify-otp/') {
            expect(request.method, 'POST');
            lastAuthHeader = request.headers['Authorization'];
            final body = jsonDecode(request.body) as Map<String, dynamic>;
            verifyOtpCount++;
            if (body['otp'] != '123456') {
              return http.Response(
                jsonEncode({'detail': 'Invalid OTP'}),
                400,
              );
            }
            return http.Response(
              jsonEncode({
                'status': 'success',
                'message': 'Email verified. You can complete registration.',
                'email': body['email'],
                'email_verified_for_registration': true,
                'complete_within_seconds': 1800,
              }),
              200,
            );
          }
          if (request.url.path == '/register/complete/') {
            expect(request.method, 'POST');
            lastAuthHeader = request.headers['Authorization'];
            lastRegisterBody = jsonDecode(request.body) as Map<String, dynamic>;
            registerCount++;
            if (lastRegisterBody!['contact_email'] == 'exists@example.com') {
              return http.Response(
                jsonEncode({
                  'contact_email': ['user with this email already exists.'],
                }),
                400,
              );
            }
            return http.Response(
              jsonEncode({
                'status': 'success',
                'message': 'Account created successfully. Please sign in.',
                'id': 9,
                'email': lastRegisterBody!['contact_email'],
                'first_name': lastRegisterBody!['first_name'],
              }),
              201,
            );
          }
          if (request.url.path == '/auth/jwt/create/') {
            expect(request.method, 'POST');
            final body = jsonDecode(request.body) as Map<String, dynamic>;
            expect(body['email'], 'user@example.com');
            expect(body['password'], 'SecurePass123!');
            loginCount++;
            return http.Response(
              jsonEncode({
                'access': 'reg_jwt_access_token',
                'refresh': 'reg_jwt_refresh_token',
              }),
              200,
            );
          }
          if (request.url.path == '/leads/') {
            expect(
              request.headers['Authorization'],
              'Bearer reg_jwt_access_token',
            );
            return http.Response('[]', 200);
          }
          return http.Response('Not found', 404);
        }),
      );
      final repo = SalesRepository(apiClient: apiClient);

      tester.view.physicalSize = const Size(360, 800);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);

      await tester.pumpWidget(SalesApp(repository: repo));
      await tester.pumpAndSettle();

      await tester.ensureVisible(
        find.text("Don't have an account? Create Account"),
      );
      await tester.tap(find.text("Don't have an account? Create Account"));
      await tester.pumpAndSettle();

      expect(find.text('Register'), findsOneWidget);
      // Before OTP verification: OTP, Company Name, Industry, Mobile, Password, and Create Account are hidden
      expect(
        find.widgetWithText(TextFormField, 'Enter 6-digit OTP'),
        findsNothing,
      );
      expect(
        find.widgetWithText(TextFormField, 'Enter company name'),
        findsNothing,
      );
      expect(
        find.widgetWithText(TextFormField, 'Enter phone number'),
        findsNothing,
      );
      expect(
        find.widgetWithText(ElevatedButton, 'Create Account'),
        findsNothing,
      );

      // Step 0: already_registered=true from /register/email-status/ blocks OTP send
      await tester.enterText(
        find.widgetWithText(TextFormField, 'Enter first name'),
        'Jane',
      );
      await tester.enterText(
        find.widgetWithText(TextFormField, 'Enter last name'),
        'Doe',
      );
      await tester.enterText(
        find.widgetWithText(TextFormField, 'Enter your email'),
        'already@example.com',
      );
      await tester.ensureVisible(find.text('Send OTP'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Send OTP'));
      await tester.pumpAndSettle();
      expect(emailStatusCount, 1);
      expect(sendOtpCount, 0);
      expect(find.text('This email is already registered.'), findsOneWidget);

      // Step 1: Enter unregistered Email -> Send OTP (#9 email-status -> #7 send-otp)
      await tester.enterText(
        find.widgetWithText(TextFormField, 'Enter your email'),
        'exists@example.com',
      );

      await tester.ensureVisible(find.text('Send OTP'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Send OTP'));
      await tester.pumpAndSettle();
      expect(emailStatusCount, 2);
      expect(sendOtpCount, 1);
      expect(lastAuthHeader, isNull);
      expect(
        find.widgetWithText(TextFormField, 'Enter 6-digit OTP'),
        findsOneWidget,
      );
      expect(find.text('Expires in 10:00'), findsOneWidget);

      // Step 2: Enter OTP -> Verify OTP (#8 verify-otp)
      await tester.enterText(
        find.widgetWithText(TextFormField, 'Enter 6-digit OTP'),
        '123456',
      );
      await tester.ensureVisible(find.text('Verify OTP'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Verify OTP'));
      await tester.pumpAndSettle();
      expect(verifyOtpCount, 1);
      expect(
        find.text('Email verified. You can complete registration.'),
        findsWidgets,
      );
      expect(find.text('Complete registration within 30:00'), findsOneWidget);

      // Step 3: Company, Industry, Mobile, Password + Create Account now revealed
      await tester.enterText(
        find.widgetWithText(TextFormField, 'Enter company name'),
        'Acme Logistics',
      );
      await tester.enterText(
        find.widgetWithText(TextFormField, 'Enter industry (e.g. Freight)'),
        'Freight',
      );
      await tester.enterText(
        find.widgetWithText(TextFormField, 'Enter phone number'),
        '9876543210',
      );
      await tester.enterText(
        find.widgetWithText(TextFormField, 'Create a password'),
        'SecurePass123!',
      );

      await tester.ensureVisible(
        find.widgetWithText(ElevatedButton, 'Create Account'),
      );
      await tester.pumpAndSettle();
      await tester.tap(find.widgetWithText(ElevatedButton, 'Create Account'));
      await tester.pumpAndSettle();

      expect(registerCount, 1);
      expect(lastAuthHeader, isNull);
      expect(find.text('user with this email already exists.'), findsOneWidget);

      // Retry with new email: reset OTP -> Send OTP -> Verify OTP -> Complete -> LoginScreen
      await tester.ensureVisible(
        find.widgetWithText(TextFormField, 'Enter your email'),
      );
      await tester.pumpAndSettle();
      await tester.enterText(
        find.widgetWithText(TextFormField, 'Enter your email'),
        'user@example.com',
      );
      await tester.pumpAndSettle();
      expect(find.text('Send OTP'), findsOneWidget);

      await tester.ensureVisible(find.text('Send OTP'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Send OTP'));
      await tester.pumpAndSettle();
      expect(emailStatusCount, 3);
      expect(sendOtpCount, 2);

      await tester.enterText(
        find.widgetWithText(TextFormField, 'Enter 6-digit OTP'),
        '123456',
      );
      await tester.ensureVisible(find.text('Verify OTP'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Verify OTP'));
      await tester.pumpAndSettle();
      expect(verifyOtpCount, 2);

      await tester.enterText(
        find.widgetWithText(TextFormField, 'Enter company name'),
        'Acme Logistics',
      );
      await tester.enterText(
        find.widgetWithText(TextFormField, 'Enter industry (e.g. Freight)'),
        'Freight',
      );
      await tester.enterText(
        find.widgetWithText(TextFormField, 'Enter phone number'),
        '9876543210',
      );
      await tester.enterText(
        find.widgetWithText(TextFormField, 'Create a password'),
        'SecurePass123!',
      );
      await tester.ensureVisible(
        find.widgetWithText(ElevatedButton, 'Create Account'),
      );
      await tester.pumpAndSettle();
      await tester.tap(find.widgetWithText(ElevatedButton, 'Create Account'));
      await tester.pumpAndSettle();

      expect(registerCount, 2);
      expect(loginCount, 0);
      expect(lastRegisterBody, {
        'contact_email': 'user@example.com',
        'company_name': 'Acme Logistics',
        'first_name': 'Jane',
        'last_name': 'Doe',
        'phone': '9876543210',
        'industry': 'Freight',
        'password': 'SecurePass123!',
      });

      // Lands back on LoginScreen with email pre-filled & password cleared
      expect(find.text('Welcome Back'), findsOneWidget);
      expect(
        find.text('Account created successfully. Please sign in.'),
        findsOneWidget,
      );
      expect(find.text('user@example.com'), findsOneWidget);
      expect(repo.accessToken, isNull);

      // Step 4: Enter registered password on LoginScreen & Sign In -> logs in and saves tokens
      await tester.enterText(
        find.widgetWithText(TextFormField, 'Enter your password'),
        'SecurePass123!',
      );
      await tester.tap(find.text('Sign In'));
      await tester.pumpAndSettle();

      expect(loginCount, 1);
      expect(repo.accessToken, 'reg_jwt_access_token');
      expect(repo.refreshToken, 'reg_jwt_refresh_token');
      expect(
        repo.authHeaders['Authorization'],
        'Bearer reg_jwt_access_token',
      );
      expect(find.text('Dashboard Overview'), findsOneWidget);
    },
  );

  testWidgets(
    'Reset password OTP flow handles server error on POST /password-reset/confirm/ and pops to LoginScreen on success',
    (WidgetTester tester) async {
      var confirmCount = 0;
      String? lastAuthHeader;
      Map<String, dynamic>? lastConfirmBody;

      final apiClient = ApiClient(
        client: MockClient((request) async {
          expect(request.method, 'POST');
          lastAuthHeader = request.headers['Authorization'];
          final body = jsonDecode(request.body) as Map<String, dynamic>;
          if (request.url.toString() ==
              'https://crm.freightengage.com/auth/users/reset_password/') {
            return http.Response(
              jsonEncode({
                'status': 'success',
                'message': 'OTP sent to your email.',
                'email': body['email'],
                'expires_in_seconds': 600,
              }),
              200,
            );
          }
          if (request.url.toString() ==
              'https://crm.freightengage.com/password-reset/confirm/') {
            lastConfirmBody = body;
            confirmCount++;
            if (lastConfirmBody!['new_password'] == 'Weak1') {
              return http.Response(
                jsonEncode({'new_password': ['This password is too short.']}),
                400,
              );
            }
            return http.Response(
              jsonEncode({
                'status': 'success',
                'message': 'Password reset successful. Please sign in.',
              }),
              200,
            );
          }
          return http.Response('Not found', 404);
        }),
      );

      tester.view.physicalSize = const Size(360, 800);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);

      await tester.pumpWidget(
        SalesApp(repository: SalesRepository(apiClient: apiClient)),
      );
      await tester.pumpAndSettle();

      await tester.tap(find.text('Reset Password'));
      await tester.pumpAndSettle();
      await tester.enterText(
        find.widgetWithText(TextFormField, 'Enter your registered email'),
        'client@example.com',
      );
      await tester.tap(find.text('Send Reset OTP'));
      await tester.pumpAndSettle();
      expect(find.text('OTP sent to your email.'), findsWidgets);
      expect(find.text('Set New Password'), findsOneWidget);

      // Server 400 error check
      await tester.enterText(
        find.widgetWithText(TextFormField, 'Enter 6-digit OTP'),
        '654321',
      );
      await tester.enterText(
        find.widgetWithText(TextFormField, 'Enter new password'),
        'Weak1',
      );
      await tester.enterText(
        find.widgetWithText(TextFormField, 'Re-enter new password'),
        'Weak1',
      );
      await tester.ensureVisible(find.text('Submit'));
      await tester.tap(find.text('Submit'));
      await tester.pumpAndSettle();
      expect(confirmCount, 1);
      expect(lastAuthHeader, isNull);
      expect(find.text('This password is too short.'), findsOneWidget);

      // Valid submit pops back to LoginScreen
      await tester.enterText(
        find.widgetWithText(TextFormField, 'Enter new password'),
        'NewPassword123',
      );
      await tester.enterText(
        find.widgetWithText(TextFormField, 'Re-enter new password'),
        'NewPassword123',
      );
      await tester.ensureVisible(find.text('Submit'));
      await tester.tap(find.text('Submit'));
      await tester.pumpAndSettle();

      expect(confirmCount, 2);
      expect(lastAuthHeader, isNull);
      expect(lastConfirmBody, {
        'email': 'client@example.com',
        'otp': '654321',
        'new_password': 'NewPassword123',
      });
      expect(find.text('Welcome Back'), findsOneWidget);
    },
  );

  testWidgets(
    'Check Email calls GET /check-email/?email=... without auth header and renders status badge',
    (WidgetTester tester) async {
      var callCount = 0;
      String? lastAuthHeader;
      String? lastEmailQuery;

      final apiClient = ApiClient(
        client: MockClient((request) async {
          expect(request.method, 'GET');
          expect(request.url.path, '/check-email/');
          lastAuthHeader = request.headers['Authorization'];
          lastEmailQuery = request.url.queryParameters['email'];
          callCount++;

          if (lastEmailQuery == 'new@example.com') {
            return http.Response(
              jsonEncode({
                'exists': false,
                'is_superuser': false,
                'group_names': [],
                'is_verified': false,
                'allowed': true,
              }),
              200,
            );
          }
          return http.Response(
            jsonEncode({
              'exists': true,
              'is_superuser': false,
              'group_names': ['user'],
              'is_verified': true,
              'allowed': true,
            }),
            200,
          );
        }),
      );

      tester.view.physicalSize = const Size(360, 800);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);

      await tester.pumpWidget(
        SalesApp(repository: SalesRepository(apiClient: apiClient)),
      );
      await tester.pumpAndSettle();

      await tester.ensureVisible(
        find.text("Don't have an account? Create Account"),
      );
      await tester.tap(find.text("Don't have an account? Create Account"));
      await tester.pumpAndSettle();

      // Register screen no longer displays inline Check button
      expect(find.text('Check'), findsNothing);

      // Service-level Check Email API still calls GET /check-email/?email=... without auth header
      final existingStatus = await apiClient.checkEmailStatus(
        email: 'client@example.com',
      );
      expect(callCount, 1);
      expect(lastAuthHeader, isNull);
      expect(lastEmailQuery, 'client@example.com');
      expect(existingStatus.exists, isTrue);
      expect(existingStatus.isVerified, isTrue);

      final availableStatus = await apiClient.checkEmailStatus(
        email: 'new@example.com',
      );
      expect(callCount, 2);
      expect(lastEmailQuery, 'new@example.com');
      expect(availableStatus.exists, isFalse);
      expect(availableStatus.allowed, isTrue);
    },
  );

  testWidgets(
    'List Custom Fields calls GET /custom-fields/ with Authorization header and maps fields',
    (WidgetTester tester) async {
      String? authHeader;
      final apiClient = ApiClient(
        client: MockClient((request) async {
          if (request.url.path == '/custom-fields/') {
            expect(request.method, 'GET');
            authHeader = request.headers['Authorization'];
            return http.Response(
              jsonEncode([
                {
                  'id': 1,
                  'client_id': 1,
                  'entity_type': 'lead',
                  'field_key': 'budget',
                  'field_label': 'budget',
                  'field_type': 'number',
                  'placeholder': '',
                  'help_text': '',
                  'options': [],
                  'validation_rules': {},
                  'default_value': null,
                  'is_required': false,
                  'is_active': true,
                  'is_archived': false,
                  'sort_order': 10,
                  'section_name': 'finance',
                  'created_at': '2026-12-16T10:45:58.001280Z',
                  'updated_at': '2026-12-16T10:45:58.002408Z',
                },
                {
                  'id': 2,
                  'client_id': 1,
                  'entity_type': 'lead',
                  'field_key': 'property_type',
                  'field_label': 'Property type',
                  'field_type': 'select',
                  'placeholder': '',
                  'help_text': '',
                  'options': [
                    {'label': 'Apartment', 'value': 'apt'},
                    {'label': 'House', 'value': 'house'},
                  ],
                  'validation_rules': {},
                  'default_value': null,
                  'is_required': true,
                  'is_active': true,
                  'is_archived': false,
                  'sort_order': 10,
                  'section_name': '',
                  'created_at': '2026-12-19T11:55:10.350151Z',
                  'updated_at': '2026-12-19T11:55:10.350261Z',
                },
              ]),
              200,
            );
          }
          return http.Response('Not found', 404);
        }),
      );
      apiClient.setTokens(
        accessToken: 'cf_access_token',
        refreshToken: 'cf_refresh_token',
      );

      final repo = SalesRepository(apiClient: apiClient);
      final fields = await repo.fetchLeadFormFields();

      expect(authHeader, 'Bearer cf_access_token');
      expect(fields.length, 2);
      expect(fields[0].id, '1');
      expect(fields[0].name, 'budget');
      expect(fields[0].fieldKey, 'budget');
      expect(fields[0].answerType, LeadFieldAnswerType.number);
      expect(fields[0].groupName, 'finance');
      expect(fields[0].isRequired, isFalse);
      expect(fields[0].showOnLeadForm, isTrue);

      expect(fields[1].id, '2');
      expect(fields[1].name, 'Property type');
      expect(fields[1].answerType, LeadFieldAnswerType.select);
      expect(fields[1].isRequired, isTrue);
      expect(fields[1].options.length, 2);
      expect(fields[1].options[0].label, 'Apartment');
      expect(fields[1].options[0].value, 'apt');
    },
  );

  testWidgets(
    'Create Custom Field calls POST /custom-fields/ with Authorization header for select and number fields',
    (WidgetTester tester) async {
      final recordedPayloads = <Map<String, dynamic>>[];
      String? authHeader;

      final apiClient = ApiClient(
        client: MockClient((request) async {
          expect(request.method, 'POST');
          expect(request.url.path, '/custom-fields/');
          authHeader = request.headers['Authorization'];
          final body = jsonDecode(request.body) as Map<String, dynamic>;
          recordedPayloads.add(body);
          return http.Response(
            jsonEncode({
              'id': recordedPayloads.length,
              'client_id': 1,
              ...body,
              'created_at': '2026-12-22T10:00:00Z',
            }),
            201,
          );
        }),
      );
      apiClient.setTokens(
        accessToken: 'cf_create_token',
        refreshToken: 'cf_create_refresh',
      );

      final repo = SalesRepository(apiClient: apiClient);

      final selectField = await repo.createLeadFormField(
        name: 'Property type',
        answerType: LeadFieldAnswerType.select,
        isRequired: true,
        showOnLeadForm: true,
        sortOrder: 10,
        options: const [
          CustomFieldOption(value: 'apt', label: 'Apartment'),
          CustomFieldOption(value: 'house', label: 'House'),
        ],
      );
      final numberField = await repo.createLeadFormField(
        name: 'Budget',
        fieldKey: 'amount',
        answerType: LeadFieldAnswerType.number,
        isRequired: false,
        showOnLeadForm: true,
        sortOrder: 20,
      );

      expect(authHeader, 'Bearer cf_create_token');
      expect(recordedPayloads[0], {
        'entity_type': 'lead',
        'field_key': 'property_type',
        'field_label': 'Property type',
        'field_type': 'select',
        'is_required': true,
        'is_active': true,
        'sort_order': 10,
        'options': [
          {'label': 'Apartment', 'value': 'apt'},
          {'label': 'House', 'value': 'house'},
        ],
      });
      expect(recordedPayloads[1], {
        'entity_type': 'lead',
        'field_key': 'amount',
        'field_label': 'Budget',
        'field_type': 'number',
        'is_required': false,
        'is_active': true,
        'sort_order': 20,
      });
      expect(selectField.id, '1');
      expect(selectField.answerType, LeadFieldAnswerType.select);
      expect(numberField.id, '2');
      expect(numberField.fieldKey, 'amount');
    },
  );

  testWidgets(
    'Get Custom Field calls GET /custom-fields/{id}/ with Authorization header',
    (WidgetTester tester) async {
      String? authHeader;
      final apiClient = ApiClient(
        client: MockClient((request) async {
          expect(request.method, 'GET');
          expect(request.url.path, '/custom-fields/2/');
          authHeader = request.headers['Authorization'];
          return http.Response(
            jsonEncode({
              'id': 2,
              'client_id': 1,
              'entity_type': 'lead',
              'field_key': 'property_type',
              'field_label': 'Property type',
              'field_type': 'select',
              'options': [
                {'label': 'Apartment', 'value': 'apt'},
              ],
              'is_required': true,
              'is_active': true,
              'is_archived': false,
              'sort_order': 10,
              'section_name': 'details',
              'created_at': '2026-12-19T11:55:10.350151Z',
            }),
            200,
          );
        }),
      );
      apiClient.setTokens(
        accessToken: 'cf_get_token',
        refreshToken: 'cf_get_refresh',
      );

      final repo = SalesRepository(apiClient: apiClient);
      final field = await repo.fetchLeadFormFieldById('2');

      expect(authHeader, 'Bearer cf_get_token');
      expect(field, isNotNull);
      expect(field!.id, '2');
      expect(field.name, 'Property type');
      expect(field.groupName, 'details');
      expect(field.answerType, LeadFieldAnswerType.select);
    },
  );

  testWidgets(
    'Update Custom Field calls PATCH /custom-fields/{id}/ with Authorization header',
    (WidgetTester tester) async {
      String? authHeader;
      Map<String, dynamic>? sentBody;

      final apiClient = ApiClient(
        client: MockClient((request) async {
          expect(request.method, 'PATCH');
          expect(request.url.path, '/custom-fields/2/');
          authHeader = request.headers['Authorization'];
          sentBody = jsonDecode(request.body) as Map<String, dynamic>;
          return http.Response(
            jsonEncode({
              'id': 2,
              'field_key': 'property_type',
              ...sentBody!,
              'created_at': '2026-12-19T11:55:10.350151Z',
            }),
            200,
          );
        }),
      );
      apiClient.setTokens(
        accessToken: 'cf_patch_token',
        refreshToken: 'cf_patch_refresh',
      );

      final repo = SalesRepository(apiClient: apiClient);
      final updated = await repo.updateLeadFormField(
        LeadFormFieldModel(
          id: '2',
          name: 'Property category',
          groupName: 'details',
          answerType: LeadFieldAnswerType.select,
          isRequired: true,
          showOnLeadForm: true,
          sortOrder: 30,
          options: const [CustomFieldOption(label: 'Villa', value: 'villa')],
          createdAt: DateTime(2026, 12, 19),
        ),
      );

      expect(authHeader, 'Bearer cf_patch_token');
      expect(sentBody, {
        'field_label': 'Property category',
        'field_type': 'select',
        'section_name': 'details',
        'is_required': true,
        'is_active': true,
        'sort_order': 30,
        'options': [
          {'label': 'Villa', 'value': 'villa'},
        ],
      });
      expect(updated.name, 'Property category');
      expect(updated.sortOrder, 30);
    },
  );

  testWidgets(
    'Delete Custom Field calls DELETE /custom-fields/{id}/ handling both 204 and 200 archived responses',
    (WidgetTester tester) async {
      String? authHeader;
      final apiClient = ApiClient(
        client: MockClient((request) async {
          expect(request.method, 'DELETE');
          authHeader = request.headers['Authorization'];
          if (request.url.path == '/custom-fields/1/') {
            return http.Response('', 204);
          }
          if (request.url.path == '/custom-fields/2/') {
            return http.Response(
              jsonEncode({
                'id': 2,
                'field_key': 'property_type',
                'field_label': 'Property type',
                'field_type': 'select',
                'is_active': false,
                'is_archived': true,
                'created_at': '2026-12-19T11:55:10.350151Z',
              }),
              200,
            );
          }
          return http.Response('Not found', 404);
        }),
      );
      apiClient.setTokens(
        accessToken: 'cf_del_token',
        refreshToken: 'cf_del_refresh',
      );

      final repo = SalesRepository(apiClient: apiClient);
      final deleted = await repo.deleteLeadFormField('1');
      final archived = await repo.deleteLeadFormField('2');

      expect(authHeader, 'Bearer cf_del_token');
      expect(deleted, isNull);
      expect(archived, isNotNull);
      expect(archived!.isArchived, isTrue);
      expect(archived.showOnLeadForm, isFalse);
    },
  );

  testWidgets(
    'Custom Field Status calls PATCH /custom-fields/{id}/status/ with Authorization header',
    (WidgetTester tester) async {
      String? authHeader;
      Map<String, dynamic>? sentBody;

      final apiClient = ApiClient(
        client: MockClient((request) async {
          expect(request.method, 'PATCH');
          expect(request.url.path, '/custom-fields/2/status/');
          authHeader = request.headers['Authorization'];
          sentBody = jsonDecode(request.body) as Map<String, dynamic>;
          return http.Response(
            jsonEncode({
              'id': 2,
              'field_key': 'property_type',
              'field_label': 'Property type',
              'field_type': 'select',
              'is_active': false,
              'is_archived': false,
              'created_at': '2026-12-19T11:55:10.350151Z',
            }),
            200,
          );
        }),
      );
      apiClient.setTokens(
        accessToken: 'cf_status_token',
        refreshToken: 'cf_status_refresh',
      );

      final repo = SalesRepository(apiClient: apiClient);
      final updated = await repo.updateLeadFormFieldStatus(
        field: LeadFormFieldModel(
          id: '2',
          name: 'Property type',
          answerType: LeadFieldAnswerType.select,
          showOnLeadForm: true,
          createdAt: DateTime(2026, 12, 19),
        ),
        isActive: false,
        isArchived: false,
      );

      expect(authHeader, 'Bearer cf_status_token');
      expect(sentBody, {'is_active': false, 'is_archived': false});
      expect(updated.showOnLeadForm, isFalse);
      expect(updated.isArchived, isFalse);
    },
  );

  testWidgets(
    'List Leads calls GET /leads/ with Authorization header and optional status query param',
    (WidgetTester tester) async {
      String? authHeader;
      String? statusQuery;

      final apiClient = ApiClient(
        client: MockClient((request) async {
          expect(request.method, 'GET');
          expect(request.url.path, '/leads/');
          authHeader = request.headers['Authorization'];
          statusQuery = request.url.queryParameters['status'];
          return http.Response(
            jsonEncode({
              'count': 1,
              'next': null,
              'previous': null,
              'results': [
                {
                  'id': 2,
                  'client_id': 1,
                  'user_id': 2,
                  'company_name': 'Acme Realty',
                  'name': 'Jane Doe',
                  'customer_email': 'jane@example.com',
                  'phone': '9876543210',
                  'address': '12 MG Road, Chennai',
                  'latitude': '13.0827000',
                  'longitude': '80.2707000',
                  'location_address': 'Chennai, Tamil Nadu',
                  'remarks': 'Call back Friday',
                  'status': 'qualified',
                  'created_at': '2026-12-19T12:07:48.576308Z',
                  'updated_at': '2026-12-19T12:07:48.576415Z',
                  'custom_fields': [
                    {
                      'field_key': 'property_type',
                      'field_label': 'Property type',
                      'field_type': 'select',
                      'value': 'apt',
                    },
                  ],
                },
              ],
            }),
            200,
          );
        }),
      );
      apiClient.setTokens(
        accessToken: 'leads_list_token',
        refreshToken: 'leads_list_refresh',
      );

      final repo = SalesRepository(apiClient: apiClient);
      final leads = await repo.fetchLeads(status: 'Qualified');

      expect(authHeader, 'Bearer leads_list_token');
      expect(statusQuery, 'qualified');
      expect(leads.length, 1);
      expect(leads[0].id, '2');
      expect(leads[0].companyName, 'Acme Realty');
      expect(leads[0].name, 'Jane Doe');
      expect(leads[0].email, 'jane@example.com');
      expect(leads[0].phone, '9876543210');
      expect(leads[0].status, 'Qualified');
      expect(leads[0].latitude, 13.0827);
      expect(leads[0].longitude, 80.2707);
      expect(leads[0].locationAddress, 'Chennai, Tamil Nadu');
      expect(leads[0].notes, 'Call back Friday');
      expect(leads[0].customFieldValues['property_type'], 'apt');
    },
  );

  testWidgets(
    'Create Lead calls POST /leads/ with Authorization header and exact payload',
    (WidgetTester tester) async {
      String? authHeader;
      Map<String, dynamic>? sentBody;

      final apiClient = ApiClient(
        client: MockClient((request) async {
          expect(request.method, 'POST');
          expect(request.url.path, '/leads/');
          authHeader = request.headers['Authorization'];
          sentBody = jsonDecode(request.body) as Map<String, dynamic>;
          return http.Response(
            jsonEncode({
              'id': 2,
              'client_id': 1,
              'user_id': 2,
              'company_name': 'Acme Realty',
              'name': 'Jane Doe',
              'customer_email': 'jane@example.com',
              'phone': '9876543210',
              'address': '12 MG Road, Chennai',
              'latitude': '13.0827000',
              'longitude': '80.2707000',
              'location_address': 'Chennai, Tamil Nadu',
              'remarks': 'Call back Friday',
              'status': 'new',
              'created_at': '2026-12-19T12:07:48.576308Z',
              'custom_fields': [
                {
                  'field_key': 'property_type',
                  'field_label': 'Property type',
                  'field_type': 'select',
                  'value': 'apt',
                },
              ],
            }),
            201,
          );
        }),
      );
      apiClient.setTokens(
        accessToken: 'lead_create_token',
        refreshToken: 'lead_create_refresh',
      );

      final repo = SalesRepository(apiClient: apiClient);
      final created = await repo.createLead(
        companyName: 'Acme Realty',
        contactName: 'Jane Doe',
        email: 'jane@example.com',
        phone: '9876543210',
        address: '12 MG Road, Chennai',
        latitude: 13.0827,
        longitude: 80.2707,
        locationAddress: 'Chennai, Tamil Nadu',
        remarks: 'Call back Friday',
        customFieldValues: const {'property_type': 'apt'},
      );

      expect(authHeader, 'Bearer lead_create_token');
      expect(sentBody, {
        'company_name': 'Acme Realty',
        'name': 'Jane Doe',
        'phone': '9876543210',
        'customer_email': 'jane@example.com',
        'address': '12 MG Road, Chennai',
        'latitude': 13.0827,
        'longitude': 80.2707,
        'location_address': 'Chennai, Tamil Nadu',
        'remarks': 'Call back Friday',
        'custom_fields': {'property_type': 'apt'},
      });
      expect(created.id, '2');
      expect(created.email, 'jane@example.com');
      expect(created.customFieldValues['property_type'], 'apt');
    },
  );

  testWidgets(
    'Get Lead calls GET /leads/{id}/ with Authorization header and parses embedded followups',
    (WidgetTester tester) async {
      String? authHeader;
      final apiClient = ApiClient(
        client: MockClient((request) async {
          expect(request.method, 'GET');
          expect(request.url.path, '/leads/3/');
          authHeader = request.headers['Authorization'];
          return http.Response(
            jsonEncode({
              'id': 3,
              'client_id': 1,
              'user_id': 2,
              'company_name': 'Visit Test Co',
              'name': 'Ravi Kumar',
              'customer_email': 'ravi@visittest.com',
              'phone': '9876543210',
              'address': 'Chennai',
              'latitude': '13.1013860',
              'longitude': '80.2005340',
              'remarks': 'Site visit',
              'status': 'new',
              'created_at': '2026-12-08T11:30:19.276192Z',
              'followups': [
                {
                  'id': 5,
                  'lead_id': 3,
                  'followup_type': 'call',
                  'subject': 'Postman test call',
                  'remarks': 'Collection test',
                  'status': 'pending',
                  'outcome': '',
                  'followup_date': '2027-01-15T10:00:00Z',
                  'next_followup_date': '2027-01-20T10:00:00Z',
                  'send_parent_emails': true,
                  'created_by_email': 'developer5win@gmail.com',
                },
              ],
            }),
            200,
          );
        }),
      );
      apiClient.setTokens(
        accessToken: 'lead_get_token',
        refreshToken: 'lead_get_refresh',
      );

      final repo = SalesRepository(apiClient: apiClient);
      final lead = await repo.fetchLeadById('3');

      expect(authHeader, 'Bearer lead_get_token');
      expect(lead, isNotNull);
      expect(lead!.id, '3');
      expect(lead.followups.length, 1);
      expect(lead.followups[0].subject, 'Postman test call');
      expect(lead.followups[0].followupType, 'call');
      expect(lead.followups[0].status, 'pending');
      expect(lead.followups[0].createdByEmail, 'developer5win@gmail.com');
    },
  );

  testWidgets(
    'Update Lead calls PATCH /leads/{id}/ with Authorization header and lowercase status',
    (WidgetTester tester) async {
      String? authHeader;
      Map<String, dynamic>? sentBody;

      final apiClient = ApiClient(
        client: MockClient((request) async {
          expect(request.method, 'PATCH');
          expect(request.url.path, '/leads/2/');
          authHeader = request.headers['Authorization'];
          sentBody = jsonDecode(request.body) as Map<String, dynamic>;
          return http.Response(
            jsonEncode({
              'id': 2,
              'name': 'Jane Doe',
              'phone': '9876543210',
              'status': 'qualified',
              'created_at': '2026-12-19T12:07:48.576308Z',
              'custom_fields': [
                {
                  'field_key': 'property_type',
                  'value': 'house',
                },
              ],
            }),
            200,
          );
        }),
      );
      apiClient.setTokens(
        accessToken: 'lead_patch_token',
        refreshToken: 'lead_patch_refresh',
      );

      final repo = SalesRepository(apiClient: apiClient);
      final updated = await repo.updateLead(
        LeadModel(
          id: '2',
          name: 'Jane Doe',
          phone: '9876543210',
          status: 'Qualified',
          source: 'Manual',
          createdAt: DateTime(2026, 12, 19),
          customFieldValues: const {'property_type': 'house'},
        ),
      );

      expect(authHeader, 'Bearer lead_patch_token');
      expect(sentBody, {
        'name': 'Jane Doe',
        'phone': '9876543210',
        'status': 'qualified',
        'custom_fields': {'property_type': 'house'},
      });
      expect(updated.status, 'Qualified');
      expect(updated.customFieldValues['property_type'], 'house');
    },
  );

  testWidgets(
    'Delete Lead calls DELETE /leads/{id}/ with Authorization header',
    (WidgetTester tester) async {
      final deletedPaths = <String>[];
      String? authHeader;

      final apiClient = ApiClient(
        client: MockClient((request) async {
          expect(request.method, 'DELETE');
          authHeader = request.headers['Authorization'];
          deletedPaths.add(request.url.path);
          return http.Response('', 204);
        }),
      );
      apiClient.setTokens(
        accessToken: 'lead_del_token',
        refreshToken: 'lead_del_refresh',
      );

      final repo = SalesRepository(apiClient: apiClient);
      await repo.deleteLeads(['2', '3']);

      expect(authHeader, 'Bearer lead_del_token');
      expect(deletedPaths, ['/leads/2/', '/leads/3/']);
    },
  );

  testWidgets(
    'Scan Business Card calls POST /leads/scan-card/ as multipart/form-data with image field and enforces 5 MB limit',
    (WidgetTester tester) async {
      String? authHeader;
      String? contentType;
      String? body;
      var statusToReturn = 200;

      final apiClient = ApiClient(
        client: MockClient((request) async {
          expect(request.method, 'POST');
          expect(request.url.path, '/leads/scan-card/');
          authHeader = request.headers['Authorization'];
          contentType = request.headers['content-type'];
          body = latin1.decode(request.bodyBytes);
          if (statusToReturn == 400) {
            return http.Response(
              jsonEncode({'image': ['Unsupported image format.']}),
              400,
            );
          }
          if (statusToReturn == 503) {
            return http.Response('', 503);
          }
          return http.Response(
            jsonEncode({
              'suggested_lead': {
                'name': 'Jane Doe',
                'phone': '9876543210',
                'company_name': 'Acme Realty',
                'customer_email': 'jane@acme.com',
              },
              'confidence': {'name': 0.96},
              'warnings': ['Glare detected'],
              'scan_context': {'engine': 'ocr'},
            }),
            200,
          );
        }),
      );
      apiClient.setTokens(
        accessToken: 'scan_token',
        refreshToken: 'scan_refresh',
      );

      final repo = SalesRepository(apiClient: apiClient);

      // Over 5 MB rejected client-side
      expect(
        () => repo.scanBusinessCard(
          imageBytes: Uint8List(5 * 1024 * 1024 + 1),
        ),
        throwsA(isA<ApiException>()),
      );

      // 200 OK
      final result = await repo.scanBusinessCard(
        imageBytes: Uint8List.fromList([137, 80, 78, 71, 13, 10]),
        filename: 'card.png',
      );

      expect(authHeader, 'Bearer scan_token');
      expect(contentType?.toLowerCase(), startsWith('multipart/form-data'));
      expect(body, contains('name="image"'));
      expect(body, contains('filename="card.png"'));
      expect(result.name, 'Jane Doe');
      expect(result.phone, '9876543210');
      expect(result.companyName, 'Acme Realty');
      expect(result.email, 'jane@acme.com');
      expect(result.confidence, {'name': 0.96});
      expect(result.warnings, ['Glare detected']);
      expect(result.scanContext, {'engine': 'ocr'});

      // 400 Bad Request
      statusToReturn = 400;
      await expectLater(
        () => repo.scanBusinessCard(
          imageBytes: Uint8List.fromList([1, 2, 3]),
          filename: 'bad.txt',
        ),
        throwsA(
          isA<ApiException>()
              .having((e) => e.statusCode, 'statusCode', 400)
              .having((e) => e.message, 'message', 'Unsupported image format.'),
        ),
      );

      // 503 Service Unavailable
      statusToReturn = 503;
      await expectLater(
        () => repo.scanBusinessCard(
          imageBytes: Uint8List.fromList([1, 2, 3]),
          filename: 'card.jpg',
        ),
        throwsA(
          isA<ApiException>()
              .having((e) => e.statusCode, 'statusCode', 503)
              .having(
                (e) => e.message,
                'message',
                'Card scanner service is temporarily unavailable. Please try again later.',
              ),
        ),
      );
    },
  );

  testWidgets(
    'My Leads calls GET /leads/my-leads/ with Authorization header and parses embedded followups',
    (WidgetTester tester) async {
      String? authHeader;
      final apiClient = ApiClient(
        client: MockClient((request) async {
          expect(request.method, 'GET');
          expect(request.url.path, '/leads/my-leads/');
          authHeader = request.headers['Authorization'];
          return http.Response(
            jsonEncode({
              'count': 1,
              'next': null,
              'previous': null,
              'results': [
                {
                  'id': 3,
                  'company_name': 'Visit Test Co',
                  'name': 'Ravi Kumar',
                  'customer_email': 'ravi@visittest.com',
                  'phone': '9876543210',
                  'status': 'new',
                  'created_at': '2026-12-08T11:30:19.276192Z',
                  'followups': [
                    {
                      'id': 5,
                      'lead_id': 3,
                      'followup_type': 'call',
                      'subject': 'Followup call',
                      'status': 'pending',
                    },
                  ],
                },
              ],
            }),
            200,
          );
        }),
      );
      apiClient.setTokens(
        accessToken: 'my_leads_token',
        refreshToken: 'my_leads_refresh',
      );

      final repo = SalesRepository(apiClient: apiClient);
      final leads = await repo.fetchMyLeads();

      expect(authHeader, 'Bearer my_leads_token');
      expect(leads.length, 1);
      expect(leads[0].id, '3');
      expect(leads[0].followups.length, 1);
      expect(leads[0].followups[0].subject, 'Followup call');
    },
  );

  testWidgets(
    'Team Leads calls GET /leads/team-leads/ with Authorization header',
    (WidgetTester tester) async {
      String? authHeader;
      final apiClient = ApiClient(
        client: MockClient((request) async {
          expect(request.method, 'GET');
          expect(request.url.path, '/leads/team-leads/');
          authHeader = request.headers['Authorization'];
          return http.Response(
            jsonEncode({
              'count': 1,
              'next': null,
              'previous': null,
              'results': [
                {
                  'id': 4,
                  'company_name': 'Team Co',
                  'name': 'Priya',
                  'phone': '9000011111',
                  'status': 'contacted',
                  'created_at': '2026-12-20T10:00:00Z',
                },
              ],
            }),
            200,
          );
        }),
      );
      apiClient.setTokens(
        accessToken: 'team_leads_token',
        refreshToken: 'team_leads_refresh',
      );

      final repo = SalesRepository(apiClient: apiClient);
      final leads = await repo.fetchTeamLeads();

      expect(authHeader, 'Bearer team_leads_token');
      expect(leads.length, 1);
      expect(leads[0].id, '4');
      expect(leads[0].status, 'Contacted');
    },
  );

  testWidgets(
    'Map Users calls POST /map-parent-children/ with string parent_id and int children_ids',
    (WidgetTester tester) async {
      String? authHeader;
      Map<String, dynamic>? sentBody;

      final apiClient = ApiClient(
        client: MockClient((request) async {
          expect(request.method, 'POST');
          expect(request.url.path, '/map-parent-children/');
          authHeader = request.headers['Authorization'];
          sentBody = jsonDecode(request.body) as Map<String, dynamic>;
          return http.Response(jsonEncode({'status': 'mapped'}), 200);
        }),
      );
      apiClient.setTokens(
        accessToken: 'map_token',
        refreshToken: 'map_refresh',
      );

      final repo = SalesRepository(apiClient: apiClient);
      final mapping = await repo.saveUserMapping(
        parentUserId: '4',
        mappedUserIds: const ['5', '6', '7'],
      );

      expect(authHeader, 'Bearer map_token');
      expect(sentBody!['parent_id'], isA<String>());
      expect(sentBody!['parent_id'], '4');
      expect(sentBody!['children_ids'], [5, 6, 7]);
      expect(mapping.parentUserId, '4');
      expect(mapping.mappedUserIds, ['5', '6', '7']);
    },
  );

  testWidgets(
    'Unmap Users calls POST /unmap-parent-children/ with string parent_id and int children_ids',
    (WidgetTester tester) async {
      String? authHeader;
      Map<String, dynamic>? sentBody;

      final apiClient = ApiClient(
        client: MockClient((request) async {
          expect(request.method, 'POST');
          expect(request.url.path, '/unmap-parent-children/');
          authHeader = request.headers['Authorization'];
          sentBody = jsonDecode(request.body) as Map<String, dynamic>;
          return http.Response(jsonEncode({'status': 'unmapped'}), 200);
        }),
      );
      apiClient.setTokens(
        accessToken: 'unmap_token',
        refreshToken: 'unmap_refresh',
      );

      final repo = SalesRepository(apiClient: apiClient);
      await repo.unmapUserMapping(
        parentUserId: '4',
        childUserIds: const ['5', '6', '7'],
      );

      expect(authHeader, 'Bearer unmap_token');
      expect(sentBody!['parent_id'], isA<String>());
      expect(sentBody!['parent_id'], '4');
      expect(sentBody!['children_ids'], [5, 6, 7]);
    },
  );

  testWidgets(
    'List Parent Mappings calls GET /list-mappings/{parentId}/ with Authorization header',
    (WidgetTester tester) async {
      String? authHeader;
      final apiClient = ApiClient(
        client: MockClient((request) async {
          expect(request.method, 'GET');
          expect(request.url.path, '/list-mappings/4/');
          authHeader = request.headers['Authorization'];
          return http.Response(
            jsonEncode({
              'parent': 4,
              'children': [
                {
                  'mapping_id': 1,
                  'child_id': 5,
                  'child_name': 'vijayakumar',
                  'start_date': '2026-12-21T09:29:40.393379Z',
                  'end_date': null,
                },
              ],
            }),
            200,
          );
        }),
      );
      apiClient.setTokens(
        accessToken: 'list_map_token',
        refreshToken: 'list_map_refresh',
      );

      final repo = SalesRepository(apiClient: apiClient);
      final mapping = await repo.fetchParentMapping('4');

      expect(authHeader, 'Bearer list_map_token');
      expect(mapping, isNotNull);
      expect(mapping!.parentUserId, '4');
      expect(mapping.mappedUserIds, ['5']);
      expect(mapping.children.length, 1);
      expect(mapping.children[0].childName, 'vijayakumar');
    },
  );

  testWidgets(
    'List All Mappings calls GET /list-all-mappings/ handling array and single-object responses',
    (WidgetTester tester) async {
      var call = 0;
      String? authHeader;
      final apiClient = ApiClient(
        client: MockClient((request) async {
          expect(request.method, 'GET');
          expect(request.url.path, '/list-all-mappings/');
          authHeader = request.headers['Authorization'];
          call++;
          if (call == 1) {
            return http.Response(
              jsonEncode([
                {
                  'parent': 4,
                  'children': [
                    {'mapping_id': 1, 'child_id': 5, 'child_name': 'vijay'},
                  ],
                },
              ]),
              200,
            );
          }
          return http.Response(
            jsonEncode({
              'parent': 4,
              'children': [
                {'mapping_id': 1, 'child_id': 5, 'child_name': 'vijay'},
              ],
            }),
            200,
          );
        }),
      );
      apiClient.setTokens(
        accessToken: 'all_map_token',
        refreshToken: 'all_map_refresh',
      );

      final repo = SalesRepository(apiClient: apiClient);
      final fromArray = await repo.fetchUserMappings();
      final fromObject = await repo.fetchUserMappings();

      expect(authHeader, 'Bearer all_map_token');
      expect(fromArray.length, 1);
      expect(fromArray[0].parentUserId, '4');
      expect(fromObject.length, 1);
      expect(fromObject[0].mappedUserIds, ['5']);
    },
  );

  testWidgets(
    'Add Followup calls POST /lead-followups/ with string latitude/longitude and Authorization header',
    (WidgetTester tester) async {
      String? authHeader;
      Map<String, dynamic>? sentBody;

      final apiClient = ApiClient(
        client: MockClient((request) async {
          expect(request.method, 'POST');
          expect(request.url.path, '/lead-followups/');
          authHeader = request.headers['Authorization'];
          sentBody = jsonDecode(request.body) as Map<String, dynamic>;
          return http.Response(jsonEncode({'id': 10, ...sentBody!}), 201);
        }),
      );
      apiClient.setTokens(
        accessToken: 'fu_post_token',
        refreshToken: 'fu_post_refresh',
      );

      final repo = SalesRepository(apiClient: apiClient);
      await repo.scheduleLeadFollowUp(
        lead: LeadModel(
          id: '3',
          name: 'Ravi',
          phone: '9876543210',
          status: 'New',
          source: 'Manual',
          createdAt: DateTime(2026, 12, 8),
        ),
        followupType: 'call',
        subject: 'Postman test call',
        followUpNotes: 'Collection test',
        status: 'pending',
        followupDate: DateTime.utc(2027, 1, 15, 10),
        nextFollowUpAt: DateTime.utc(2027, 1, 20, 10),
        latitude: '13.101456',
        longitude: '80.200531',
        locationAddress: 'Near Chennai office',
        sendParentEmails: true,
      );

      expect(authHeader, 'Bearer fu_post_token');
      expect(sentBody!['lead_id'], '3');
      expect(sentBody!['followup_type'], 'call');
      expect(sentBody!['subject'], 'Postman test call');
      expect(sentBody!['remarks'], 'Collection test');
      expect(sentBody!['status'], 'pending');
      expect(sentBody!['latitude'], isA<String>());
      expect(sentBody!['latitude'], '13.101456');
      expect(sentBody!['longitude'], isA<String>());
      expect(sentBody!['longitude'], '80.200531');
      expect(sentBody!['location_address'], 'Near Chennai office');
      expect(sentBody!['send_parent_emails'], isTrue);
    },
  );

  testWidgets(
    'List Followups calls GET /lead-followups?lead={leadId} with Authorization header',
    (WidgetTester tester) async {
      String? authHeader;
      String? requestedUri;

      final apiClient = ApiClient(
        client: MockClient((request) async {
          expect(request.method, 'GET');
          authHeader = request.headers['Authorization'];
          requestedUri = request.url.toString();
          return http.Response(
            jsonEncode([
              {
                'id': 5,
                'lead_id': 3,
                'followup_type': 'call',
                'subject': 'Postman test call',
                'remarks': 'Collection test',
                'status': 'pending',
                'followup_date': '2027-01-15T10:00:00Z',
                'created_by_email': 'developer5win@gmail.com',
              },
            ]),
            200,
          );
        }),
      );
      apiClient.setTokens(
        accessToken: 'fu_list_token',
        refreshToken: 'fu_list_refresh',
      );

      final repo = SalesRepository(apiClient: apiClient);
      final items = await repo.fetchLeadFollowUps('3');

      expect(authHeader, 'Bearer fu_list_token');
      expect(
        requestedUri,
        'https://crm.freightengage.com/lead-followups?lead=3',
      );
      expect(items.length, 1);
      expect(items[0].id, '5');
      expect(items[0].subject, 'Postman test call');
      expect(items[0].status, 'pending');
    },
  );

  testWidgets(
    'List Lead API sends GET /leads/ with Authorization header and status=<new|contacted|qualified|lost|won> query parameter',
    (WidgetTester tester) async {
      final recordedRequests = <http.Request>[];
      final sampleByStatus = <String, List<Map<String, dynamic>>>{
        'new': [
          {
            'id': '1',
            'company_name': 'Alpha New Logistics',
            'contact_name': 'Ramesh',
            'phone': '+91 90000 11111',
            'status': 'new',
            'lead_level': 'High',
          },
        ],
        'contacted': [
          {
            'id': '2',
            'company_name': 'Beta Contacted Freight',
            'contact_name': 'Sita',
            'phone': '+91 90000 22222',
            'status': 'contacted',
            'lead_level': 'Medium',
          },
        ],
        'qualified': [
          {
            'id': '3',
            'company_name': 'Gamma Qualified Cargo',
            'contact_name': 'Vikram',
            'phone': '+91 90000 33333',
            'status': 'qualified',
            'lead_level': 'High',
          },
        ],
        'lost': [
          {
            'id': '4',
            'company_name': 'Delta Lost Shipping',
            'contact_name': 'Manoj',
            'phone': '+91 90000 44444',
            'status': 'lost',
            'lead_level': 'Low',
          },
        ],
        'won': [
          {
            'id': '5',
            'company_name': 'Omega Won Marine',
            'contact_name': 'Kavya',
            'phone': '+91 90000 55555',
            'status': 'won',
            'lead_level': 'High',
          },
        ],
      };

      final mockClient = MockClient((request) async {
        recordedRequests.add(request);
        if (request.url.path == '/auth/jwt/create/') {
          return http.Response(
            jsonEncode({'access': 'live_tok_999', 'refresh': 'ref_999'}),
            200,
          );
        }
        if (request.url.path == '/leads/') {
          expect(request.method, 'GET');
          expect(request.headers['Authorization'], 'Bearer live_tok_999');
          final status = request.url.queryParameters['status'];
          final payload = status == null
              ? sampleByStatus.values.expand((e) => e).toList()
              : (sampleByStatus[status] ?? const []);
          return http.Response(jsonEncode({'results': payload}), 200);
        }
        return http.Response('Not found', 404);
      });

      final repo = SalesRepository(apiClient: ApiClient(client: mockClient));
      await repo.loginWithJwt(email: 'win@gmail.com', password: '123456');

      for (final status in const [
        'new',
        'contacted',
        'qualified',
        'lost',
        'won',
      ]) {
        final result = await repo.fetchLeads(status: status);
        expect(result.length, 1);
        expect(result.first.status.toLowerCase(), status);
        final lastReq = recordedRequests.last;
        expect(
          lastReq.url.toString(),
          'https://crm.freightengage.com/leads/?status=$status',
        );
        expect(lastReq.headers['Authorization'], 'Bearer live_tok_999');
      }

      tester.view.physicalSize = const Size(360, 800);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);

      await tester.pumpWidget(
        SalesApp(repository: repo, initialAuthenticated: true),
      );
      await tester.pumpAndSettle();

      await tester.tap(find.text('Leads'));
      await tester.pumpAndSettle();

      expect(find.text('5 Leads'), findsOneWidget);
      expect(find.text('Alpha New Logistics'), findsOneWidget);

      final wonChip = find.byKey(const ValueKey('lead_status_filter_won'));
      await tester.ensureVisible(wonChip);
      await tester.pumpAndSettle();
      await tester.tap(wonChip);
      await tester.pumpAndSettle();

      expect(
        recordedRequests.last.url.toString(),
        'https://crm.freightengage.com/leads/?status=won',
      );
      expect(find.text('1 Leads'), findsOneWidget);
      expect(find.text('Omega Won Marine'), findsOneWidget);
      expect(find.text('Alpha New Logistics'), findsNothing);

      final qualifiedChip =
          find.byKey(const ValueKey('lead_status_filter_qualified'));
      await tester.ensureVisible(qualifiedChip);
      await tester.pumpAndSettle();
      await tester.tap(qualifiedChip);
      await tester.pumpAndSettle();

      expect(
        recordedRequests.last.url.toString(),
        'https://crm.freightengage.com/leads/?status=qualified',
      );
      expect(find.text('Gamma Qualified Cargo'), findsOneWidget);
      expect(find.text('Omega Won Marine'), findsNothing);
    },
  );

  testWidgets(
    'Login fetches /auth/users/me/ and shows Employee tab only for Admin or Team Lead',
    (tester) async {
      var activeRole = 'Staff';
      var meCallCount = 0;

      final mockClient = MockClient((request) async {
        if (request.url.path == '/auth/jwt/create/') {
          return http.Response(
            jsonEncode({'access': 'role_tok_1', 'refresh': 'role_ref_1'}),
            200,
          );
        }
        if (request.url.path == '/auth/users/me/') {
          meCallCount++;
          expect(request.method, 'GET');
          expect(request.headers['Authorization'], 'Bearer role_tok_1');
          return http.Response(
            jsonEncode({
              'id': 8,
              'email': 'chithika@mpconsol.co.in',
              'phone': '9632587510',
              'first_name': 'Chithika',
              'last_name': 's',
              'profile_picture': null,
              'is_active': true,
              'is_staff': false,
              'is_superuser': false,
              'role': activeRole,
              'created_at': '2026-12-22T10:55:17.315017Z',
              'group_names': [],
              'client': 3,
            }),
            200,
          );
        }
        return http.Response('Not found', 404);
      });

      tester.view.physicalSize = const Size(360, 800);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);

      // 1. Staff role -> hides Employee from bottom NavigationBar
      final staffRepo = SalesRepository(apiClient: ApiClient(client: mockClient));
      await tester.pumpWidget(
        SalesApp(key: UniqueKey(), repository: staffRepo),
      );
      await tester.pumpAndSettle();

      await tester.enterText(
        find.byType(TextFormField).at(0),
        'chithika@mpconsol.co.in',
      );
      await tester.enterText(find.byType(TextFormField).at(1), 'Secret123');
      await tester.tap(find.text('Sign In'));
      await tester.pumpAndSettle();

      expect(meCallCount, greaterThanOrEqualTo(1));
      expect(find.byType(NavigationBar), findsOneWidget);
      expect(
        find.descendant(
          of: find.byType(NavigationBar),
          matching: find.text('Employee'),
        ),
        findsNothing,
      );

      // 2. Team Lead role -> shows Employee in bottom NavigationBar
      activeRole = 'Team Lead';
      final tlRepo = SalesRepository(apiClient: ApiClient(client: mockClient));
      await tlRepo.loginWithJwt(
        email: 'tl@mpconsol.co.in',
        password: 'Secret123',
      );
      await tester.pumpWidget(
        SalesApp(
          key: UniqueKey(),
          repository: tlRepo,
          initialAuthenticated: true,
        ),
      );
      await tester.pumpAndSettle();

      expect(
        find.descendant(
          of: find.byType(NavigationBar),
          matching: find.text('Employee'),
        ),
        findsOneWidget,
      );

      // 3. Admin role -> shows Employee in bottom NavigationBar
      activeRole = 'Admin';
      final adminRepo = SalesRepository(apiClient: ApiClient(client: mockClient));
      await adminRepo.loginWithJwt(
        email: 'admin@mpconsol.co.in',
        password: 'Secret123',
      );
      await tester.pumpWidget(
        SalesApp(
          key: UniqueKey(),
          repository: adminRepo,
          initialAuthenticated: true,
        ),
      );
      await tester.pumpAndSettle();

      expect(
        find.descendant(
          of: find.byType(NavigationBar),
          matching: find.text('Employee'),
        ),
        findsOneWidget,
      );
    },
  );

  testWidgets(
    'Register screen enforces expires_in_seconds & complete_within_seconds windows and requires Resend OTP on expiry',
    (WidgetTester tester) async {
      var sendOtpCount = 0;
      var verifyOtpCount = 0;
      var otpExpireSeconds = 2;
      var completeWithinSeconds = 2;

      final apiClient = ApiClient(
        client: MockClient((request) async {
          if (request.url.path == '/register/email-status/') {
            return http.Response(
              jsonEncode({
                'status': 'success',
                'message': 'Complete OTP verification first.',
                'email': 'developer5win@gmail.com',
                'already_registered': false,
                'otp_pending': false,
                'verified_ready_to_register': false,
              }),
              200,
            );
          }
          if (request.url.path == '/register/send-otp/') {
            sendOtpCount++;
            return http.Response(
              jsonEncode({
                'status': 'success',
                'message': 'OTP sent to your email.',
                'email': 'developer5win@gmail.com',
                'expires_in_seconds': otpExpireSeconds,
              }),
              200,
            );
          }
          if (request.url.path == '/register/verify-otp/') {
            verifyOtpCount++;
            return http.Response(
              jsonEncode({
                'status': 'success',
                'message': 'Email verified. You can complete registration.',
                'email': 'developer5win@gmail.com',
                'email_verified_for_registration': true,
                'complete_within_seconds': completeWithinSeconds,
              }),
              200,
            );
          }
          return http.Response('Not found', 404);
        }),
      );
      final repo = SalesRepository(apiClient: apiClient);

      tester.view.physicalSize = const Size(360, 800);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);

      await tester.pumpWidget(
        SalesApp(key: UniqueKey(), repository: repo),
      );
      await tester.pumpAndSettle();

      await tester.ensureVisible(
        find.text("Don't have an account? Create Account"),
      );
      await tester.tap(find.text("Don't have an account? Create Account"));
      await tester.pumpAndSettle();

      await tester.enterText(
        find.widgetWithText(TextFormField, 'Enter first name'),
        'Dev',
      );
      await tester.enterText(
        find.widgetWithText(TextFormField, 'Enter last name'),
        'Win',
      );
      await tester.enterText(
        find.widgetWithText(TextFormField, 'Enter your email'),
        'developer5win@gmail.com',
      );

      // 1. Send OTP -> 2s expires_in_seconds expires -> forces Resend OTP
      await tester.tap(find.text('Send OTP'));
      await tester.pumpAndSettle();
      expect(sendOtpCount, 1);
      expect(find.text('Expires in 00:02'), findsOneWidget);

      await tester.pump(const Duration(seconds: 3));
      await tester.pump();
      expect(find.text('OTP expired. Please resend OTP.'), findsOneWidget);
      expect(find.text('Resend OTP'), findsOneWidget);
      expect(
        find.widgetWithText(TextFormField, 'Enter 6-digit OTP'),
        findsNothing,
      );

      // 2. Resend OTP with 600s -> Verify OTP -> 2s complete_within_seconds expires
      otpExpireSeconds = 600;
      await tester.tap(find.text('Resend OTP'));
      await tester.pumpAndSettle();
      expect(sendOtpCount, 2);
      expect(find.text('Expires in 10:00'), findsOneWidget);

      await tester.enterText(
        find.widgetWithText(TextFormField, 'Enter 6-digit OTP'),
        '123456',
      );
      await tester.tap(find.text('Verify OTP'));
      await tester.pumpAndSettle();

      expect(verifyOtpCount, 1);
      expect(
        find.text('Email verified. You can complete registration.'),
        findsAtLeastNWidgets(1),
      );
      expect(find.text('Complete registration within 00:02'), findsOneWidget);

      await tester.pump(const Duration(seconds: 3));
      await tester.pump();

      expect(
        find.text(
          'OTP verification window expired. Please resend OTP to verify your email.',
        ),
        findsOneWidget,
      );
      expect(find.text('Resend OTP'), findsOneWidget);
      expect(
        find.widgetWithText(ElevatedButton, 'Create Account'),
        findsNothing,
      );

      // 3. Resend OTP and verify with 1800s window
      completeWithinSeconds = 1800;
      await tester.tap(find.text('Resend OTP'));
      await tester.pumpAndSettle();
      expect(sendOtpCount, 3);

      await tester.enterText(
        find.widgetWithText(TextFormField, 'Enter 6-digit OTP'),
        '123456',
      );
      await tester.tap(find.text('Verify OTP'));
      await tester.pumpAndSettle();
      expect(find.text('Complete registration within 30:00'), findsOneWidget);
    },
  );

  testWidgets(
    'Session persists across app restarts and logs out only when token refresh/request fails with 401',
    (WidgetTester tester) async {
      SharedPreferences.setMockInitialValues({});
      var expireWith401 = false;
      var serverError500 = false;

      MockClient createClient() => MockClient((request) async {
            if (request.url.path == '/auth/jwt/create/') {
              return http.Response(
                jsonEncode({
                  'access': 'persisted_access_1',
                  'refresh': 'persisted_refresh_1',
                }),
                200,
              );
            }
            if (request.url.path == '/auth/jwt/refresh/') {
              if (expireWith401) {
                return http.Response(
                  jsonEncode({'detail': 'Token is invalid or expired'}),
                  401,
                );
              }
              return http.Response(
                jsonEncode({
                  'access': 'persisted_access_2',
                  'refresh': 'persisted_refresh_2',
                }),
                200,
              );
            }
            if (request.url.path == '/auth/users/me/') {
              if (expireWith401) {
                return http.Response(
                  jsonEncode({'detail': 'Given token not valid'}),
                  401,
                );
              }
              if (serverError500) {
                return http.Response('Internal server error', 500);
              }
              return http.Response(
                jsonEncode({
                  'id': 8,
                  'email': 'chithika@mpconsol.co.in',
                  'phone': '9632587510',
                  'first_name': 'Chithika',
                  'last_name': 's',
                  'role': 'Staff',
                }),
                200,
              );
            }
            if (request.url.path == '/leads/') {
              if (expireWith401) {
                return http.Response(
                  jsonEncode({'detail': 'Token expired'}),
                  401,
                );
              }
              return http.Response('[]', 200);
            }
            return http.Response('Not found', 404);
          });

      tester.view.physicalSize = const Size(360, 800);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);

      // 1. Sign in -> saves tokens + profile into SharedPreferences
      final storage1 = SharedPreferencesAuthSessionStorage();
      final repo1 = SalesRepository(
        apiClient: ApiClient(client: createClient()),
        sessionStorage: storage1,
      );
      await tester.pumpWidget(
        SalesApp(key: UniqueKey(), repository: repo1),
      );
      await tester.pumpAndSettle();

      await tester.tap(find.text('Sign In'));
      await tester.pumpAndSettle();
      expect(find.text('Dashboard Overview'), findsOneWidget);

      // 2. Simulated app restart -> restores session and opens Dashboard directly
      final storage2 = SharedPreferencesAuthSessionStorage();
      final restored = await storage2.load();
      expect(restored, isNotNull);
      expect(restored!.accessToken, 'persisted_access_1');
      expect(restored.refreshToken, 'persisted_refresh_1');
      expect(restored.profile?.email, 'chithika@mpconsol.co.in');

      final apiClient2 = ApiClient(client: createClient())
        ..setTokens(
          accessToken: restored.accessToken,
          refreshToken: restored.refreshToken,
        );
      final repo2 = SalesRepository(
        apiClient: apiClient2,
        sessionStorage: storage2,
      );

      // Even if a non-401 (500) error occurs, user stays logged in
      serverError500 = true;
      await tester.pumpWidget(
        SalesApp(
          key: UniqueKey(),
          repository: repo2,
          initialAuthenticated: true,
          initialProfile: restored.profile,
        ),
      );
      await tester.pumpAndSettle();
      expect(find.text('Dashboard Overview'), findsOneWidget);

      // 3. Manual Sign Out clears memory tokens + SharedPreferences and returns to LoginScreen
      await tester.tap(find.byTooltip('Profile'));
      await tester.pumpAndSettle();
      await tester.scrollUntilVisible(
        find.text('Sign Out'),
        200,
        scrollable: find.byType(Scrollable).first,
      );
      await tester.tap(find.text('Sign Out'));
      await tester.pumpAndSettle();

      expect(find.text('Welcome Back'), findsOneWidget);
      expect(repo2.accessToken, isNull);
      expect(repo2.refreshToken, isNull);
      expect(repo2.hasTokens, isFalse);
      expect(await storage2.load(), isNull);

      // 4. When API + refresh both return 401 -> clears session, pops pushed routes, and logs out to LoginScreen
      final storage3 = SharedPreferencesAuthSessionStorage();
      await storage3.saveTokens(
        accessToken: 'expired_access',
        refreshToken: 'expired_refresh',
      );
      final apiClient3 = ApiClient(client: createClient())
        ..setTokens(
          accessToken: 'expired_access',
          refreshToken: 'expired_refresh',
        );
      final repo3 = SalesRepository(
        apiClient: apiClient3,
        sessionStorage: storage3,
      );
      serverError500 = false;
      expireWith401 = false;
      await tester.pumpWidget(
        SalesApp(
          key: UniqueKey(),
          repository: repo3,
          initialAuthenticated: true,
          initialProfile: restored.profile,
        ),
      );
      await tester.pumpAndSettle();

      expireWith401 = true;
      await tester.tap(find.byTooltip('Profile'));
      await tester.pumpAndSettle();

      expect(find.text('Welcome Back'), findsOneWidget);
      expect(
        find.text('Session expired. Please sign in again.'),
        findsOneWidget,
      );
      expect(repo3.hasTokens, isFalse);
      expect(await storage3.load(), isNull);
    },
  );

  testWidgets(
    'Add Lead UI submits POST /leads/ with location fields, custom_fields, and shows API errors inline',
    (WidgetTester tester) async {
      String? authHeader;
      String? contentType;
      Map<String, dynamic>? sentBody;
      final leadsStore = <Map<String, dynamic>>[];
      var failFirstPost = true;

      final apiClient = ApiClient(
        client: MockClient((request) async {
          if (request.url.path == '/custom-fields/' &&
              request.method == 'GET') {
            return http.Response(
              jsonEncode([
                {
                  'id': 2,
                  'client_id': 1,
                  'entity_type': 'lead',
                  'field_key': 'property_type',
                  'field_label': 'Property type',
                  'field_type': 'select',
                  'options': [
                    {'label': 'Apartment', 'value': 'apt'},
                    {'label': 'House', 'value': 'house'},
                  ],
                  'is_required': true,
                  'is_active': true,
                  'is_archived': false,
                  'sort_order': 10,
                  'section_name': '',
                  'created_at': '2026-12-19T11:55:10.350151Z',
                },
              ]),
              200,
            );
          }
          if (request.url.path == '/leads/' && request.method == 'GET') {
            return http.Response(jsonEncode(leadsStore), 200);
          }
          if (request.url.path == '/leads/' && request.method == 'POST') {
            authHeader = request.headers['Authorization'];
            contentType = request.headers['content-type'];
            sentBody = jsonDecode(request.body) as Map<String, dynamic>;
            if (failFirstPost) {
              failFirstPost = false;
              return http.Response(
                jsonEncode({'phone': ['Enter a valid phone number.']}),
                400,
              );
            }
            final created = {
              'id': 2,
              'client_id': 1,
              'user_id': 2,
              'company_name': sentBody!['company_name'],
              'name': sentBody!['name'],
              'customer_email': sentBody!['customer_email'],
              'phone': sentBody!['phone'],
              'address': sentBody!['address'],
              'latitude': '13.0827000',
              'longitude': '80.2707000',
              'location_address': sentBody!['location_address'],
              'remarks': sentBody!['remarks'],
              'status': 'new',
              'created_at': '2026-12-19T12:07:48.576308Z',
              'updated_at': '2026-12-19T12:07:48.576415Z',
              'custom_fields': [
                {
                  'field_key': 'property_type',
                  'field_label': 'Property type',
                  'field_type': 'select',
                  'value': 'apt',
                },
              ],
            };
            leadsStore.add(created);
            return http.Response(jsonEncode(created), 201);
          }
          return http.Response('[]', 200);
        }),
      )..setTokens(
          accessToken: 'lead_ui_access',
          refreshToken: 'lead_ui_refresh',
        );

      tester.view.physicalSize = const Size(420, 900);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);

      await tester.pumpWidget(
        SalesApp(
          repository: SalesRepository(apiClient: apiClient),
          initialAuthenticated: true,
        ),
      );
      await tester.pumpAndSettle();

      await tester.tap(find.text('Leads'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Add lead'));
      await tester.pumpAndSettle();

      await tester.enterText(
        find.widgetWithText(TextFormField, 'Enter company name'),
        'Acme Realty',
      );
      await tester.enterText(
        find.widgetWithText(TextFormField, 'Enter contact name'),
        'Jane Doe',
      );
      await tester.enterText(
        find.widgetWithText(TextFormField, 'Enter email address'),
        'jane@example.com',
      );
      await tester.enterText(
        find.widgetWithText(TextFormField, 'Enter phone number'),
        '9876543210',
      );
      await tester.enterText(
        find.widgetWithText(TextFormField, 'Enter address'),
        '12 MG Road, Chennai',
      );
      await tester.ensureVisible(
        find.widgetWithText(TextFormField, 'Enter location address'),
      );
      await tester.enterText(
        find.widgetWithText(TextFormField, 'Enter location address'),
        'Chennai, Tamil Nadu',
      );
      await tester.enterText(
        find.widgetWithText(TextFormField, 'e.g. 13.0827'),
        '13.0827',
      );
      await tester.enterText(
        find.widgetWithText(TextFormField, 'e.g. 80.2707'),
        '80.2707',
      );
      await tester.ensureVisible(
        find.widgetWithText(TextFormField, 'Enter remarks'),
      );
      await tester.enterText(
        find.widgetWithText(TextFormField, 'Enter remarks'),
        'Call back Friday',
      );

      final propertyDropdown = find.byType(DropdownButtonFormField<String>).last;
      await tester.ensureVisible(propertyDropdown);
      await tester.pumpAndSettle();
      await tester.tap(propertyDropdown);
      await tester.pumpAndSettle();
      await tester.tap(find.text('Apartment').last);
      await tester.pumpAndSettle();

      // First submit returns 400 -> inline error shown inside dialog
      await tester.ensureVisible(find.text('Save Lead'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Save Lead'));
      await tester.pumpAndSettle();
      expect(
        find.descendant(
          of: find.byType(Dialog),
          matching: find.text('Enter a valid phone number.'),
        ),
        findsOneWidget,
      );

      // Second submit succeeds (201) -> exact payload & Lead created
      await tester.ensureVisible(find.text('Save Lead'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Save Lead'));
      await tester.pumpAndSettle();

      expect(authHeader, 'Bearer lead_ui_access');
      expect(contentType, contains('application/json'));
      expect(sentBody, {
        'company_name': 'Acme Realty',
        'name': 'Jane Doe',
        'customer_email': 'jane@example.com',
        'phone': '9876543210',
        'address': '12 MG Road, Chennai',
        'latitude': 13.0827,
        'longitude': 80.2707,
        'location_address': 'Chennai, Tamil Nadu',
        'remarks': 'Call back Friday',
        'custom_fields': {'property_type': 'apt'},
      });
      expect(find.text('Acme Realty'), findsOneWidget);
      expect(find.text('Lead added successfully'), findsOneWidget);
    },
  );

  testWidgets(
    'Dashboard Stats calls GET /dashboard/stats/ with Authorization header and maps full response',
    (WidgetTester tester) async {
      String? authHeader;
      final apiClient = ApiClient(
        client: MockClient((request) async {
          expect(request.method, 'GET');
          expect(request.url.path, '/dashboard/stats/');
          authHeader = request.headers['Authorization'];
          return http.Response(
            jsonEncode({
              'total_leads': 5,
              'monthly_leads': 5,
              'weekly_leads': 3,
              'daily_leads': 0,
              'today_followups': 0,
              'leads_per_day': [
                {'day': '2026-12-22T00:00:00Z', 'count': 3},
              ],
              'total_users': 2,
              'active_users': 2,
              'scope': 'client',
              'followups_calendar': {
                'today': [],
                'missed': [
                  {
                    'id': 3,
                    'followup_type': 'call',
                    'subject': 'Postman test call',
                    'remarks': 'Collection completed',
                    'record_status': 'completed',
                    'followup_date': '2026-12-21T10:00:00Z',
                    'next_followup_date': '2026-12-22T10:00:00Z',
                    'calendar_date': '2026-12-22T10:00:00Z',
                    'calendar_source': 'next_followup_date',
                    'calendar_action': 'next_callback',
                    'calendar_status': 'scheduled',
                    'is_overdue': true,
                    'lead': {
                      'id': 2,
                      'name': 'Jane Doe',
                      'company_name': 'Acme Realty',
                      'phone': '9876543210',
                    },
                    'owner': {
                      'id': 2,
                      'email': 'bgs@gmail.com',
                      'first_name': 'BGS',
                      'last_name': '',
                      'is_self': true,
                      'is_team_member': false,
                    },
                  },
                  {
                    'id': 6,
                    'followup_type': 'call',
                    'subject': 'Postman test call',
                    'remarks': 'Collection completed',
                    'record_status': 'pending',
                    'followup_date': '2026-12-22T10:00:00Z',
                    'next_followup_date': null,
                    'calendar_date': '2026-12-22T10:00:00Z',
                    'calendar_source': 'followup_date',
                    'calendar_action': 'scheduled_followup',
                    'calendar_status': 'pending',
                    'is_overdue': true,
                    'lead': {
                      'id': 3,
                      'name': 'Kumar',
                      'company_name': 'BigEye Global Solution',
                      'phone': '9879870315',
                    },
                    'owner': {
                      'id': 2,
                      'email': 'bgs@gmail.com',
                      'first_name': 'BGS',
                      'last_name': '',
                      'is_self': true,
                      'is_team_member': false,
                    },
                  },
                ],
                'upcoming': [
                  {
                    'id': 4,
                    'followup_type': 'call',
                    'subject': 'Postman test call',
                    'remarks': 'Collection completed',
                    'record_status': 'completed',
                    'followup_date': '2026-12-26T10:00:00Z',
                    'next_followup_date': '2026-12-29T10:00:00Z',
                    'calendar_date': '2026-12-29T10:00:00Z',
                    'calendar_source': 'next_followup_date',
                    'calendar_action': 'next_callback',
                    'calendar_status': 'scheduled',
                    'is_overdue': false,
                    'lead': {
                      'id': 1,
                      'name': 'Postman Lead',
                      'company_name': 'Postman Test Company',
                      'phone': '9000000100',
                    },
                    'owner': {
                      'id': 2,
                      'email': 'bgs@gmail.com',
                      'first_name': 'BGS',
                      'last_name': '',
                      'is_self': true,
                      'is_team_member': false,
                    },
                  },
                  {
                    'id': 1,
                    'followup_type': 'call',
                    'subject': 'Postman test call',
                    'remarks': 'Collection completed',
                    'record_status': 'completed',
                    'followup_date': '2027-01-15T10:00:00Z',
                    'next_followup_date': '2027-01-20T10:00:00Z',
                    'calendar_date': '2027-01-20T10:00:00Z',
                    'calendar_source': 'next_followup_date',
                    'calendar_action': 'next_callback',
                    'calendar_status': 'scheduled',
                    'is_overdue': false,
                    'lead': {
                      'id': 2,
                      'name': 'Jane Doe',
                      'company_name': 'Acme Realty',
                      'phone': '9876543210',
                    },
                    'owner': {
                      'id': 2,
                      'email': 'bgs@gmail.com',
                      'first_name': 'BGS',
                      'last_name': '',
                      'is_self': true,
                      'is_team_member': false,
                    },
                  },
                  {
                    'id': 2,
                    'followup_type': 'call',
                    'subject': 'Postman test call',
                    'remarks': 'Collection completed',
                    'record_status': 'completed',
                    'followup_date': '2027-01-15T10:00:00Z',
                    'next_followup_date': '2027-01-20T10:00:00Z',
                    'calendar_date': '2027-01-20T10:00:00Z',
                    'calendar_source': 'next_followup_date',
                    'calendar_action': 'next_callback',
                    'calendar_status': 'scheduled',
                    'is_overdue': false,
                    'lead': {
                      'id': 2,
                      'name': 'Jane Doe',
                      'company_name': 'Acme Realty',
                      'phone': '9876543210',
                    },
                    'owner': {
                      'id': 2,
                      'email': 'bgs@gmail.com',
                      'first_name': 'BGS',
                      'last_name': '',
                      'is_self': true,
                      'is_team_member': false,
                    },
                  },
                ],
                'summary': {
                  'today_count': 0,
                  'missed_count': 2,
                  'upcoming_count': 3,
                },
              },
              'delegated_leads_count': 0,
              'transferred_leads_count': 5,
            }),
            200,
          );
        }),
      )..setTokens(
          accessToken: 'dash_access_token',
          refreshToken: 'dash_refresh_token',
        );

      final repo = SalesRepository(apiClient: apiClient);
      final summary = await repo.fetchDashboardSummary();

      expect(authHeader, 'Bearer dash_access_token');
      expect(summary.totalLeads, 5);
      expect(summary.monthlyLeadsCount, 5);
      expect(summary.weeklyLeadsCount, 3);
      expect(summary.todayLeadsAdded, 0);
      expect(summary.todayFollowUps, 0);
      expect(summary.totalUsers, 2);
      expect(summary.activeUsers, 2);
      expect(summary.scope, 'client');
      expect(summary.delegatedLeadsCount, 0);
      expect(summary.transferredLeadsCount, 5);
      expect(summary.leadsPerDay.length, 1);
      expect(summary.leadsPerDay[0].count, 3);
      // 2026-12-22 is a Tuesday -> index 1
      expect(summary.weeklyDayCounts[1], 3);

      final cal = summary.followupsCalendar!;
      expect(cal.todayCount, 0);
      expect(cal.missedCount, 2);
      expect(cal.upcomingCount, 3);
      expect(cal.missed[0].lead?.companyName, 'Acme Realty');
      expect(cal.missed[0].owner?.displayName, 'BGS');
      expect(cal.missed[0].isOverdue, isTrue);
      expect(cal.missed[1].lead?.companyName, 'BigEye Global Solution');
      expect(cal.upcoming[0].lead?.companyName, 'Postman Test Company');
      expect(summary.followUpCountsByDate[DateTime(2026, 12, 22)], 2);
      expect(summary.followUpCountsByDate[DateTime(2026, 12, 29)], 1);
      expect(summary.followUpCountsByDate[DateTime(2027, 1, 20)], 2);
    },
  );

  testWidgets(
    'Leads screen shows Floating Add lead button, saves partial Lead as Draft, resumes draft, and removes draft on submit',
    (WidgetTester tester) async {
      SharedPreferences.setMockInitialValues({});

      tester.view.physicalSize = const Size(420, 900);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);

      await tester.pumpWidget(const SalesApp(initialAuthenticated: true));
      await tester.pumpAndSettle();

      await tester.tap(find.text('Leads'));
      await tester.pumpAndSettle();

      // Add lead button is a FloatingActionButton
      expect(find.byType(FloatingActionButton), findsOneWidget);
      expect(find.text('Add lead'), findsOneWidget);

      // Open Add lead form -> enter partial info -> Save as Draft (no validation block!)
      await tester.tap(find.byType(FloatingActionButton));
      await tester.pumpAndSettle();
      await tester.enterText(
        find.widgetWithText(TextFormField, 'Enter company name'),
        'Draft Freight Co',
      );
      await tester.ensureVisible(find.text('Save as Draft'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Save as Draft'));
      await tester.pumpAndSettle();

      expect(find.text('Saved to drafts'), findsOneWidget);
      expect(find.text('Drafts (1)'), findsOneWidget);
      expect(find.text('Draft Freight Co'), findsOneWidget);

      // Resume draft -> complete required fields -> Save Lead -> draft removed
      await tester.tap(find.text('Draft Freight Co'));
      await tester.pumpAndSettle();
      expect(find.text('Resume draft'), findsOneWidget);
      expect(find.text('Update Draft'), findsOneWidget);

      await tester.enterText(
        find.widgetWithText(TextFormField, 'Enter contact name'),
        'Karthik',
      );
      await tester.enterText(
        find.widgetWithText(TextFormField, 'Enter phone number'),
        '9876500000',
      );
      await tester.ensureVisible(find.text('Save Lead'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Save Lead'));
      await tester.pumpAndSettle();

      expect(find.text('Drafts (1)'), findsNothing);
      expect(find.text('Draft Freight Co'), findsOneWidget);
    },
  );

  testWidgets(
    'Dashboard shows API-only empty state when no JWT token is present (no static mock numbers or fake percentages)',
    (WidgetTester tester) async {
      tester.view.physicalSize = const Size(360, 800);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);

      await tester.pumpWidget(const SalesApp(initialAuthenticated: true));
      await tester.pumpAndSettle();

      expect(find.text('Dashboard Overview'), findsOneWidget);
      expect(
        find.text('No dashboard data available. Sign in to load live stats.'),
        findsOneWidget,
      );
      expect(find.text('4 Users'), findsNothing);
      expect(find.text('100.0%'), findsNothing);
      expect(find.text('25.0%'), findsNothing);
      expect(find.text('16.5%'), findsNothing);
      expect(find.text('12.0%'), findsNothing);
    },
  );

  testWidgets(
    'Add Lead and Follow-up auto-fetch current GPS location, lat, lng, and send them to API',
    (WidgetTester tester) async {
      tester.view.physicalSize = const Size(400, 900);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);

      LocationService.testOverride = () async => const LocationFetchResult(
            latitude: 13.08268,
            longitude: 80.270718,
            address: 'MG Road, Chennai, Tamil Nadu, 600001',
          );
      addTearDown(() => LocationService.testOverride = null);

      Map<String, dynamic>? capturedLeadBody;
      Map<String, dynamic>? capturedFollowUpBody;

      final apiClient = ApiClient(
        client: MockClient((request) async {
          if (request.method == 'POST' && request.url.path == '/leads/') {
            capturedLeadBody =
                jsonDecode(request.body) as Map<String, dynamic>;
            return http.Response(
              jsonEncode({
                'id': 99,
                'company_name': capturedLeadBody!['company_name'],
                'name': capturedLeadBody!['name'],
                'phone': capturedLeadBody!['phone'],
                'latitude': capturedLeadBody!['latitude'].toString(),
                'longitude': capturedLeadBody!['longitude'].toString(),
                'location_address': capturedLeadBody!['location_address'],
                'status': 'new',
                'created_at': DateTime.now().toUtc().toIso8601String(),
                'updated_at': DateTime.now().toUtc().toIso8601String(),
              }),
              201,
            );
          }
          if (request.method == 'POST' &&
              request.url.path == '/lead-followups/') {
            capturedFollowUpBody =
                jsonDecode(request.body) as Map<String, dynamic>;
            return http.Response(
              jsonEncode({
                'id': 501,
                'lead': capturedFollowUpBody!['lead'],
                'followup_type': capturedFollowUpBody!['followup_type'],
                'subject': capturedFollowUpBody!['subject'],
                'remarks': capturedFollowUpBody!['remarks'],
                'status': capturedFollowUpBody!['status'],
                'latitude': capturedFollowUpBody!['latitude'],
                'longitude': capturedFollowUpBody!['longitude'],
                'location_address': capturedFollowUpBody!['location_address'],
              }),
              201,
            );
          }
          if (request.url.path == '/leads/') {
            if (capturedLeadBody != null) {
              return http.Response(
                jsonEncode([
                  {
                    'id': 99,
                    'company_name': capturedLeadBody!['company_name'],
                    'name': capturedLeadBody!['name'],
                    'phone': capturedLeadBody!['phone'],
                    'latitude': capturedLeadBody!['latitude'].toString(),
                    'longitude': capturedLeadBody!['longitude'].toString(),
                    'location_address': capturedLeadBody!['location_address'],
                    'status': 'new',
                    'created_at': DateTime.now().toUtc().toIso8601String(),
                  },
                ]),
                200,
              );
            }
            return http.Response('[]', 200);
          }
          if (request.url.path == '/leads/99/') {
            return http.Response(
              jsonEncode({
                'id': 99,
                'company_name': capturedLeadBody?['company_name'] ?? 'GPS Corp',
                'name': capturedLeadBody?['name'] ?? 'Vijay',
                'phone': capturedLeadBody?['phone'] ?? '9876543210',
                'latitude': '13.082680',
                'longitude': '80.270718',
                'location_address': 'MG Road, Chennai, Tamil Nadu, 600001',
                'status': 'new',
                'created_at': DateTime.now().toUtc().toIso8601String(),
              }),
              200,
            );
          }
          if (request.url.path == '/dashboard/stats/') {
            return http.Response(
              jsonEncode({
                'total_leads': 1,
                'monthly_leads': 1,
                'weekly_leads': 1,
                'daily_leads': 1,
                'today_followups': 0,
                'leads_per_day': [],
                'total_users': 1,
                'active_users': 1,
              }),
              200,
            );
          }
          return http.Response('[]', 200);
        }),
      )..setTokens(accessToken: 'gps_access', refreshToken: 'gps_refresh');

      await tester.pumpWidget(
        SalesApp(
          repository: SalesRepository(apiClient: apiClient),
          initialAuthenticated: true,
        ),
      );
      await tester.pumpAndSettle();

      await tester.tap(find.text('Leads'));
      await tester.pumpAndSettle();

      // Open Add lead -> GPS auto-fetches lat, lng, and location address
      await tester.tap(find.text('Add lead'));
      await tester.pumpAndSettle();

      expect(find.text('13.082680'), findsOneWidget);
      expect(find.text('80.270718'), findsOneWidget);
      expect(
        find.text('MG Road, Chennai, Tamil Nadu, 600001'),
        findsOneWidget,
      );

      await tester.enterText(
        find.widgetWithText(TextFormField, 'Enter company name'),
        'GPS Corp',
      );
      await tester.enterText(
        find.widgetWithText(TextFormField, 'Enter contact name'),
        'Vijay',
      );
      await tester.enterText(
        find.widgetWithText(TextFormField, 'Enter phone number'),
        '9876543210',
      );
      await tester.ensureVisible(find.text('Save Lead'));
      await tester.tap(find.text('Save Lead'));
      await tester.pumpAndSettle();

      expect(capturedLeadBody, isNotNull);
      expect(capturedLeadBody!['latitude'], 13.08268);
      expect(capturedLeadBody!['longitude'], 80.270718);
      expect(
        capturedLeadBody!['location_address'],
        'MG Road, Chennai, Tamil Nadu, 600001',
      );

      // Open Lead Details -> Reschedule is hidden -> open Follow-up -> GPS auto-fetches
      ScaffoldMessenger.of(tester.element(find.text('GPS Corp')))
          .clearSnackBars();
      await tester.pumpAndSettle();
      await tester.tap(find.text('GPS Corp'));
      await tester.pumpAndSettle();
      expect(find.text('Reschedule'), findsNothing);

      ScaffoldMessenger.of(tester.element(find.text('Follow-up')))
          .clearSnackBars();
      await tester.pumpAndSettle();
      await tester.tap(find.text('Follow-up'));
      await tester.pumpAndSettle();
      expect(
        find.text('Lat: 13.082680 • Lng: 80.270718'),
        findsOneWidget,
      );
      expect(
        find.text('MG Road, Chennai, Tamil Nadu, 600001'),
        findsOneWidget,
      );

      await tester.enterText(
        find.widgetWithText(TextFormField, 'Enter follow-up notes...'),
        'Visited office location',
      );
      await tester.ensureVisible(find.text('Save Follow-up'));
      await tester.tap(find.text('Save Follow-up'));
      await tester.pumpAndSettle();

      expect(capturedFollowUpBody, isNotNull);
      expect(capturedFollowUpBody!['latitude'], '13.082680');
      expect(capturedFollowUpBody!['longitude'], '80.270718');
      expect(
        capturedFollowUpBody!['location_address'],
        'MG Road, Chennai, Tamil Nadu, 600001',
      );
      expect(find.textContaining('Lead Successful'), findsOneWidget);
    },
  );

  test('LocationService.compareDistance categorizes <=5 km green, >10 km orange, >50 km red', () {
    // Same point / ~1 km -> green
    final near = LocationService.compareDistance(
      leadLat: 13.0827,
      leadLng: 80.2707,
      followUpLat: 13.0910,
      followUpLng: 80.2707,
    );
    expect(near, isNotNull);
    expect(near!.level, ProximityLevel.withinRange);
    expect(near.label, contains('Lead Successful'));

    // ~15 km -> orange
    final mid = LocationService.compareDistance(
      leadLat: 13.0827,
      leadLng: 80.2707,
      followUpLat: 13.2170,
      followUpLng: 80.2707,
    );
    expect(mid, isNotNull);
    expect(mid!.level, ProximityLevel.moderate);
    expect(mid.label, contains('>10 km'));

    // ~100 km -> red
    final far = LocationService.compareDistance(
      leadLat: 13.0827,
      leadLng: 80.2707,
      followUpLat: 14.0000,
      followUpLng: 80.2707,
    );
    expect(far, isNotNull);
    expect(far!.level, ProximityLevel.far);
    expect(far.label, contains('>50 km'));
  });

  testWidgets(
    'Add Lead checkbox adds Instant Quotation & Meeting note into POST /leads/ remarks',
    (WidgetTester tester) async {
      tester.view.physicalSize = const Size(420, 920);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);

      Map<String, dynamic>? capturedLeadBody;
      final apiClient = ApiClient(
        client: MockClient((request) async {
          if (request.method == 'POST' && request.url.path == '/leads/') {
            capturedLeadBody =
                jsonDecode(request.body) as Map<String, dynamic>;
            return http.Response(
              jsonEncode({
                'id': 123,
                'company_name': capturedLeadBody!['company_name'],
                'name': capturedLeadBody!['name'],
                'phone': capturedLeadBody!['phone'],
                'remarks': capturedLeadBody!['remarks'],
                'status': 'new',
                'created_at': DateTime.now().toUtc().toIso8601String(),
              }),
              201,
            );
          }
          if (request.url.path == '/dashboard/stats/') {
            return http.Response(
              jsonEncode({
                'total_leads': 1,
                'monthly_leads': 1,
                'weekly_leads': 1,
                'daily_leads': 1,
                'today_followups': 0,
                'leads_per_day': [],
                'total_users': 1,
                'active_users': 1,
              }),
              200,
            );
          }
          return http.Response('[]', 200);
        }),
      )..setTokens(accessToken: 'qm_access', refreshToken: 'qm_refresh');

      await tester.pumpWidget(
        SalesApp(
          repository: SalesRepository(apiClient: apiClient),
          initialAuthenticated: true,
        ),
      );
      await tester.pumpAndSettle();

      await tester.tap(find.text('Leads'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Add lead'));
      await tester.pumpAndSettle();

      await tester.enterText(
        find.widgetWithText(TextFormField, 'Enter company name'),
        'QuickQuote Pvt Ltd',
      );
      await tester.enterText(
        find.widgetWithText(TextFormField, 'Enter contact name'),
        'Suresh',
      );
      await tester.enterText(
        find.widgetWithText(TextFormField, 'Enter phone number'),
        '9876543211',
      );

      // Tap checkbox before Save Lead -> select Meeting -> enter note
      await tester.tap(find.text('Instant Quotation / Meeting'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Meeting'));
      await tester.pumpAndSettle();
      await tester.enterText(
        find.widgetWithText(
          TextFormField,
          'Enter quotation / meeting note...',
        ),
        'Send PDF quote and meet at 4 PM',
      );
      await tester.tap(find.text('Save Lead'));
      await tester.pumpAndSettle();

      expect(capturedLeadBody, isNotNull);
      expect(
        capturedLeadBody!['remarks'],
        contains('[Instant Quotation, Meeting] Send PDF quote and meet at 4 PM'),
      );
    },
  );

  test(
    'Create Employee calls POST /users/ multipart/form-data with Authorization header and profile_picture',
    () async {
      http.BaseRequest? capturedRequest;
      String? capturedBody;

      final apiClient = ApiClient(
        client: MockClient.streaming((request, bodyStream) async {
          capturedRequest = request;
          final bytes = await bodyStream.toBytes();
          capturedBody = utf8.decode(bytes, allowMalformed: true);
          return http.StreamedResponse(
            Stream.value(
              utf8.encode(
                jsonEncode({
                  'id': 42,
                  'email': 'employee@example.com',
                  'phone': '9876543210',
                  'first_name': 'Jane',
                  'last_name': 'Doe',
                  'is_active': true,
                  'profile_picture': '/media/profiles/profile.jpg',
                }),
              ),
            ),
            201,
            headers: {'content-type': 'application/json'},
          );
        }),
      )..setTokens(accessToken: 'emp_access', refreshToken: 'emp_refresh');

      final repo = SalesRepository(apiClient: apiClient);
      final created = await repo.createEmployee(
        email: 'employee@example.com',
        password: 'Password@123',
        phone: '9876543210',
        firstName: 'Jane',
        lastName: 'Doe',
        isActive: true,
        avatarBytes: Uint8List.fromList([137, 80, 78, 71]),
      );

      expect(capturedRequest, isNotNull);
      expect(capturedRequest!.method, 'POST');
      expect(capturedRequest!.url.path, '/users/');
      expect(
        capturedRequest!.headers['Authorization'],
        'Bearer emp_access',
      );
      expect(
        capturedRequest!.headers['content-type'],
        contains('multipart/form-data'),
      );
      expect(capturedBody, contains('name="email"'));
      expect(capturedBody, contains('employee@example.com'));
      expect(capturedBody, contains('name="password"'));
      expect(capturedBody, contains('Password@123'));
      expect(capturedBody, contains('name="phone"'));
      expect(capturedBody, contains('9876543210'));
      expect(capturedBody, contains('name="first_name"'));
      expect(capturedBody, contains('Jane'));
      expect(capturedBody, contains('name="last_name"'));
      expect(capturedBody, contains('Doe'));
      expect(capturedBody, contains('name="is_active"'));
      expect(capturedBody, contains('true'));
      expect(capturedBody, contains('name="profile_picture"'));
      expect(capturedBody, contains('filename="profile.jpg"'));

      expect(created.id, '42');
      expect(created.email, 'employee@example.com');
      expect(created.firstName, 'Jane');
      expect(created.lastName, 'Doe');
      expect(created.phone, '9876543210');
      expect(created.isActive, isTrue);
      expect(
        created.avatarUrl,
        'https://crm.freightengage.com/media/profiles/profile.jpg',
      );
    },
  );

  test(
    'Employee List calls GET /users/ with Authorization header and maps response',
    () async {
      http.Request? capturedRequest;
      final apiClient = ApiClient(
        client: MockClient((request) async {
          capturedRequest = request;
          return http.Response(
            jsonEncode([
              {
                'id': 1,
                'email': 'jane@example.com',
                'phone': '9876543210',
                'first_name': 'Jane',
                'last_name': 'Doe',
                'is_active': true,
                'profile_picture': '/media/profiles/jane.jpg',
              },
              {
                'id': 2,
                'email': 'john@example.com',
                'phone': '9000000001',
                'first_name': 'John',
                'last_name': 'Smith',
                'is_active': false,
              },
            ]),
            200,
          );
        }),
      )..setTokens(accessToken: 'list_emp_access', refreshToken: 'list_ref');

      final repo = SalesRepository(apiClient: apiClient);
      final employees = await repo.fetchEmployees();

      expect(capturedRequest, isNotNull);
      expect(capturedRequest!.method, 'GET');
      expect(capturedRequest!.url.path, '/users/');
      expect(
        capturedRequest!.headers['Authorization'],
        'Bearer list_emp_access',
      );
      expect(employees.length, 2);
      expect(employees[0].id, '1');
      expect(employees[0].fullName, 'Jane Doe');
      expect(employees[0].email, 'jane@example.com');
      expect(employees[0].phone, '9876543210');
      expect(employees[0].isActive, isTrue);
      expect(
        employees[0].avatarUrl,
        'https://crm.freightengage.com/media/profiles/jane.jpg',
      );
      expect(employees[1].id, '2');
      expect(employees[1].isActive, isFalse);
    },
  );

  testWidgets(
    'My Employees shows no static mock employees when no JWT token is present',
    (WidgetTester tester) async {
      tester.view.physicalSize = const Size(360, 800);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);

      await tester.pumpWidget(const SalesApp(initialAuthenticated: true));
      await tester.pumpAndSettle();

      await tester.tap(find.text('Employee'));
      await tester.pumpAndSettle();

      expect(find.text('My Employees'), findsOneWidget);
      expect(find.text('No employees found.'), findsOneWidget);
      expect(find.text('win web'), findsNothing);
      expect(find.text('Meena Devi'), findsNothing);
      expect(find.text('Arun Kumar'), findsNothing);
    },
  );
}
