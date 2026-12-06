import '../../features/teachings/presentation/pages/admin_sermons_page.dart';
import 'package:flutter/material.dart';
import '../../features/reports/presentation/pages/reports_page.dart';
import '../../features/assets/presentation/pages/admin_assets_page.dart';
import '../../features/pastoral_care/presentation/pages/pastoral_care_page.dart';
import '../../features/groups/presentation/pages/management_groups_page.dart';

import '../../shared/widgets/admin_global_search_dialog.dart';
import '../../features/finance/presentation/pages/admin_finance_page.dart';

import '../../shared/widgets/dashbooard_auto_refresh.dart';

import '../theme/app_colors.dart';
import '../../features/attendance/presentation/pages/admin_attendance_page.dart';
import '../../features/attendance/presentation/pages/service_sessions_page.dart';
import '../../features/communications/presentation/pages/admin_announcements_page.dart';
import '../../shared/widgets/admin_account_footer.dart';
import '../../features/settings/presentation/pages/staff_access_page.dart';
import '../../features/attendance/data/attendance_overview_service.dart';
import 'package:supabase_flutter/supabase_flutter.dart';
import '../../features/members/presentation/pages/members_page.dart';
import '../../shared/widgets/upcoming_birthdays_card.dart';
import '../../features/branches/presentation/pages/admin_branches_page.dart';

class WebAdminShell extends StatefulWidget {
  const WebAdminShell({super.key, required this.role});
  final String role;

  @override
  State<WebAdminShell> createState() => _WebAdminShellState();
}

class _WebAdminShellState extends State<WebAdminShell> {
  int selectedIndex = 0;

  final List<_AdminNavigationItem> _allNavigationItems = const [
    _AdminNavigationItem('Dashboard', Icons.dashboard_outlined),
    _AdminNavigationItem('Members', Icons.people_outline),
    _AdminNavigationItem('Branches', Icons.account_tree_outlined),
    _AdminNavigationItem('Attendance', Icons.fact_check_outlined),
    _AdminNavigationItem('Service sessions', Icons.schedule_outlined),
    _AdminNavigationItem('Communication', Icons.campaign_outlined),
    _AdminNavigationItem('Sermons', Icons.video_library_outlined),
    _AdminNavigationItem(
      'Giving & Finance',
      Icons.account_balance_wallet_outlined,
    ),
    _AdminNavigationItem('Ministries & Groups', Icons.groups_outlined),
    _AdminNavigationItem('Pastoral Care', Icons.favorite_outline),
    _AdminNavigationItem('Assets', Icons.inventory_2_outlined),
    _AdminNavigationItem('Reports', Icons.bar_chart_outlined),
    _AdminNavigationItem('Settings', Icons.settings_outlined),
  ];
  List<_AdminNavigationItem> get navigationItems {
    if (widget.role == 'super_admin') {
      return _allNavigationItems;
    }

    final allowed = <String>{'Dashboard'};

    switch (widget.role) {
      case 'admin':
      case 'branch_admin':
        allowed.addAll({
          'Members',
          'Attendance',
          'Service sessions',
          'Communication',
          'Sermons',
          'Ministries & Groups',
          'Assets',
        });
        break;

      case 'pastor':
        allowed.addAll({
          'Members',
          'Attendance',
          'Service sessions',
          'Communication',
          'Sermons',
          'Ministries & Groups',
          'Pastoral Care',
        });
        break;

      case 'attendance_officer':
        allowed.addAll({
          'Attendance',
          'Service sessions',
          'Communication',
          'Sermons',
        });
        break;

      case 'finance_officer':
        allowed.add('Giving & Finance');
        break;

      case 'communications_officer':
        allowed.addAll({'Communication', 'Sermons'});
        break;
    }

    if (const {
      'admin',
      'branch_admin',
      'pastor',
      'attendance_officer',
      'finance_officer',
    }.contains(widget.role)) {
      allowed.add('Reports');
    }

    return _allNavigationItems
        .where((item) => allowed.contains(item.label))
        .toList();
  }

  Future<void> _openGlobalSearch() async {
    final section = await showDialog<String>(
      context: context,
      builder: (_) => AdminGlobalSearchDialog(
        sections: navigationItems.map((item) => item.label).toList(),
      ),
    );
    if (!mounted || section == null) return;
    // Recheck the current menu in case permissions changed during search.
    final index = navigationItems.indexWhere((item) => item.label == section);
    if (index < 0) return;
    setState(() => selectedIndex = index);
  }

  @override
  void didUpdateWidget(covariant WebAdminShell oldWidget) {
    super.didUpdateWidget(oldWidget);

    if (oldWidget.role != widget.role) {
      selectedIndex = 0;
    }
  }

