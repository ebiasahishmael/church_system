import 'package:flutter/material.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import '../../../../core/theme/app_colors.dart';

class UpcomingServicesCard extends StatefulWidget {
  const UpcomingServicesCard({super.key});

  @override
  State<UpcomingServicesCard> createState() => _UpcomingServicesCardState();
}

class _UpcomingServicesCardState extends State<UpcomingServicesCard> {
  late Future<List<Map<String, dynamic>>> _future;

  @override
  void initState() {
    super.initState();
    _future = _load();
  }

  Future<List<Map<String, dynamic>>> _load() async {
    final rows = await Supabase.instance.client
        .from('service_sessions')
        .select('title, starts_at, ends_at, branches(name)')
        .gt('ends_at', DateTime.now().toUtc().toIso8601String())
        .order('starts_at')
        .limit(10);

    return List<Map<String, dynamic>>.from(rows);
  }

  void _refresh() {
    setState(() {
      _future = _load();
    });
  }

  String _time(DateTime date) {
    final hour = date.hour.toString().padLeft(2, '0');
    final minute = date.minute.toString().padLeft(2, '0');
    return '$hour:$minute';
  }

  String _schedule(DateTime start, DateTime end) {
    return '${start.day}/${start.month}/${start.year}'
        ' · ${_time(start)}–${_time(end)} GMT';
  }

  @override
  Widget build(BuildContext context) {
    return Card(
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                const Expanded(
                  child: Text(
                    'Service schedule',
                    style: TextStyle(fontSize: 18, fontWeight: FontWeight.w700),
                  ),
                ),
                IconButton(
                  tooltip: 'Refresh services',
                  onPressed: _refresh,
                  icon: const Icon(Icons.refresh),
                ),
              ],
            ),
            const Text(
              'All branches · Times shown in Ghana time',
              style: TextStyle(color: AppColors.mutedText),
            ),
            const SizedBox(height: 12),
            FutureBuilder<List<Map<String, dynamic>>>(
              future: _future,
              builder: (context, snapshot) {
                if (snapshot.connectionState != ConnectionState.done) {
                  return const Padding(
                    padding: EdgeInsets.all(16),
                    child: Center(child: CircularProgressIndicator()),
                  );
                }

                if (snapshot.hasError) {
                  return const Text(
                    'Could not load services. Tap refresh to try again.',
                  );
                }

                final sessions = snapshot.data ?? [];

                if (sessions.isEmpty) {
                  return const Text('No upcoming services scheduled.');
                }

                return Column(
                  children: sessions.map((session) {
                    final start = DateTime.parse(
                      session['starts_at'] as String,
                    ).toUtc();
                    final end = DateTime.parse(
                      session['ends_at'] as String,
                    ).toUtc();
                    final now = DateTime.now().toUtc();
                    final active = !now.isBefore(start) && now.isBefore(end);

                    final branch = session['branches'];
                    final branchName = branch is Map
                        ? branch['name'] as String? ?? 'Church branch'
                        : 'Church branch';

                    return ListTile(
                      contentPadding: EdgeInsets.zero,
                      leading: Icon(
                        active ? Icons.radio_button_checked : Icons.schedule,
                        color: AppColors.primaryBlue,
                      ),
                      title: Text(
                        session['title'] as String? ?? 'Church service',
                      ),
                      subtitle: Text(
                        '$branchName\n${_schedule(start, end)}'
                        '${active ? '\nService in progress' : ''}',
                      ),
                      isThreeLine: true,
                    );
                  }).toList(),
                );
              },
            ),
          ],
        ),
      ),
    );
  }
}
