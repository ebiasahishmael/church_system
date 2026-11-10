import 'package:flutter/material.dart';
import 'package:supabase_flutter/supabase_flutter.dart';
import '../../features/events/presentation/pages/events_page.dart';
import '../../core/theme/app_colors.dart';

class UpcomingEventsPreview extends StatefulWidget {
  const UpcomingEventsPreview({
    super.key,
    required this.onOpenCalendar,
    this.revision = 0,
  });

  final VoidCallback onOpenCalendar;
  final int revision;

  @override
  State<UpcomingEventsPreview> createState() => _UpcomingEventsPreviewState();
}

class _UpcomingEventsPreviewState extends State<UpcomingEventsPreview> {
  late Future<List<Map<String, dynamic>>> _future;

  @override
  void initState() {
    super.initState();
    _future = _load();
  }

  @override
  void didUpdateWidget(covariant UpcomingEventsPreview oldWidget) {
    super.didUpdateWidget(oldWidget);

    if (oldWidget.revision != widget.revision) {
      _future = _load();
    }
  }

  Future<List<Map<String, dynamic>>> _load() async {
    final rows = await Supabase.instance.client
        .from('service_sessions')
        .select('id, title, starts_at, ends_at, branches(name)')
        .gte('starts_at', DateTime.now().toUtc().toIso8601String())
        .order('starts_at')
        .limit(3);

    return List<Map<String, dynamic>>.from(rows);
  }

  String _time(DateTime date) {
    final hour = date.hour.toString().padLeft(2, '0');
    final minute = date.minute.toString().padLeft(2, '0');

    return '$hour:$minute GMT';
  }

  @override
  Widget build(BuildContext context) {
    return FutureBuilder<List<Map<String, dynamic>>>(
      future: _future,
      builder: (context, snapshot) {
        if (snapshot.connectionState != ConnectionState.done) {
          return const Padding(
            padding: EdgeInsets.all(20),
            child: Center(child: CircularProgressIndicator()),
          );
        }

        if (snapshot.hasError) {
          return TextButton.icon(
            onPressed: () {
              setState(() {
                _future = _load();
              });
            },
            icon: const Icon(Icons.refresh),
            label: const Text('Could not load events. Retry'),
          );
        }

        final events = snapshot.data ?? [];

        if (events.isEmpty) {
          return const Card(
            child: Padding(
              padding: EdgeInsets.all(20),
              child: Text(
                'No upcoming events scheduled.',
                style: TextStyle(color: AppColors.mutedText),
              ),
            ),
          );
        }

        const months = [
          'JAN',
          'FEB',
          'MAR',
          'APR',
          'MAY',
          'JUN',
          'JUL',
          'AUG',
          'SEP',
          'OCT',
          'NOV',
          'DEC',
        ];

        return Column(
          children: events.map((event) {
            final start = DateTime.parse(event['starts_at'] as String).toUtc();

            final branch = event['branches'];
            final branchName = branch is Map
                ? branch['name'] as String? ?? 'Church branch'
                : 'Church branch';

            return Card(
              margin: const EdgeInsets.only(bottom: 12),
              child: ListTile(
                contentPadding: const EdgeInsets.all(16),
                leading: Container(
                  width: 52,
                  height: 56,
                  decoration: BoxDecoration(
                    color: const Color(0xFFE4F4FB),
                    borderRadius: BorderRadius.circular(12),
                  ),
                  child: Column(
                    mainAxisAlignment: MainAxisAlignment.center,
                    children: [
                      Text(
                        start.day.toString().padLeft(2, '0'),
                        style: const TextStyle(
                          fontSize: 20,
                          fontWeight: FontWeight.bold,
                          color: AppColors.primaryBlue,
                        ),
                      ),
                      Text(
                        months[start.month - 1],
                        style: const TextStyle(
                          fontSize: 11,
                          fontWeight: FontWeight.bold,
                          color: AppColors.primaryBlue,
                        ),
                      ),
                    ],
                  ),
                ),
                title: Text(event['title'] as String? ?? 'Church event'),
                subtitle: Text('${_time(start)} · $branchName'),
                trailing: const Icon(Icons.chevron_right),
                onTap: () {
                  Navigator.of(context).push(
                    MaterialPageRoute(
                      builder: (_) => EventsPage(initialDate: start),
                    ),
                  );
                },
              ),
            );
          }).toList(),
        );
      },
    );
  }
}