  @override
  Widget build(BuildContext context) {
    final selectedItem = navigationItems[selectedIndex];
    final isWide = MediaQuery.sizeOf(context).width >= 1000;

    Widget sidebar({required bool closeAfterSelection}) {
      return _AdminSidebar(
        items: navigationItems,
        selectedIndex: selectedIndex,
        onItemSelected: (index) {
          if (closeAfterSelection) {
            Navigator.of(context).pop();
          }

          setState(() {
            selectedIndex = index;
          });
        },
      );
    }

    final content = ColoredBox(
      color: AppColors.background,
      child: Column(
        children: [
          _AdminTopBar(
            title: selectedItem.label,
            showMenuButton: !isWide,
            onSearch: _openGlobalSearch,
          ),
          Expanded(
            child: switch (selectedItem.label) {
              'Dashboard' => _DashboardContent(
                key: ValueKey(widget.role),
                role: widget.role,
              ),
              'Members' => const MembersPage(),
              'Branches' => const AdminBranchesPage(),
              'Attendance' => const AdminAttendancePage(),
              'Service sessions' => const ServiceSessionsPage(),
              'Communication' => const AdminAnnouncementsPage(),
              'Sermons' => const AdminSermonsPage(),
              'Giving & Finance' => const AdminFinancePage(),
              'Ministries & Groups' => const ManagementGroupsPage(),
              'Pastoral Care' => const PastoralCarePage(),
              'Assets' => const AdminAssetsPage(),
              'Reports' => const ReportsPage(),
              'Settings' => const StaffAccessPage(),
              _ => _ManagementPlaceholder(
                title: selectedItem.label,
                icon: selectedItem.icon,
              ),
            },
          ),
        ],
      ),
    );

    return Scaffold(
      drawer: isWide
          ? null
          : Drawer(width: 260, child: sidebar(closeAfterSelection: true)),
      body: Row(
        children: [
          if (isWide) sidebar(closeAfterSelection: false),
          Expanded(child: content),
        ],
      ),
    );
  }
}

class _AdminSidebar extends StatelessWidget {
  const _AdminSidebar({
    required this.items,
    required this.selectedIndex,
    required this.onItemSelected,
  });

  final List<_AdminNavigationItem> items;
  final int selectedIndex;
  final ValueChanged<int> onItemSelected;

