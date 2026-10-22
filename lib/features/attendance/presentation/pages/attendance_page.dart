import 'package:flutter/material.dart';

import '../../../../core/theme/app_colors.dart';
import 'qr_scanner_page.dart';
import '../../../profile/data/profile_completion_service.dart';
import '../../../profile/presentation/pages/profile_setup_page.dart';
import 'package:supabase_flutter/supabase_flutter.dart';
import 'attendance_history_page.dart';

class AttendancePage extends StatefulWidget {
  const AttendancePage({super.key});

  @override
  State<AttendancePage> createState() => _AttendancePageState();
}

class _AttendancePageState extends State<AttendancePage> {
  bool isCheckedIn = false;
  String? checkedInBranch;

  final Map<String, String> branchCodes = const {
    'mmc://attendance/kumasi': 'Kumasi Branch',
    'mmc://attendance/sunyani': 'Sunyani Branch',
    'mmc://attendance/accra': 'Accra Branch',
  };

  Future<void> _scanAttendanceCode() async {
    final scannedCode = await Navigator.push<String>(
      context,
      MaterialPageRoute(builder: (context) => const QrScannerPage()),
    );

    if (scannedCode == null || !mounted) {
      return;
    }

    final branchName = branchCodes[scannedCode.toLowerCase()];

    if (branchName == null) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text(
            'This is not a Miracle Manna Church attendance QR code.',
          ),
        ),
      );
      return;
    }

    try {
      final branchCode = scannedCode.toLowerCase().split('/').last;

      final response = await Supabase.instance.client.rpc(
        'record_qr_attendance',
        params: {'p_branch_code': branchCode},
      );

      final result = Map<String, dynamic>.from(response as Map);

      if (result['success'] != true) {
        if (!mounted) return;

        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text(
              result['message'] as String? ?? 'We could not record attendance.',
            ),
          ),
        );
        return;
      }

      if (!mounted) return;

      setState(() {
        isCheckedIn = true;
        checkedInBranch = branchName;
      });

      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(
            result['message'] as String? ??
                'Attendance recorded for $branchName.',
          ),
        ),
      );
    } catch (_) {
      if (!mounted) return;

      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('We could not record attendance. Please try again.'),
        ),
      );
    }
  }

  Future<void> _checkProfileBeforeScanning() async {
    try {
      final profile = await ProfileCompletionService.loadMyProfile();

      if (!ProfileCompletionService.isComplete(profile)) {
        if (!mounted) return;

        final completed = await Navigator.of(context).push<bool>(
          MaterialPageRoute(
            builder: (_) =>
                ProfileSetupPage(profile: profile, allowSkip: false),
          ),
        );

        if (completed != true) return;
      }
      await _scanAttendanceCode();
    } catch (_) {
      if (!mounted) return;

      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('We could not check your profile. Please try again.'),
        ),
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: const Text(
          'Check in',
          style: TextStyle(fontWeight: FontWeight.bold),
        ),
      ),
      body: ListView(
        padding: const EdgeInsets.all(20),
        children: [
          const Text(
            'Service attendance',
            style: TextStyle(fontSize: 24, fontWeight: FontWeight.bold),
          ),
          const SizedBox(height: 8),
          const Text(
            'Scan the QR code displayed at your church branch.',
            style: TextStyle(color: AppColors.mutedText),
          ),
          const SizedBox(height: 28),
          Card(
            child: Padding(
              padding: const EdgeInsets.all(24),
              child: Column(
                children: [
                  CircleAvatar(
                    radius: 38,
                    backgroundColor: AppColors.primaryBlue.withValues(
                      alpha: 0.14,
                    ),
                    child: const Icon(
                      Icons.qr_code_scanner,
                      size: 42,
                      color: AppColors.primaryBlue,
                    ),
                  ),
                  const SizedBox(height: 20),
                  const Text(
                    'Ready to check in?',
                    style: TextStyle(fontSize: 20, fontWeight: FontWeight.bold),
                  ),
                  const SizedBox(height: 8),
                  const Text(
                    'Your account details will be used automatically. '
                    'You do not need to enter your name again.',
                    textAlign: TextAlign.center,
                    style: TextStyle(color: AppColors.mutedText),
                  ),
                  const SizedBox(height: 20),
                  Column(
                    children: [
                      FilledButton.icon(
                        onPressed: _checkProfileBeforeScanning,
                        icon: const Icon(Icons.qr_code_scanner),
                        label: const Text('Scan branch QR code'),
                      ),
                      TextButton.icon(
                        onPressed: () {
                          Navigator.of(context).push(
                            MaterialPageRoute(
                              builder: (_) => const AttendanceHistoryPage(),
                            ),
                          );
                        },
                        icon: const Icon(Icons.history_outlined),
                        label: const Text('View attendance history'),
                      ),
                    ],
                  ),
                ],
              ),
            ),
          ),
          const SizedBox(height: 20),
          if (isCheckedIn)
            Card(
              color: const Color(0xFFE7F7EC),
              child: ListTile(
                contentPadding: const EdgeInsets.all(16),
                leading: const CircleAvatar(
                  backgroundColor: Color(0xFF48B964),
                  child: Icon(Icons.check, color: Colors.white),
                ),
                title: const Text('Attendance recorded'),
                subtitle: Text(
                  'You checked in successfully at $checkedInBranch.',
                ),
              ),
            ),

          const SizedBox(height: 18),

          const Card(
            child: ListTile(
              contentPadding: EdgeInsets.all(16),
              leading: CircleAvatar(
                backgroundColor: Color(0xFFFFF8C9),
                child: Icon(
                  Icons.support_agent_outlined,
                  color: AppColors.darkText,
                ),
              ),
              title: Text('Having trouble checking in?'),
              subtitle: Text(
                'Please ask an usher or administrator for manual check-in.',
              ),
            ),
          ),
          SizedBox(height: 18.0),
        ],
      ),
    );
  }
}
