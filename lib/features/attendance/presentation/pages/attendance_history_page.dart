import 'package:flutter/material.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import '../../../../core/theme/app_colors.dart';

class AttendanceHistoryPage extends StatefulWidget {
  const AttendanceHistoryPage({super.key});

  @override
  State<AttendanceHistoryPage> createState() => _AttendanceHistoryPageState();
}

class _AttendanceHistoryPageState extends State<AttendanceHistoryPage> {
  late Future<List<Map<String, dynamic>>> _historyFuture;

  @override
  void initState() {
    super.initState();
    _historyFuture = _loadHistory();
  }

  Future<List<Map<String, dynamic>>> _loadHistory() async {
    final records = await Supabase.instance.client
        .from('attendance_records')
        .select('''
          checked_in_at,
          member_category,
          branches(name),
          service_sessions(title, starts_at)
        ''')
        .eq('member_id', Supabase.instance.client.auth.currentUser!.id)
        .order('checked_in_at', ascending: false);

    return List<Map<String, dynamic>>.from(records);
  }

  String _formatDateTime(String? value) {
    if (value == null) return 'Date unavailable';

    final date = DateTime.tryParse(value)?.toLocal();

    if (date == null) return 'Date unavailable';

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

    final hour = date.hour.toString().padLeft(2, '0');
    final minute = date.minute.toString().padLeft(2, '0');

    return '${date.day} ${months[date.month - 1]} ${date.year} · $hour:$minute';
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: AppColors.background,
      appBar: AppBar(
        title: const Text('My attendance'),
        backgroundColor: AppColors.background,
        foregroundColor: const Color(0xFF173042),
        elevation: 0,
      ),
      body: FutureBuilder<List<Map<String, dynamic>>>(
        future: _historyFuture,
        builder: (context, snapshot) {
          if (snapshot.connectionState != ConnectionState.done) {
            return const Center(child: CircularProgressIndicator());
          }

          if (snapshot.hasError) {
            return const Center(
              child: Text('We could not load your attendance history.'),
            );
          }

          final records = snapshot.data ?? [];

          if (records.isEmpty) {
            return const Center(
              child: Padding(
                padding: EdgeInsets.all(32),
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Icon(
                      Icons.fact_check_outlined,
                      color: AppColors.primaryBlue,
                      size: 52,
                    ),
                    SizedBox(height: 16),
                    Text(
                      'No attendance recorded yet',
                      style: TextStyle(
                        color: Color(0xFF173042),
                        fontWeight: FontWeight.w700,
                        fontSize: 18,
                      ),
                    ),
                    SizedBox(height: 8),
                    Text(
                      'Scan the church QR code when you arrive for service.',
                      textAlign: TextAlign.center,
                      style: TextStyle(color: Color(0xFF62747D)),
                    ),
                  ],
                ),
              ),
            );
          }

          return RefreshIndicator(
            onRefresh: () async {
              setState(() {
                _historyFuture = _loadHistory();
              });

              await _historyFuture;
            },
            child: ListView(
              padding: const EdgeInsets.fromLTRB(20, 12, 20, 28),
              children: [
                const Text(
                  'Recent check-ins',
                  style: TextStyle(
                    fontSize: 22,
                    fontWeight: FontWeight.w700,
                    color: Color(0xFF173042),
                  ),
                ),
                const SizedBox(height: 8),
                const Text(
                  'Your recorded attendance across Miracle Manna branches.',
                  style: TextStyle(color: Color(0xFF62747D)),
                ),
                const SizedBox(height: 20),
                ...records.map((record) {
                  final branch = record['branches'];
                  final service = record['service_sessions'];

                  final branchName = branch is Map
                      ? branch['name'] as String? ?? 'Miracle Manna Branch'
                      : 'Miracle Manna Branch';

                  final serviceTitle = service is Map
                      ? service['title'] as String? ?? 'Church service'
                      : 'Church service';

                  return Container(
                    margin: const EdgeInsets.only(bottom: 12),
                    padding: const EdgeInsets.all(16),
                    decoration: BoxDecoration(
                      color: Colors.white,
                      borderRadius: BorderRadius.circular(18),
                    ),
                    child: Row(
                      children: [
                        const CircleAvatar(
                          radius: 23,
                          backgroundColor: Color(0x1F1198CC),
                          child: Icon(
                            Icons.check_circle_outline,
                            color: AppColors.primaryBlue,
                          ),
                        ),
                        const SizedBox(width: 14),
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(
                                serviceTitle,
                                style: const TextStyle(
                                  color: Color(0xFF173042),
                                  fontWeight: FontWeight.w700,
                                ),
                              ),
                              const SizedBox(height: 4),
                              Text(
                                branchName,
                                style: const TextStyle(
                                  color: Color(0xFF62747D),
                                ),
                              ),
                              const SizedBox(height: 4),
                              Text(
                                _formatDateTime(
                                  record['checked_in_at'] as String?,
                                ),
                                style: const TextStyle(
                                  color: Color(0xFF62747D),
                                  fontSize: 12,
                                ),
                              ),
                            ],
                          ),
                        ),
                      ],
                    ),
                  );
                }),
              ],
            ),
          );
        },
      ),
    );
  }
}