  @override
  Widget build(BuildContext context) {
    return SizedBox(
      width: 260,
      child: Material(
        color: Colors.white,
        child: DecoratedBox(
          decoration: const BoxDecoration(
            border: Border(right: BorderSide(color: Color(0xFFE4EDF2))),
          ),
          child: SafeArea(
            child: Column(
              children: [
                Container(
                  height: 80,
                  padding: const EdgeInsets.symmetric(horizontal: 20),
                  decoration: const BoxDecoration(
                    border: Border(
                      bottom: BorderSide(color: Color(0xFFE4EDF2)),
                    ),
                  ),
                  child: Row(
                    children: [
                      Image.asset(
                        'assets/images/Miracle-Manna-Icon.png',
                        width: 36,
                        height: 40,
                        fit: BoxFit.contain,
                      ),
                      const SizedBox(width: 12),
                      const Expanded(
                        child: Column(
                          mainAxisAlignment: MainAxisAlignment.center,
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              'Miracle Manna',
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: TextStyle(
                                color: AppColors.darkText,
                                fontSize: 17,
                                fontWeight: FontWeight.w700,
                                letterSpacing: -0.4,
                              ),
                            ),
                            SizedBox(height: 3),
                            Text(
                              'CHURCH MANAGEMENT',
                              style: TextStyle(
                                color: AppColors.mutedText,
                                fontSize: 9,
                                fontWeight: FontWeight.w600,
                                letterSpacing: 1.2,
                              ),
                            ),
                          ],
                        ),
                      ),
                    ],
                  ),
                ),
                Expanded(
                  child: ListView.builder(
                    padding: const EdgeInsets.fromLTRB(14, 14, 14, 12),
                    itemCount: items.length + 1,
                    itemBuilder: (context, index) {
                      if (index == 0) {
                        return const Padding(
                          padding: EdgeInsets.fromLTRB(14, 0, 14, 14),
                          child: Text(
                            'WORKSPACE',
                            style: TextStyle(
                              color: AppColors.mutedText,
                              fontSize: 10,
                              fontWeight: FontWeight.w600,
                              letterSpacing: 1.4,
                            ),
                          ),
                        );
                      }

                      final itemIndex = index - 1;
                      final item = items[itemIndex];
                      final selected = itemIndex == selectedIndex;

                      return Padding(
                        padding: const EdgeInsets.only(bottom: 3),
                        child: ListTile(
                          selected: selected,
                          selectedColor: AppColors.primaryBlue,
                          selectedTileColor: const Color(0xFFEAF6FB),
                          iconColor: AppColors.mutedText,
                          textColor: AppColors.darkText,
                          contentPadding: const EdgeInsets.symmetric(
                            horizontal: 14,
                            vertical: 3,
                          ),
                          minLeadingWidth: 22,
                          horizontalTitleGap: 12,
                          shape: RoundedRectangleBorder(
                            borderRadius: BorderRadius.circular(14),
                          ),
                          leading: Icon(item.icon, size: 21),
                          title: Text(
                            item.label,
                            style: TextStyle(
                              fontSize: 13,
                              fontWeight: selected
                                  ? FontWeight.w700
                                  : FontWeight.w500,
                            ),
                          ),
                          trailing: selected
                              ? Container(
                                  width: 5,
                                  height: 20,
                                  decoration: BoxDecoration(
                                    color: AppColors.primaryBlue,
                                    borderRadius: BorderRadius.circular(4),
                                  ),
                                )
                              : null,
                          onTap: () => onItemSelected(itemIndex),
                        ),
                      );
                    },
                  ),
                ),
                const Divider(height: 1, color: Color(0xFFE4EDF2)),
                const AdminAccountFooter(),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

class _AdminTopBar extends StatelessWidget {
  const _AdminTopBar({
    required this.title,
    required this.showMenuButton,
    required this.onSearch,
  });

  final String title;
  final bool showMenuButton;
  final VoidCallback onSearch;

  @override
  Widget build(BuildContext context) {
    return LayoutBuilder(
      builder: (context, constraints) {
        final compact = constraints.maxWidth < 600;

        return Container(
          height: 80,
          padding: EdgeInsets.symmetric(horizontal: compact ? 12 : 28),
          decoration: const BoxDecoration(
            color: Colors.white,
            border: Border(bottom: BorderSide(color: Color(0xFFE4EDF2))),
          ),
          child: Row(
            children: [
              if (showMenuButton) ...[
                Builder(
                  builder: (scaffoldContext) {
                    return IconButton(
                      tooltip: 'Open navigation',
                      onPressed: () {
                        Scaffold.of(scaffoldContext).openDrawer();
                      },
                      style: IconButton.styleFrom(
                        backgroundColor: const Color(0xFFF1F7FA),
                        foregroundColor: AppColors.darkText,
                        shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(12),
                        ),
                      ),
                      icon: const Icon(Icons.menu_rounded, size: 21),
                    );
                  },
                ),
                const SizedBox(width: 12),
              ],
              Expanded(
                child: Column(
                  mainAxisAlignment: MainAxisAlignment.center,
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      title,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: TextStyle(
                        color: AppColors.darkText,
                        fontSize: compact ? 19 : 22,
                        fontWeight: FontWeight.w700,
                        letterSpacing: -0.5,
                      ),
                    ),
                    if (!compact) ...[
                      const SizedBox(height: 4),
                      const Text(
                        'Miracle Manna Church workspace',
                        style: TextStyle(
                          color: AppColors.mutedText,
                          fontSize: 12,
                        ),
                      ),
                    ],
                  ],
                ),
              ),
              const SizedBox(width: 12),
              if (constraints.maxWidth >= 800)
                SizedBox(
                  width: 280,
                  height: 40,
                  child: Material(
                    color: const Color(0xFFF1F7FA),
                    borderRadius: BorderRadius.circular(12),
                    child: InkWell(
                      onTap: onSearch,
                      borderRadius: BorderRadius.circular(12),
                      child: const Padding(
                        padding: EdgeInsets.symmetric(horizontal: 12),
                        child: Row(
                          children: [
                            Icon(
                              Icons.search,
                              size: 19,
                              color: AppColors.mutedText,
                            ),
                            SizedBox(width: 10),
                            Text(
                              'Search management…',
                              style: TextStyle(
                                color: AppColors.mutedText,
                                fontSize: 13,
                              ),
                            ),
                          ],
                        ),
                      ),
                    ),
                  ),
                )
              else
                IconButton(
                  tooltip: 'Search management',
                  onPressed: onSearch,
                  icon: const Icon(Icons.search),
                ),
              if (!compact) ...[
                const SizedBox(width: 12),
                Container(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 12,
                    vertical: 8,
                  ),
                  decoration: BoxDecoration(
                    color: const Color(0xFFF1F7FA),
                    borderRadius: BorderRadius.circular(10),
                    border: Border.all(color: const Color(0xFFE4EDF2)),
                  ),
                  child: const Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Icon(
                        Icons.church_outlined,
                        size: 16,
                        color: AppColors.primaryBlue,
                      ),
                      SizedBox(width: 8),
                      Text(
                        'Management',
                        style: TextStyle(
                          color: AppColors.darkText,
                          fontSize: 12,
                          fontWeight: FontWeight.w600,
                        ),
                      ),
                    ],
                  ),
                ),
              ],
            ],
          ),
        );
      },
    );
  }
}

