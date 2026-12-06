import 'package:flutter/material.dart';

import '../../../../core/theme/app_colors.dart';
import 'qr_scanner_page.dart';
import '../../../profile/data/profile_completion_service.dart';
import '../../../profile/presentation/pages/profile_setup_page.dart';
import 'package:supabase_flutter/supabase_flutter.dart';
import 'attendance_history_page.dart';
import '../../../../shared/widgets/member_page_background.dart';

class AttendancePage extends StatefulWidget {
  const AttendancePage({super.key});

  @override
  State<AttendancePage> createState() => _AttendancePageState();
}

class _AttendancePageState extends State<AttendancePage> {
  bool isCheckedIn = false;
  String? checkedInBranch;

  String? _branchCodeFromQr(String value) {
    final uri = Uri.tryParse(value.trim());
    if (uri == null ||
        uri.scheme.toLowerCase() != 'mmc' ||
        uri.host.toLowerCase() != 'attendance' ||
        uri.userInfo.isNotEmpty ||
        uri.hasPort ||
        uri.hasQuery ||
        uri.hasFragment ||
        uri.pathSegments.length != 1) {
      return null;
    }
    final code = uri.pathSegments.single.toLowerCase();
    if (code.length < 2 ||
        code.length > 40 ||
        !RegExp(r'^[a-z0-9]+(-[a-z0-9]+)*$').hasMatch(code)) {
      return null;
    }
    return code;
  }

