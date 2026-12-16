/// Navigation sections and routes mirrored from the SAAS CRM sidebar.
enum AppSection {
  dashboard(
    title: 'Dashboard',
    group: 'Navigation',
  ),
  employee(
    title: 'Employee',
    group: 'Employee Management',
  ),
  mapping(
    title: 'Mapping',
    group: 'Employee Management',
  ),
  myPlan(
    title: 'My Plan',
    group: 'Employee Management',
  ),
  leads(
    title: 'Leads',
    group: 'Employee Management',
  ),
  myFollowupHistory(
    title: 'My Followup History',
    group: 'Employee Management',
  ),
  myTeamFollowup(
    title: 'My Team Followup',
    group: 'Employee Management',
  ),
  payment(
    title: 'Payment',
    group: 'Employee Management',
  ),
  leadSettings(
    title: 'Lead Settings',
    group: 'Employee Management',
  );

  const AppSection({
    required this.title,
    required this.group,
  });

  final String title;
  final String group;
}