class _DashboardContent extends StatelessWidget {
  const _DashboardContent({super.key, required this.role});

  final String role;

  bool get _canViewAttendance => const {
    'super_admin',
    'admin',
    'branch_admin',
    'pastor',
    'attendance_officer',
  }.contains(role);
  bool get _canViewMembers =>
      const {'super_admin', 'admin', 'branch_admin', 'pastor'}.contains(role);
  bool get _canViewGiving =>
      const {'super_admin', 'finance_officer'}.contains(role);

  @override
  Widget build(BuildContext context) {
    return LayoutBuilder(
      builder: (context, constraints) {
        final compact = constraints.maxWidth < 600;
        final padding = compact ? 16.0 : 24.0;

        return SingleChildScrollView(
          padding: EdgeInsets.all(padding),
          child: Center(
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: double.infinity),
              child: LayoutBuilder(
                builder: (context, contentConstraints) {
                  final width = contentConstraints.maxWidth;

                  final splitPanels = width >= 1000;
                  final overviewWidth = splitPanels
                      ? (width - 20) * 0.6
                      : width;
                  final activityWidth = splitPanels
                      ? (width - 20) * 0.4
                      : width;

                  Widget metrics(double availableWidth) {
                    final count =
                        (_canViewMembers ? 1 : 0) + (_canViewGiving ? 1 : 0);
                    final twoColumns = count == 2 && availableWidth >= 600;
                    final metricWidth = twoColumns
                        ? (availableWidth - 16) / 2
                        : availableWidth;

                    return Wrap(
                      spacing: 16,
                      runSpacing: 16,
                      children: [
                        if (_canViewMembers)
                          SizedBox(
                            width: metricWidth,
                            child: _DashboardMemberCount(role: role),
                          ),
                        if (_canViewGiving)
                          SizedBox(
                            width: metricWidth,
                            child: _DashboardGivingCard(role: role),
                          ),
                      ],
                    );
                  }

                  return Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        'Church at a glance',
                        style: TextStyle(
                          color: AppColors.darkText,
                          fontSize: compact ? 26 : 32,
                          fontWeight: FontWeight.w700,
                          letterSpacing: -0.8,
                          height: 1.2,
                        ),
                      ),
                      const SizedBox(height: 10),
                      const Text(
                        'Manage your church community, services, and updates.',
                        style: TextStyle(
                          color: AppColors.mutedText,
                          fontSize: 14,
                          height: 1.5,
                        ),
                      ),
                      if (_canViewMembers || _canViewGiving) ...[
                        const SizedBox(height: 28),
                        if (splitPanels && _canViewMembers)
                          Row(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              SizedBox(
                                width: overviewWidth,
                                child: metrics(overviewWidth),
                              ),
                              const SizedBox(width: 20),
                              SizedBox(
                                width: activityWidth,
                                child: const UpcomingBirthdaysCard(),
                              ),
                            ],
                          )
                        else ...[
                          metrics(width),
                          if (_canViewMembers) ...[
                            const SizedBox(height: 20),
                            const UpcomingBirthdaysCard(),
                          ],
                        ],
                      ],
                      const SizedBox(height: 28),
                      if (splitPanels)
                        IntrinsicHeight(
                          child: Row(
                            crossAxisAlignment: CrossAxisAlignment.stretch,
                            children: [
                              SizedBox(
                                width: overviewWidth,
                                child: _AttendanceOverviewCard(
                                  canViewAttendance: _canViewAttendance,
                                ),
                              ),
                              const SizedBox(width: 20),
                              SizedBox(
                                width: activityWidth,
                                child: const _UpcomingServicesCard(),
                              ),
                            ],
                          ),
                        )
                      else
                        Column(
                          crossAxisAlignment: CrossAxisAlignment.stretch,
                          children: [
                            _AttendanceOverviewCard(
                              canViewAttendance: _canViewAttendance,
                            ),
                            const SizedBox(height: 20),
                            const _UpcomingServicesCard(),
                          ],
                        ),
                    ],
                  );
                },
              ),
            ),
          ),
        );
      },
    );
  }
}