  Future<void> _scanAttendanceCode() async {
    if (!mounted) return;
    final scannedCode = await Navigator.push<String>(
      context,
      MaterialPageRoute(builder: (_) => const QrScannerPage()),
    );
    if (scannedCode == null || !mounted) return;

    final branchCode = _branchCodeFromQr(scannedCode);
    if (branchCode == null) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text(
            'This is not a valid Miracle Manna Church attendance QR code.',
          ),
        ),
      );
      return;
    }

    try {
      final client = Supabase.instance.client;
      // Validate against the current database rather than a fixed branch list.
      final branch = await client
          .from('branches')
          .select('name')
          .eq('code', branchCode)
          .maybeSingle();
      if (!mounted) return;
      if (branch == null) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            content: Text(
              'This branch could not be found. Please speak to an administrator.',
            ),
          ),
        );
        return;
      }
      final branchName = branch['name'] as String? ?? 'Church branch';

      // The server remains responsible for profile, service, and duplicate checks.
      final response = await client.rpc(
        'record_qr_attendance',
        params: {'p_branch_code': branchCode},
      );
      final result = Map<String, dynamic>.from(response as Map);
      if (!mounted) return;
      if (result['success'] != true) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text(
              result['message'] as String? ?? 'We could not record attendance.',
            ),
          ),
        );
        return;
      }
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
    final width = MediaQuery.sizeOf(context).width;
    final horizontalPadding = width > 640 ? (width - 600) / 2 : 20.0;

    return Scaffold(
      backgroundColor: const Color(0xFFEAF6FB),
      appBar: AppBar(
        title: const Text('Check-in'),
        backgroundColor: const Color(0xFFEAF6FB),
        surfaceTintColor: Colors.transparent,
        elevation: 0,
        scrolledUnderElevation: 0,
      ),
      body: MemberPageBackground(
        child: ListView(
          padding: EdgeInsets.fromLTRB(
            horizontalPadding,
            12,
            horizontalPadding,
            100,
          ),
          children: [
            const Text(
              'Check in for service',
              style: TextStyle(
                fontSize: 26,
                fontWeight: FontWeight.w700,
                letterSpacing: -0.6,
                color: AppColors.darkText,
              ),
            ),
            const SizedBox(height: 8),
            const Text(
              'Scan the QR code displayed at your church branch.',
              style: TextStyle(
                fontSize: 14,
                height: 1.5,
                color: AppColors.mutedText,
              ),
            ),
            const SizedBox(height: 26),

            Container(
              padding: const EdgeInsets.all(24),
              decoration: BoxDecoration(
                color: Colors.white,
                borderRadius: BorderRadius.circular(26),
                border: Border.all(color: const Color(0xFFE4EDF2)),
                boxShadow: [
                  BoxShadow(
                    color: const Color(0xFF153343).withValues(alpha: 0.035),
                    blurRadius: 24,
                    offset: const Offset(0, 8),
                  ),
                ],
              ),
              child: Column(
                children: [
                  const SizedBox(height: 8),
                  Container(
                    padding: const EdgeInsets.all(16),
                    decoration: const BoxDecoration(
                      color: Color(0xFFF1F8FC),
                      shape: BoxShape.circle,
                    ),
                    child: Container(
                      width: 80,
                      height: 80,
                      decoration: BoxDecoration(
                        color: const Color(0xFFE0F2F9),
                        borderRadius: BorderRadius.circular(26),
                      ),
                      child: const Icon(
                        Icons.qr_code_scanner_rounded,
                        size: 42,
                        color: AppColors.primaryBlue,
                      ),
                    ),
                  ),
                  const SizedBox(height: 24),
                  const Text(
                    'Ready when you are',
                    textAlign: TextAlign.center,
                    style: TextStyle(
                      fontSize: 21,
                      fontWeight: FontWeight.w700,
                      letterSpacing: -0.3,
                      color: AppColors.darkText,
                    ),
                  ),
                  const SizedBox(height: 10),
                  const Text(
                    'Your profile details are used automatically. '
                    'Scan once for each service you attend.',
                    textAlign: TextAlign.center,
                    style: TextStyle(
                      fontSize: 14,
                      height: 1.5,
                      color: AppColors.mutedText,
                    ),
                  ),
                  const SizedBox(height: 24),
                  SizedBox(
                    width: double.infinity,
                    child: FilledButton.icon(
                      onPressed: _checkProfileBeforeScanning,
                      icon: const Icon(Icons.qr_code_scanner, size: 20),
                      label: const Text('Scan church QR code'),
                    ),
                  ),
                  const SizedBox(height: 8),
                ],
              ),
            ),

            if (isCheckedIn) ...[
              const SizedBox(height: 18),
              Container(
                padding: const EdgeInsets.all(18),
                decoration: BoxDecoration(
                  color: const Color(0xFFECF8F1),
                  borderRadius: BorderRadius.circular(20),
                  border: Border.all(color: const Color(0xFFD5EDDF)),
                ),
                child: Row(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    const Icon(
                      Icons.check_circle_rounded,
                      color: Color(0xFF299862),
                    ),
                    const SizedBox(width: 12),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          const Text(
                            'Attendance recorded',
                            style: TextStyle(
                              fontWeight: FontWeight.w700,
                              color: Color(0xFF226E4A),
                            ),
                          ),
                          const SizedBox(height: 4),
                          Text(
                            'You checked in at '
                            '${checkedInBranch ?? 'your church branch'}.',
                            style: const TextStyle(
                              fontSize: 13,
                              color: Color(0xFF42765A),
                            ),
                          ),
                        ],
                      ),
                    ),
                  ],
                ),
              ),
            ],

            const SizedBox(height: 20),
            Material(
              color: Colors.white,
              borderRadius: BorderRadius.circular(20),
              clipBehavior: Clip.antiAlias,
              child: ListTile(
                contentPadding: const EdgeInsets.symmetric(
                  horizontal: 18,
                  vertical: 8,
                ),
                leading: const Icon(
                  Icons.history_rounded,
                  color: AppColors.primaryBlue,
                ),
                title: const Text(
                  'My attendance',
                  style: TextStyle(fontWeight: FontWeight.w600),
                ),
                subtitle: const Text(
                  'View your recorded check-ins',
                  style: TextStyle(fontSize: 12, color: AppColors.mutedText),
                ),
                trailing: const Icon(
                  Icons.arrow_forward_rounded,
                  size: 18,
                  color: AppColors.mutedText,
                ),
                onTap: () {
                  Navigator.of(context).push(
                    MaterialPageRoute(
                      builder: (_) => const AttendanceHistoryPage(),
                    ),
                  );
                },
              ),
            ),

            const SizedBox(height: 24),
            const Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Icon(
                  Icons.help_outline_rounded,
                  size: 18,
                  color: AppColors.mutedText,
                ),
                SizedBox(width: 10),
                Expanded(
                  child: Text(
                    'Having trouble scanning? Please speak to an usher '
                    'or administrator for help.',
                    style: TextStyle(
                      fontSize: 12,
                      height: 1.5,
                      color: AppColors.mutedText,
                    ),
                  ),
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }
}
