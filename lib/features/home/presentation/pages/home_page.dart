import 'package:flutter/material.dart';

import '../../../../core/theme/app_colors.dart';

class HomePage extends StatelessWidget {
  const HomePage({
    super.key,
    required this.onOpenEvents,
    required this.onOpenGiving,
    required this.onOpenCheckIn,
    required this.onOpenProfile,
  });

  final VoidCallback onOpenEvents;
  final VoidCallback onOpenGiving;
  final VoidCallback onOpenCheckIn;
  final VoidCallback onOpenProfile;

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: const Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(Icons.church_outlined),
            SizedBox(width: 8),
            Text(
              'Miracle Manna',
              style: TextStyle(fontWeight: FontWeight.bold),
            ),
          ],
        ),
        actions: [
          IconButton(
            onPressed: () {},
            tooltip: 'Notifications',
            icon: const Icon(Icons.notifications_outlined),
          ),
          Padding(
            padding: const EdgeInsets.only(right: 16),
            child: InkWell(
              onTap: onOpenProfile,
              borderRadius: BorderRadius.circular(30),
              child: const CircleAvatar(
                backgroundColor: AppColors.primaryBlue,
                child: Text(
                  'AE',
                  style: TextStyle(
                    color: Colors.white,
                    fontWeight: FontWeight.bold,
                  ),
                ),
              ),
            ),
          ),
        ],
      ),
      body: ListView(
        padding: const EdgeInsets.all(20),
        children: [
          const Text(
            'Good morning, Ama',
            style: TextStyle(fontSize: 26, fontWeight: FontWeight.bold),
          ),
          const SizedBox(height: 4),
          const Text(
            'Kumasi Branch',
            style: TextStyle(color: AppColors.mutedText, fontSize: 16),
          ),
          const SizedBox(height: 24),
          _CheckInCard(onCheckIn: onOpenCheckIn),
          const SizedBox(height: 28),
          _SectionHeader(
            title: 'Announcements',
            actionLabel: 'View all',
            onActionPressed: () {},
          ),
          const SizedBox(height: 12),
          const _AnnouncementCard(
            icon: Icons.campaign_outlined,
            title: 'Midweek Prayer Meeting',
            message: 'Join us this Wednesday at 6:00 PM.',
            color: AppColors.primaryBlue,
          ),
          const _AnnouncementCard(
            icon: Icons.volunteer_activism_outlined,
            title: 'Special Thanksgiving Offering',
            message: 'Please prepare your thanksgiving offering.',
            color: AppColors.crossRed,
          ),
          const SizedBox(height: 24),
          _SectionHeader(
            title: 'Upcoming events',
            actionLabel: 'See calendar',
            onActionPressed: onOpenEvents,
          ),
          const SizedBox(height: 12),
          const _EventPreviewCard(
            day: '07',
            month: 'SEP',
            title: 'Sunday Worship Service',
            time: '7:00 AM',
            location: 'Kumasi Branch',
          ),
          const _EventPreviewCard(
            day: '10',
            month: 'SEP',
            title: 'Midweek Prayer Meeting',
            time: '6:00 PM',
            location: 'Kumasi Branch',
          ),
          const SizedBox(height: 24),
          Card(
            child: ListTile(
              contentPadding: const EdgeInsets.all(16),
              leading: const CircleAvatar(
                backgroundColor: Color(0xFFFFF8C9),
                child: Icon(
                  Icons.volunteer_activism_outlined,
                  color: AppColors.darkText,
                ),
              ),
              title: const Text('Support the church'),
              subtitle: const Text(
                'Give tithe, offering, or a special contribution.',
              ),
              trailing: const Icon(Icons.chevron_right),
              onTap: onOpenGiving,
            ),
          ),
        ],
      ),
    );
  }
}

class _CheckInCard extends StatelessWidget {
  const _CheckInCard({required this.onCheckIn});

  final VoidCallback onCheckIn;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.all(20),
      decoration: BoxDecoration(
        color: AppColors.primaryBlue,
        borderRadius: BorderRadius.circular(24),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const Icon(Icons.qr_code_scanner, color: Colors.white, size: 34),
          const SizedBox(height: 18),
          const Text(
            'Attending a service?',
            style: TextStyle(
              color: Colors.white,
              fontSize: 21,
              fontWeight: FontWeight.bold,
            ),
          ),
          const SizedBox(height: 6),
          const Text(
            'Scan the branch QR code to record your attendance.',
            style: TextStyle(color: Color(0xFFD9F2FC)),
          ),
          const SizedBox(height: 18),
          FilledButton.icon(
            onPressed: onCheckIn,
            icon: const Icon(Icons.qr_code_scanner),
            label: const Text('Check in now'),
            style: FilledButton.styleFrom(
              backgroundColor: Colors.white,
              foregroundColor: AppColors.primaryBlue,
            ),
          ),
        ],
      ),
    );
  }
}

class _SectionHeader extends StatelessWidget {
  const _SectionHeader({
    required this.title,
    required this.actionLabel,
    required this.onActionPressed,
  });

  final String title;
  final String actionLabel;
  final VoidCallback onActionPressed;

  @override
  Widget build(BuildContext context) {
    return Row(
      children: [
        Text(title, style: Theme.of(context).textTheme.titleLarge),
        const Spacer(),
        TextButton(onPressed: onActionPressed, child: Text(actionLabel)),
      ],
    );
  }
}

class _AnnouncementCard extends StatelessWidget {
  const _AnnouncementCard({
    required this.icon,
    required this.title,
    required this.message,
    required this.color,
  });

  final IconData icon;
  final String title;
  final String message;
  final Color color;

  @override
  Widget build(BuildContext context) {
    return Card(
      margin: const EdgeInsets.only(bottom: 12),
      child: ListTile(
        contentPadding: const EdgeInsets.all(16),
        leading: CircleAvatar(
          backgroundColor: color.withValues(alpha: 0.14),
          child: Icon(icon, color: color),
        ),
        title: Text(title),
        subtitle: Text(message),
      ),
    );
  }
}

class _EventPreviewCard extends StatelessWidget {
  const _EventPreviewCard({
    required this.day,
    required this.month,
    required this.title,
    required this.time,
    required this.location,
  });

  final String day;
  final String month;
  final String title;
  final String time;
  final String location;

  @override
  Widget build(BuildContext context) {
    return Card(
      margin: const EdgeInsets.only(bottom: 12),
      child: ListTile(
        contentPadding: const EdgeInsets.all(16),
        leading: Container(
          width: 52,
          padding: const EdgeInsets.symmetric(vertical: 8),
          decoration: BoxDecoration(
            color: const Color(0xFFE4F4FB),
            borderRadius: BorderRadius.circular(12),
          ),
          child: Column(
            children: [
              Text(
                day,
                style: const TextStyle(
                  fontSize: 18,
                  fontWeight: FontWeight.bold,
                  color: AppColors.primaryBlue,
                ),
              ),
              Text(
                month,
                style: const TextStyle(
                  fontSize: 11,
                  fontWeight: FontWeight.bold,
                  color: AppColors.primaryBlue,
                ),
              ),
            ],
          ),
        ),
        title: Text(title),
        subtitle: Text('$time • $location'),
        trailing: const Icon(Icons.chevron_right),
        //onTap: () => onOpenEvents,
      ),
    );
  }
}