class _MetricCard extends StatelessWidget {
  const _MetricCard({
    required this.title,
    required this.value,
    required this.icon,
    required this.color,
    this.subtitle = 'Dashboard data not connected yet',
  });

  final String title;
  final String value;
  final IconData icon;
  final Color color;
  final String subtitle;

  @override
  Widget build(BuildContext context) {
    return Container(
      width: double.infinity,
      constraints: BoxConstraints(
        minHeight:
            300 *
            (MediaQuery.textScalerOf(context).scale(14) / 14).clamp(
              1.0,
              double.infinity,
            ),
      ),
      padding: const EdgeInsets.all(22),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(22),
        border: Border.all(color: const Color(0xFFE4EDF2)),
        boxShadow: [
          BoxShadow(
            color: const Color(0xFF153343).withValues(alpha: 0.025),
            blurRadius: 20,
            offset: const Offset(0, 6),
          ),
        ],
      ),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Container(
                width: 44,
                height: 44,
                decoration: BoxDecoration(
                  color: color.withValues(alpha: 0.10),
                  borderRadius: BorderRadius.circular(14),
                ),
                child: Icon(icon, color: color, size: 22),
              ),
              const Spacer(),
              const SizedBox(width: 48, height: 44),
            ],
          ),
          const SizedBox(height: 20),
          Text(
            title,
            style: const TextStyle(
              color: AppColors.mutedText,
              fontSize: 13,
              height: 1.4,
            ),
          ),
          const SizedBox(height: 8),
          Text(
            value,
            style: const TextStyle(
              color: AppColors.darkText,
              fontSize: 30,
              fontWeight: FontWeight.w700,
              letterSpacing: -0.8,
            ),
          ),
          const SizedBox(height: 8),
          Text(
            subtitle,
            style: TextStyle(
              color: AppColors.mutedText,
              fontSize: 11,
              height: 1.4,
            ),
          ),
        ],
      ),
    );
  }
}

class _DashboardMemberCount extends StatefulWidget {
  const _DashboardMemberCount({required this.role});

  final String role;

  @override
  State<_DashboardMemberCount> createState() => _DashboardMemberCountState();
}

class _DashboardMemberCountState extends State<_DashboardMemberCount> {
  Future<int> _loadCount() async {
    final result = await Supabase.instance.client.rpc(
      'get_church_member_count',
    );

    if (result is num) return result.toInt();

    final count = int.tryParse(result?.toString() ?? '');

    if (count == null) {
      throw StateError('Invalid member count response.');
    }

    return count;
  }

  @override
  Widget build(BuildContext context) {
    final scope = widget.role == 'super_admin'
        ? 'Registered members across all branches'
        : 'Registered members in your assigned branch';

    return DashboardAutoRefresh<int>(
      key: ValueKey(widget.role),
      load: _loadCount,
      builder: (context, snapshot) {
        final loading = snapshot.connectionState != ConnectionState.done;

        return Stack(
          fit: StackFit.passthrough,
          children: [
            _MetricCard(
              title: 'Total members',
              value: loading || snapshot.hasError
                  ? '—'
                  : '${snapshot.data ?? 0}',
              icon: Icons.people_outline,
              color: AppColors.primaryBlue,
              subtitle: loading
                  ? 'Loading member total…'
                  : snapshot.hasError
                  ? 'Could not load total. Retrying automatically.'
                  : scope,
            ),
          ],
        );
      },
    );
  }
}

class _DashboardGivingData {
  const _DashboardGivingData({
    required this.livePesewas,
    required this.testPesewas,
    required this.monthStart,
  });

  final int livePesewas;
  final int testPesewas;
  final DateTime monthStart;
}

class _DashboardGivingCard extends StatefulWidget {
  const _DashboardGivingCard({required this.role});

  final String role;

  @override
  State<_DashboardGivingCard> createState() => _DashboardGivingCardState();
}

class _DashboardGivingCardState extends State<_DashboardGivingCard> {
  Future<_DashboardGivingData> _load() async {
    final response = await Supabase.instance.client.rpc(
      'get_dashboard_giving_summary',
    );

    final data = Map<String, dynamic>.from(response as Map);

    int amount(String key) {
      final value = data[key];

      if (value is num) return value.toInt();

      final parsed = int.tryParse(value?.toString() ?? '');

      if (parsed == null) {
        throw StateError('Invalid giving summary response.');
      }

      return parsed;
    }

    return _DashboardGivingData(
      livePesewas: amount('live_pesewas'),
      testPesewas: amount('test_pesewas'),
      monthStart: DateTime.parse(data['month_start'] as String).toUtc(),
    );
  }

