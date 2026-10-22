import 'package:flutter/material.dart';

import '../theme/app_colors.dart';
import '../../features/attendance/presentation/pages/admin_attendance_page.dart';
import '../../features/attendance/presentation/pages/service_sessions_page.dart';

class WebAdminShell extends StatefulWidget {
  const WebAdminShell({super.key});

  @override
  State<WebAdminShell> createState() => _WebAdminShellState();
}

class _WebAdminShellState extends State<WebAdminShell> {
  int selectedIndex = 0;

  final List<_AdminNavigationItem> navigationItems = const [
    _AdminNavigationItem('Dashboard', Icons.dashboard_outlined),
    _AdminNavigationItem('Members', Icons.people_outline),
    _AdminNavigationItem('Branches', Icons.account_tree_outlined),
    _AdminNavigationItem('Attendance', Icons.fact_check_outlined),
    _AdminNavigationItem('Service sessions', Icons.schedule_outlined),
    _AdminNavigationItem(
      'Giving & Finance',
      Icons.account_balance_wallet_outlined,
    ),
    _AdminNavigationItem('Events', Icons.event_outlined),
    _AdminNavigationItem('Ministries & Groups', Icons.groups_outlined),
    _AdminNavigationItem('Communication', Icons.campaign_outlined),
    _AdminNavigationItem('Pastoral Care', Icons.favorite_outline),
    _AdminNavigationItem('Assets', Icons.inventory_2_outlined),
    _AdminNavigationItem('Reports', Icons.bar_chart_outlined),
    _AdminNavigationItem('Settings', Icons.settings_outlined),
  ];

