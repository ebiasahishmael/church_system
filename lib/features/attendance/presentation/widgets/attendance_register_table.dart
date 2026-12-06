import 'package:flutter/material.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import '../../../../core/theme/app_colors.dart';
import '../../printing/attendance_print_platform.dart';
import '../../printing/attendance_print_report.dart';

class AttendanceRegisterTable extends StatefulWidget {
  const AttendanceRegisterTable({
    super.key,
    required this.start,
    required this.end,
    required this.periodLabel,
  });

  final DateTime start;
  final DateTime end;
  final String periodLabel;

  @override
  State<AttendanceRegisterTable> createState() =>
      _AttendanceRegisterTableState();
}

class _AttendanceRegisterTableState extends State<AttendanceRegisterTable> {
  static const _pageSize = 25;
  int _page = 0;
  bool _printing = false;
  late Future<Map<String, dynamic>> _future;

  @override
  void initState() {
    super.initState();
    _future = _load();
  }

  Future<Map<String, dynamic>> _load() async {
    final result = await Supabase.instance.client.rpc(
      'list_attendance_register',
      params: {
        'p_start': widget.start.toUtc().toIso8601String(),
        'p_end': widget.end.toUtc().toIso8601String(),
        'p_offset': _page * _pageSize,
        'p_limit': _pageSize,
      },
    );
    return Map<String, dynamic>.from(result as Map);
  }