  String _money(int pesewas) {
    final whole = pesewas ~/ 100;
    final decimals = (pesewas % 100).toString().padLeft(2, '0');

    final grouped = whole.toString().replaceAllMapped(
      RegExp(r'(\d)(?=(\d{3})+(?!\d))'),
      (match) => '${match[1]},',
    );

    return 'GH₵$grouped.$decimals';
  }

  String _month(DateTime date) {
    const months = [
      'January',
      'February',
      'March',
      'April',
      'May',
      'June',
      'July',
      'August',
      'September',
      'October',
      'November',
      'December',
    ];

    return '${months[date.month - 1]} ${date.year}';
  }

  @override
  Widget build(BuildContext context) {
    return DashboardAutoRefresh<_DashboardGivingData>(
      key: ValueKey(widget.role),
      load: _load,
      builder: (context, snapshot) {
        final loading = snapshot.connectionState != ConnectionState.done;

        final data = snapshot.data;

        final scope = widget.role == 'super_admin'
            ? 'All branches'
            : 'Your assigned branch';

        final subtitle = loading
            ? 'Loading giving…'
            : snapshot.hasError || data == null
            ? 'Could not load giving. Retrying automatically.'
            : '${_month(data.monthStart)} · $scope\n'
                  'Confirmed payments\n'
                  'Test payments: ${_money(data.testPesewas)} '
                  '(excluded from total)';

        return Stack(
          fit: StackFit.passthrough,
          children: [
            _MetricCard(
              title: 'Giving this month',
              value: loading || snapshot.hasError || data == null
                  ? '—'
                  : _money(data.livePesewas),
              icon: Icons.volunteer_activism_outlined,
              color: const Color(0xFF7665AD),
              subtitle: subtitle,
            ),
          ],
        );
      },
    );
  }
}

class _DashboardAttendanceData {
  const _DashboardAttendanceData({
    required this.today,
    required this.week,
    required this.trend,
    required this.weekStart,
    required this.weekEnd,
  });

  final AttendanceOverview today;
  final AttendanceOverview week;
  final List<AttendanceTrendPoint> trend;
  final DateTime weekStart;
  final DateTime weekEnd;
}

class _AttendanceOverviewCard extends StatefulWidget {
  const _AttendanceOverviewCard({required this.canViewAttendance});

  final bool canViewAttendance;

  @override
  State<_AttendanceOverviewCard> createState() =>
      _AttendanceOverviewCardState();
}

class _AttendanceOverviewCardState extends State<_AttendanceOverviewCard> {
  Future<_DashboardAttendanceData> _load() async {
    final now = DateTime.now().toUtc();
    final today = DateTime.utc(now.year, now.month, now.day);
    final tomorrow = today.add(const Duration(days: 1));

    final weekStart = today.subtract(Duration(days: today.weekday % 7));

    final weekEnd = weekStart.add(const Duration(days: 7));

    final results = await Future.wait<Object>([
      AttendanceOverviewService.loadOverview(start: today, end: tomorrow),
      AttendanceOverviewService.loadOverview(start: weekStart, end: weekEnd),
      AttendanceOverviewService.loadTrend(
        start: weekStart,
        end: weekEnd,
        period: 'week',
      ),
    ]);

    return _DashboardAttendanceData(
      today: results[0] as AttendanceOverview,
      week: results[1] as AttendanceOverview,
      trend: results[2] as List<AttendanceTrendPoint>,
      weekStart: weekStart,
      weekEnd: weekEnd,
    );
  }

  String _date(DateTime date) {
    const months = [
      'Jan',
      'Feb',
      'Mar',
      'Apr',
      'May',
      'Jun',
      'Jul',
      'Aug',
      'Sep',
      'Oct',
      'Nov',
      'Dec',
    ];

    return '${date.day} ${months[date.month - 1]} ${date.year}';
  }