  @override
  Widget build(BuildContext context) {
    final selectedItem = navigationItems[selectedIndex];

    return Scaffold(
      body: Row(
        children: [
          _AdminSidebar(
            items: navigationItems,
            selectedIndex: selectedIndex,
            onItemSelected: (index) {
              setState(() {
                selectedIndex = index;
              });
            },
          ),
          Expanded(
            child: ColoredBox(
              color: AppColors.background,
              child: Column(
                children: [
                  _AdminTopBar(title: selectedItem.label),
                  Expanded(
                    child: selectedIndex == 0
                        ? const _DashboardContent()
                        : selectedIndex == 3
                        ? const AdminAttendancePage()
                        : selectedIndex == 4
                        ? const ServiceSessionsPage()
                        : _ManagementPlaceholder(
                            title: selectedItem.label,
                            icon: selectedItem.icon,
                          ),
                  ),
                ],
              ),
            ),
          ),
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
    return Container(
      width: 260,
      color: AppColors.surface,
      child: SafeArea(
        child: Column(
          children: [
            const SizedBox(
              height: 79,
              child: Padding(
                padding: EdgeInsets.symmetric(horizontal: 22),
                child: Row(
                  children: [
                    Image(
                      image: AssetImage('assets/images/Miracle-Manna-Icon.png'),
                      width: 30,
                      height: 30,
                    ),
                    SizedBox(width: 12),
                    Expanded(
                      child: Text(
                        'Miracle Manna',
                        style: TextStyle(
                          fontSize: 18,
                          fontWeight: FontWeight.bold,
                        ),
                      ),
                    ),
                  ],
                ),
              ),
            ),
            const Divider(height: 1),
            Expanded(
              child: ListView.builder(
                padding: const EdgeInsets.symmetric(
                  horizontal: 12,
                  vertical: 16,
                ),
                itemCount: items.length,
                itemBuilder: (context, index) {
                  final item = items[index];
                  final isSelected = index == selectedIndex;

                  return Padding(
                    padding: const EdgeInsets.only(bottom: 4),
                    child: ListTile(
                      selected: isSelected,
                      selectedTileColor: const Color(0xFFE4F4FB),
                      selectedColor: AppColors.primaryBlue,
                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(12),
                      ),
                      leading: Icon(item.icon),
                      title: Text(item.label),
                      onTap: () => onItemSelected(index),
                    ),
                  );
                },
              ),
            ),
            const Divider(height: 1),
            const Padding(
              padding: EdgeInsets.all(20),
              child: Row(
                children: [
                  CircleAvatar(
                    backgroundColor: AppColors.accentYellow,
                    child: Icon(
                      Icons.person_outline,
                      color: AppColors.darkText,
                    ),
                  ),
                  SizedBox(width: 12),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          'Administrator',
                          style: TextStyle(fontWeight: FontWeight.w700),
                        ),
                        Text(
                          'Church management',
                          style: TextStyle(
                            fontSize: 12,
                            color: AppColors.mutedText,
                          ),
                        ),
                      ],
                    ),
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _AdminTopBar extends StatelessWidget {
  const _AdminTopBar({required this.title});

  final String title;

  @override
  Widget build(BuildContext context) {
    return Container(
      height: 80,
      padding: const EdgeInsets.symmetric(horizontal: 28),
      decoration: const BoxDecoration(
        color: AppColors.surface,
        border: Border(bottom: BorderSide(color: Color(0xFFE5EDF0))),
      ),
      child: Row(
        children: [
          Text(title, style: Theme.of(context).textTheme.headlineSmall),
          const Spacer(),
          Container(
            width: 260,
            height: 42,
            padding: const EdgeInsets.symmetric(horizontal: 14),
            decoration: BoxDecoration(
              color: AppColors.background,
              borderRadius: BorderRadius.circular(12),
            ),
            child: const Row(
              children: [
                Icon(Icons.search, color: AppColors.mutedText),
                SizedBox(width: 8),
                Text(
                  'Search members, events...',
                  style: TextStyle(color: AppColors.mutedText),
                ),
              ],
            ),
          ),
          const SizedBox(width: 16),
          IconButton(
            onPressed: () {},
            tooltip: 'Notifications',
            icon: const Icon(Icons.notifications_outlined),
          ),
          const SizedBox(width: 8),
          const CircleAvatar(
            backgroundColor: AppColors.primaryBlue,
            child: Text('A', style: TextStyle(color: Colors.white)),
          ),
        ],
      ),
    );
  }
}

class _DashboardContent extends StatelessWidget {
  const _DashboardContent();

  @override
  Widget build(BuildContext context) {
    return SingleChildScrollView(
      padding: const EdgeInsets.all(28),
      child: LayoutBuilder(
        builder: (context, constraints) {
          final wideLayout = constraints.maxWidth > 1150;
          final mainCardWidth = wideLayout
              ? constraints.maxWidth * 0.63
              : constraints.maxWidth;

          return Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                'Welcome back, Administrator',
                style: Theme.of(context).textTheme.headlineMedium,
              ),
              const SizedBox(height: 6),
              const Text(
                'Here is an overview of Miracle Manna Church.',
                style: TextStyle(color: AppColors.mutedText),
              ),
              const SizedBox(height: 24),
              const _BranchFilterCard(),
              const SizedBox(height: 20),
              Wrap(
                spacing: 16,
                runSpacing: 16,
                children: const [
                  _MetricCard(
                    title: 'Total members',
                    value: '0',
                    icon: Icons.people_outline,
                    color: AppColors.primaryBlue,
                  ),
                  _MetricCard(
                    title: 'Attendance today',
                    value: '0',
                    icon: Icons.fact_check_outlined,
                    color: Color(0xFF48B964),
                  ),
                  _MetricCard(
                    title: 'Giving this month',
                    value: 'GH₵0.00',
                    icon: Icons.volunteer_activism_outlined,
                    color: AppColors.crossRed,
                  ),
                  _MetricCard(
                    title: 'Upcoming events',
                    value: '0',
                    icon: Icons.event_outlined,
                    color: Color(0xFFF0A93B),
                  ),
                ],
              ),
              const SizedBox(height: 20),
              Wrap(
                spacing: 20,
                runSpacing: 20,
                children: [
                  SizedBox(
                    width: mainCardWidth,
                    child: const _AttendanceOverviewCard(),
                  ),
                  SizedBox(
                    width: wideLayout
                        ? constraints.maxWidth - mainCardWidth - 20
                        : constraints.maxWidth,
                    child: const _RecentActivityCard(),
                  ),
                ],
              ),
            ],
          );
        },
      ),
    );
  }
}

class _BranchFilterCard extends StatelessWidget {
  const _BranchFilterCard();

  @override
  Widget build(BuildContext context) {
    return Card(
      child: ListTile(
        contentPadding: const EdgeInsets.symmetric(horizontal: 18, vertical: 8),
        leading: const CircleAvatar(
          backgroundColor: Color(0xFFFFF8C9),
          child: Icon(Icons.account_tree_outlined, color: AppColors.darkText),
        ),
        title: const Text('All branches'),
        subtitle: const Text('Kumasi, Sunyani, and Accra'),
        trailing: TextButton.icon(
          onPressed: () {},
          icon: const Icon(Icons.keyboard_arrow_down),
          label: const Text('Select branch'),
        ),
      ),
    );
  }
}

class _MetricCard extends StatelessWidget {
  const _MetricCard({
    required this.title,
    required this.value,
    required this.icon,
    required this.color,
  });

  final String title;
  final String value;
  final IconData icon;
  final Color color;

  @override
  Widget build(BuildContext context) {
    return SizedBox(
      width: 230,
      child: Card(
        child: Padding(
          padding: const EdgeInsets.all(18),
          child: Row(
            children: [
              CircleAvatar(
                backgroundColor: color.withValues(alpha: 0.16),
                child: Icon(icon, color: color),
              ),
              const SizedBox(width: 14),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      title,
                      style: const TextStyle(color: AppColors.mutedText),
                    ),
                    const SizedBox(height: 4),
                    Text(
                      value,
                      style: Theme.of(context).textTheme.headlineSmall,
                    ),
                  ],
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _AttendanceOverviewCard extends StatelessWidget {
  const _AttendanceOverviewCard();

  @override
  Widget build(BuildContext context) {
    const labels = ['Mon', 'Tue', 'Wed', 'Thu', 'Fri', 'Sat', 'Sun'];
    const heights = [0.18, 0.24, 0.31, 0.28, 0.35, 0.52, 0.78];

    return Card(
      child: Padding(
        padding: const EdgeInsets.all(22),
        child: SizedBox(
          height: 270,
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                'Attendance overview',
                style: Theme.of(context).textTheme.titleLarge,
              ),
              const SizedBox(height: 4),
              const Text(
                'Weekly service attendance',
                style: TextStyle(color: AppColors.mutedText),
              ),
              const SizedBox(height: 20),
              Expanded(
                child: Row(
                  crossAxisAlignment: CrossAxisAlignment.end,
                  children: List.generate(labels.length, (index) {
                    return Expanded(
                      child: Padding(
                        padding: const EdgeInsets.symmetric(horizontal: 6),
                        child: Column(
                          mainAxisAlignment: MainAxisAlignment.end,
                          children: [
                            Expanded(
                              child: Align(
                                alignment: Alignment.bottomCenter,
                                child: FractionallySizedBox(
                                  heightFactor: heights[index],
                                  widthFactor: 0.7,
                                  child: DecoratedBox(
                                    decoration: BoxDecoration(
                                      color: index == 6
                                          ? AppColors.primaryBlue
                                          : const Color(0xFFD9EEF7),
                                      borderRadius: BorderRadius.circular(8),
                                    ),
                                  ),
                                ),
                              ),
                            ),
                            const SizedBox(height: 8),
                            Text(
                              labels[index],
                              style: const TextStyle(
                                fontSize: 12,
                                color: AppColors.mutedText,
                              ),
                            ),
                          ],
                        ),
                      ),
                    );
                  }),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _RecentActivityCard extends StatelessWidget {
  const _RecentActivityCard();

  @override
  Widget build(BuildContext context) {
    return Card(
      child: Padding(
        padding: const EdgeInsets.all(22),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              'Recent activity',
              style: Theme.of(context).textTheme.titleLarge,
            ),
            const SizedBox(height: 12),
            const _ActivityItem(
              icon: Icons.person_add_alt_1_outlined,
              title: 'New members will appear here',
              subtitle: 'Member activity',
            ),
            const _ActivityItem(
              icon: Icons.qr_code_scanner,
              title: 'QR check-ins will appear here',
              subtitle: 'Attendance activity',
            ),
            const _ActivityItem(
              icon: Icons.volunteer_activism_outlined,
              title: 'Giving activity will appear here',
              subtitle: 'Finance activity',
            ),
          ],
        ),
      ),
    );
  }
}

class _ActivityItem extends StatelessWidget {
  const _ActivityItem({
    required this.icon,
    required this.title,
    required this.subtitle,
  });

  final IconData icon;
  final String title;
  final String subtitle;

  @override
  Widget build(BuildContext context) {
    return ListTile(
      contentPadding: EdgeInsets.zero,
      leading: CircleAvatar(
        backgroundColor: const Color(0xFFE4F4FB),
        child: Icon(icon, color: AppColors.primaryBlue),
      ),
      title: Text(title),
      subtitle: Text(subtitle),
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