  Future<void> _printRegister() async {
    // Open synchronously from the click so the browser permits the print tab.
    final target = openAttendancePrintWindow();
    if (target == null) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('Allow pop-ups to print from the web app.'),
        ),
      );
      return;
    }
    setState(() => _printing = true);
    try {
      final rows = <Map<String, dynamic>>[];
      final ids = <String>{};
      int? expectedTotal;
      while (true) {
        if (!mounted || target.isClosed) return;
        final response = await Supabase.instance.client
            .rpc(
              'list_attendance_register',
              params: {
                'p_start': widget.start.toUtc().toIso8601String(),
                'p_end': widget.end.toUtc().toIso8601String(),
                'p_offset': rows.length,
                'p_limit': 100,
              },
            )
            .timeout(const Duration(seconds: 30));
        if (!mounted || target.isClosed) return;
        final data = Map<String, dynamic>.from(response as Map);
        final total = (data['total'] as num).toInt();
        expectedTotal ??= total;
        if (total != expectedTotal) {
          throw StateError(
            'Attendance changed while preparing the report. Please try again.',
          );
        }
        final page = List<Map<String, dynamic>>.from(data['rows'] as List);
        for (final row in page) {
          if (!ids.add(row['id'].toString())) {
            throw StateError(
              'Attendance changed while preparing the report. Please try again.',
            );
          }
          rows.add(row);
        }
        target.progress(
          'Preparing attendance register: ${rows.length} of $total check-ins…',
        );
        if (rows.length >= total) break;
        if (page.isEmpty) {
          throw StateError(
            'The complete register could not be loaded. Please try again.',
          );
        }
      }
      target.render(
        AttendancePrintReport(
          title: 'Attendance register',
          caption: widget.periodLabel,
          count: rows.length,
          sections: [
            AttendancePrintSection(
              'Recorded attendance',
              const [
                '#',
                'Name',
                'Gender / category',
                'Branch',
                'Service',
                'Recorded at (GMT)',
              ],
              [
                for (var i = 0; i < rows.length; i++)
                  [
                    '${i + 1}',
                    _text(rows[i]['full_name']),
                    _gender(rows[i]['category']),
                    _text(rows[i]['branch_name']),
                    _text(rows[i]['service_title']),
                    _time(rows[i]['checked_in_at']),
                  ],
              ],
            ),
          ],
        ),
      );
    } catch (_) {
      target.error(
        'Could not prepare the complete attendance register. Close this tab and try again.',
      );
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            content: Text(
              'Could not prepare the attendance register. Please try again.',
            ),
          ),
        );
      }
    } finally {
      if (mounted) setState(() => _printing = false);
    }
  }

  void _goTo(int page) {
    setState(() {
      _page = page;
      _future = _load();
    });
  }

  String _text(dynamic value) {
    final text = value?.toString().trim() ?? '';
    return text.isEmpty ? 'Not recorded' : text;
  }

  String _gender(dynamic value) {
    switch (value) {
      case 'male':
        return 'Male';
      case 'female':
        return 'Female';
      case 'child':
        return 'Child';
      default:
        return 'Not recorded';
    }
  }

  String _time(dynamic value) {
    final date = DateTime.tryParse(value?.toString() ?? '')?.toUtc();
    if (date == null) return 'Not recorded';
    String two(int n) => n.toString().padLeft(2, '0');
    return '${two(date.day)}/${two(date.month)}/${date.year} · '
        '${two(date.hour)}:${two(date.minute)} GMT';
  }

  @override
  Widget build(BuildContext context) {
    return SizedBox(
      width: double.infinity,
      child: Card(
        child: Padding(
          padding: const EdgeInsets.all(24),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                children: [
                  Expanded(
                    child: Text(
                      'Attendance register',
                      style: Theme.of(context).textTheme.titleLarge,
                    ),
                  ),
                  const SizedBox(width: 12),
                  OutlinedButton.icon(
                    onPressed: _printing ? null : _printRegister,
                    icon: _printing
                        ? const SizedBox(
                            width: 18,
                            height: 18,
                            child: CircularProgressIndicator(strokeWidth: 2),
                          )
                        : const Icon(Icons.print_outlined, size: 18),
                    label: Text(_printing ? 'Preparing…' : 'Print'),
                  ),
                ],
              ),
              const SizedBox(height: 6),
              Text(
                widget.periodLabel,
                style: const TextStyle(color: AppColors.mutedText),
              ),
              const SizedBox(height: 6),
              const Text(
                'One row per service check-in · Dates and times are in Ghana time (GMT).',
                style: TextStyle(color: AppColors.mutedText, fontSize: 12),
              ),
              const SizedBox(height: 20),
              FutureBuilder<Map<String, dynamic>>(
                future: _future,
                builder: (context, snapshot) {
                  if (snapshot.connectionState != ConnectionState.done) {
                    return const Padding(
                      padding: EdgeInsets.all(24),
                      child: Center(child: CircularProgressIndicator()),
                    );
                  }
                  if (snapshot.hasError) {
                    return TextButton.icon(
                      onPressed: () => _goTo(_page),
                      icon: const Icon(Icons.refresh),
                      label: const Text(
                        'Could not load the attendance register. Retry',
                      ),
                    );
                  }
                  final data = snapshot.data!;
                  final total = (data['total'] as num).toInt();
                  final rows = List<Map<String, dynamic>>.from(
                    data['rows'] as List,
                  );
                  if (total == 0) {
                    return const Padding(
                      padding: EdgeInsets.symmetric(vertical: 24),
                      child: Text('No check-ins recorded for this period.'),
                    );
                  }
                  return Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      LayoutBuilder(
                        builder: (context, constraints) {
                          return SingleChildScrollView(
                            scrollDirection: Axis.horizontal,
                            child: ConstrainedBox(
                              constraints: BoxConstraints(
                                minWidth: constraints.maxWidth,
                              ),
                              child: DataTable(
                                columnSpacing: 24,
                                headingRowColor: const WidgetStatePropertyAll(
                                  Color(0xFFF1F7FA),
                                ),
                                dataRowMinHeight: 56,
                                dataRowMaxHeight: 88,
                                columns: const [
                                  DataColumn(label: Text('Name')),
                                  DataColumn(label: Text('Gender / category')),
                                  DataColumn(label: Text('Branch')),
                                  DataColumn(label: Text('Service')),
                                  DataColumn(label: Text('Recorded at (GMT)')),
                                ],
                                rows: rows
                                    .map(
                                      (row) => DataRow(
                                        cells: [
                                          DataCell(
                                            Text(_text(row['full_name'])),
                                          ),
                                          DataCell(
                                            Text(_gender(row['category'])),
                                          ),
                                          DataCell(
                                            Text(_text(row['branch_name'])),
                                          ),
                                          DataCell(
                                            Text(_text(row['service_title'])),
                                          ),
                                          DataCell(
                                            Text(_time(row['checked_in_at'])),
                                          ),
                                        ],
                                      ),
                                    )
                                    .toList(),
                              ),
                            ),
                          );
                        },
                      ),
                      const SizedBox(height: 16),
                      Wrap(
                        spacing: 12,
                        runSpacing: 12,
                        crossAxisAlignment: WrapCrossAlignment.center,
                        children: [
                          Text(
                            '${_page * _pageSize + 1}–${_page * _pageSize + rows.length} of $total check-ins',
                          ),
                          OutlinedButton.icon(
                            onPressed: _page == 0
                                ? null
                                : () => _goTo(_page - 1),
                            icon: const Icon(Icons.chevron_left),
                            label: const Text('Previous'),
                          ),
                          OutlinedButton.icon(
                            onPressed: (_page + 1) * _pageSize >= total
                                ? null
                                : () => _goTo(_page + 1),
                            icon: const Icon(Icons.chevron_right),
                            label: const Text('Next'),
                          ),
                        ],
                      ),
                    ],
                  );
                },
              ),
            ],
          ),
        ),
      ),
    );
  }
}