  Widget _stat(String label, int value) {
    return Container(
      width: 130,
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: const Color(0xFFF5F9FC),
        borderRadius: BorderRadius.circular(14),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            label,
            style: const TextStyle(color: AppColors.mutedText, fontSize: 12),
          ),
          const SizedBox(height: 7),
          Text(
            '$value',
            style: const TextStyle(
              color: AppColors.darkText,
              fontSize: 24,
              fontWeight: FontWeight.w700,
            ),
          ),
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.all(24),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(22),
        border: Border.all(color: const Color(0xFFE4EDF2)),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              const Expanded(
                child: Text(
                  'Attendance overview',
                  style: TextStyle(
                    color: AppColors.darkText,
                    fontSize: 18,
                    fontWeight: FontWeight.w700,
                    letterSpacing: -0.3,
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 6),
          const Text(
            'Recorded service check-ins · Ghana time',
            style: TextStyle(color: AppColors.mutedText, fontSize: 13),
          ),
          const SizedBox(height: 22),
          if (!widget.canViewAttendance)
            const Padding(
              padding: EdgeInsets.symmetric(vertical: 24),
              child: Text(
                'Attendance reporting is not included in your current access.',
                style: TextStyle(color: AppColors.mutedText, height: 1.5),
              ),
            )
          else
            DashboardAutoRefresh<_DashboardAttendanceData>(
              load: _load,
              builder: (context, snapshot) {
                if (snapshot.connectionState != ConnectionState.done) {
                  return const Padding(
                    padding: EdgeInsets.all(40),
                    child: Center(child: CircularProgressIndicator()),
                  );
                }

                if (snapshot.hasError || !snapshot.hasData) {
                  return const Text(
                    'Could not load attendance. Retrying automatically.',
                    style: TextStyle(color: AppColors.mutedText),
                  );
                }

                final data = snapshot.data!;

                return Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Wrap(
                      spacing: 10,
                      runSpacing: 10,
                      children: [
                        _stat('Today', data.today.total),
                        _stat('This week', data.week.total),
                        _stat('Male this week', data.week.male),
                        _stat('Female this week', data.week.female),
                        _stat('Children this week', data.week.children),
                      ],
                    ),
                    const SizedBox(height: 24),
                    Text(
                      '${_date(data.weekStart)} – '
                      '${_date(data.weekEnd.subtract(const Duration(days: 1)))}',
                      style: const TextStyle(
                        color: AppColors.mutedText,
                        fontSize: 12,
                        height: 1.5,
                      ),
                    ),
                    const SizedBox(height: 18),
                    if (data.trend.isEmpty)
                      const Padding(
                        padding: EdgeInsets.symmetric(vertical: 24),
                        child: Text(
                          'No attendance trend available for this week.',
                          style: TextStyle(color: AppColors.mutedText),
                        ),
                      )
                    else
                      _DashboardAttendanceChart(points: data.trend),
                  ],
                );
              },
            ),
        ],
      ),
    );
  }
}

class _DashboardAttendanceChart extends StatelessWidget {
  const _DashboardAttendanceChart({required this.points});

  final List<AttendanceTrendPoint> points;

  @override
  Widget build(BuildContext context) {
    final maximum = points.fold<int>(
      0,
      (highest, point) => point.total > highest ? point.total : highest,
    );

    return SizedBox(
      height: 200,
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.end,
        children: points.map((point) {
          return Expanded(
            child: Padding(
              padding: const EdgeInsets.symmetric(horizontal: 3),
              child: Column(
                mainAxisAlignment: MainAxisAlignment.end,
                children: [
                  Text(
                    '${point.total}',
                    style: const TextStyle(
                      color: AppColors.darkText,
                      fontSize: 11,
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                  const SizedBox(height: 8),
                  SizedBox(
                    height: 130,
                    child: Align(
                      alignment: Alignment.bottomCenter,
                      child: Container(
                        width: 24,
                        height: maximum == 0 ? 0 : 130 * point.total / maximum,
                        decoration: BoxDecoration(
                          color: AppColors.primaryBlue,
                          borderRadius: BorderRadius.circular(7),
                        ),
                      ),
                    ),
                  ),
                  const SizedBox(height: 10),
                  Text(
                    point.label,
                    maxLines: 2,
                    overflow: TextOverflow.ellipsis,
                    textAlign: TextAlign.center,
                    style: const TextStyle(
                      color: AppColors.mutedText,
                      fontSize: 10,
                    ),
                  ),
                ],
              ),
            ),
          );
        }).toList(),
      ),
    );
  }
}

class _UpcomingServicesCard extends StatefulWidget {
  const _UpcomingServicesCard();

  @override
  State<_UpcomingServicesCard> createState() => _UpcomingServicesCardState();
}

class _UpcomingServicesCardState extends State<_UpcomingServicesCard> {
  Future<List<Map<String, dynamic>>> _load() async {
    final rows = await Supabase.instance.client
        .from('service_sessions')
        .select('title, starts_at, ends_at, branches(name)')
        .gte('starts_at', DateTime.now().toUtc().toIso8601String())
        .order('starts_at')
        .limit(3);

    return List<Map<String, dynamic>>.from(rows);
  }

  String _date(DateTime date) {
    const months = [
      'Jan',
      'Feb',
      'Mar',
      'Apr',
      'May',
      'Jun',
      'Jul',
      'Aug',
      'Sep',
      'Oct',
      'Nov',
      'Dec',
    ];

    return '${date.day} ${months[date.month - 1]} ${date.year}';
  }

  String _time(DateTime date) {
    final hour = date.hour.toString().padLeft(2, '0');
    final minute = date.minute.toString().padLeft(2, '0');

    return '$hour:$minute';
  }

  Widget _serviceCard(Map<String, dynamic> service) {
    final start = DateTime.parse(service['starts_at'] as String).toUtc();

    final end = DateTime.parse(service['ends_at'] as String).toUtc();

    final branch = service['branches'];
    final branchName = branch is Map
        ? branch['name'] as String? ?? 'Church branch'
        : 'Church branch';

    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: const Color(0xFFF5F9FC),
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: const Color(0xFFEAF0F4)),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              const Icon(
                Icons.church_outlined,
                color: AppColors.primaryBlue,
                size: 21,
              ),
              const SizedBox(width: 10),
              Expanded(
                child: Text(
                  service['title'] as String? ?? 'Church service',
                  style: const TextStyle(
                    color: AppColors.darkText,
                    fontSize: 14,
                    fontWeight: FontWeight.w700,
                    height: 1.4,
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 12),
          Text(
            branchName,
            style: const TextStyle(
              color: AppColors.mutedText,
              fontSize: 12,
              height: 1.5,
            ),
          ),
          const SizedBox(height: 6),
          Text(
            _date(start),
            style: const TextStyle(
              color: AppColors.primaryBlue,
              fontSize: 12,
              fontWeight: FontWeight.w600,
            ),
          ),
          const SizedBox(height: 4),
          Text(
            start.year == end.year &&
                    start.month == end.month &&
                    start.day == end.day
                ? '${_time(start)}–${_time(end)} GMT'
                : '${_time(start)} GMT – '
                      '${_date(end)} · ${_time(end)} GMT',
            style: const TextStyle(
              color: AppColors.mutedText,
              fontSize: 12,
              height: 1.5,
            ),
          ),
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.all(24),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(22),
        border: Border.all(color: const Color(0xFFE4EDF2)),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              const Expanded(
                child: Text(
                  'Upcoming services',
                  style: TextStyle(
                    color: AppColors.darkText,
                    fontSize: 18,
                    fontWeight: FontWeight.w700,
                    letterSpacing: -0.3,
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 6),
          const Text(
            'Your next three scheduled services',
            style: TextStyle(
              color: AppColors.mutedText,
              fontSize: 12,
              height: 1.5,
            ),
          ),
          const SizedBox(height: 20),
          DashboardAutoRefresh<List<Map<String, dynamic>>>(
            load: _load,
            builder: (context, snapshot) {
              if (snapshot.connectionState != ConnectionState.done) {
                return const Padding(
                  padding: EdgeInsets.all(28),
                  child: Center(child: CircularProgressIndicator()),
                );
              }

              if (snapshot.hasError) {
                return const Text(
                  'Could not load services. Retrying automatically.',
                  style: TextStyle(color: AppColors.mutedText),
                );
              }

              final services = snapshot.data ?? [];

              if (services.isEmpty) {
                return const Padding(
                  padding: EdgeInsets.symmetric(vertical: 24),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Icon(
                        Icons.event_available_outlined,
                        color: AppColors.primaryBlue,
                        size: 30,
                      ),
                      SizedBox(height: 12),
                      Text(
                        'No upcoming services scheduled.',
                        style: TextStyle(
                          color: AppColors.darkText,
                          fontWeight: FontWeight.w600,
                        ),
                      ),
                      SizedBox(height: 8),
                      Text(
                        'Future services will appear here once scheduled.',
                        style: TextStyle(
                          color: AppColors.mutedText,
                          fontSize: 12,
                          height: 1.5,
                        ),
                      ),
                    ],
                  ),
                );
              }

              return Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  for (var index = 0; index < services.length; index++) ...[
                    if (index > 0) const SizedBox(height: 12),
                    _serviceCard(services[index]),
                  ],
                ],
              );
            },
          ),
        ],
      ),
    );
  }
}

class _ManagementPlaceholder extends StatelessWidget {
  const _ManagementPlaceholder({required this.title, required this.icon});

  final String title;
  final IconData icon;

  @override
  Widget build(BuildContext context) {
    return Center(
      child: Card(
        child: Padding(
          padding: const EdgeInsets.all(40),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Icon(icon, size: 60, color: AppColors.primaryBlue),
              const SizedBox(height: 16),
              Text(title, style: Theme.of(context).textTheme.headlineSmall),
              const SizedBox(height: 8),
              const Text(' Management section will be built here.'),
            ],
          ),
        ),
      ),
    );
  }
}

class _AdminNavigationItem {
  const _AdminNavigationItem(this.label, this.icon);

  final String label;
  final IconData icon;
}
