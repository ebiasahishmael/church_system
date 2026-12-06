import 'dart:async';
import 'package:flutter/material.dart';
import 'package:supabase_flutter/supabase_flutter.dart';
import '../../../../core/theme/app_colors.dart';
import '../../data/reports_service.dart';
import '../../printing/report_print_platform.dart';
import '../../printing/report_print_report.dart';

const _reportLabels = {
  'attendance': 'Attendance by Service',
  'giving': 'Confirmed Giving',
  'ledger': 'Income & Expenses',
  'members': 'Member Registrations',
  'assets': 'Current Asset Register',
};
String _text(dynamic value, [String fallback = '-']) {
  final text = value?.toString().trim() ?? '';
  return text.isEmpty ? fallback : text;
}

int _number(dynamic value) => int.tryParse(value?.toString() ?? '') ?? 0;
String _errorText(Object error) => error is PostgrestException
    ? error.message
    : error is StateError
    ? error.message.toString()
    : 'Could not load the report. Please try again.';
String _date(DateTime date) => '${date.day}/${date.month}/${date.year}';
InputDecoration _decoration(String label) => InputDecoration(
  labelText: label,
  filled: true,
  fillColor: Colors.white,
  border: OutlineInputBorder(
    borderRadius: BorderRadius.circular(14),
    borderSide: const BorderSide(color: Color(0xFFE4EDF2)),
  ),
);
Widget _panel(Widget child) => Container(
  padding: const EdgeInsets.all(22),
  decoration: BoxDecoration(
    color: Colors.white,
    borderRadius: BorderRadius.circular(22),
    border: Border.all(color: const Color(0xFFE4EDF2)),
  ),
  child: child,
);

class ReportsPage extends StatefulWidget {
  const ReportsPage({super.key});
  @override
  State<ReportsPage> createState() => _ReportsPageState();
}

class _ReportsPageState extends State<ReportsPage> with WidgetsBindingObserver {
  Timer? _timer;
  Map<String, dynamic>? _options, _data;
  String? _error, _branch;
  String _type = 'attendance';
  bool _loading = true, _printing = false, _dialogOpen = false;
  int _page = 0, _request = 0;
  late DateTime _start, _end;
  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    final now = DateTime.now().toUtc();
    _start = DateTime.utc(now.year, now.month);
    _end = DateTime.utc(now.year, now.month + 1);
    _load();
    _startTimer();
  }

  void _startTimer() {
    _timer?.cancel();
    _timer = Timer.periodic(const Duration(minutes: 1), (_) {
      if (!_loading && !_printing && !_dialogOpen) _load();
    });
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.resumed) {
      if (!_printing && !_dialogOpen) _load();
      _startTimer();
    } else {
      _timer?.cancel();
    }
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    _timer?.cancel();
    super.dispose();
  }

  Map<String, dynamic> get _params => {
    'p_report': _type,
    'p_start': ReportsService.dateKey(_start),
    'p_end': ReportsService.dateKey(_end),
    'p_branch_id': _branch,
  };
  String get _scope {
    final branches = List<Map<String, dynamic>>.from(
      _options?['branches'] ?? [],
    );
    return _branch == null
        ? _text(_options?['scope'], 'Authorised branches')
        : _text(
            branches.where((b) => b['id'] == _branch).firstOrNull?['name'],
            _branch!,
          );
  }

  Future<void> _load() async {
    final request = ++_request;
    setState(() {
      _loading = true;
      _error = null;
    });
    try {
      final options = await ReportsService.options();
      if (!mounted || request != _request) return;
      final types = List<String>.from(options['types'] as List);
      if (types.isEmpty) {
        throw StateError('No reports are available for your account.');
      }
      final branches = List<Map<String, dynamic>>.from(
        options['branches'] as List,
      );
      if (!types.contains(_type)) {
        _type = types.first;
        _page = 0;
      }
      if (_branch != null && !branches.any((b) => b['id'] == _branch)) {
        _branch = null;
        _page = 0;
      }
      final data = await ReportsService.load(_params, page: _page);
      if (!mounted || request != _request) return;
      final total = _number(data['total_count']);
      if (_page > 0 && _page * 25 >= total) {
        _page = total == 0 ? 0 : (total - 1) ~/ 25;
        _load();
        return;
      }
      setState(() {
        _data = data;
        _options = options;
        _loading = false;
      });
    } catch (error) {
      if (mounted && request == _request) {
        setState(() {
          _error = _errorText(error);
          _loading = false;
          _data = null;
          _options = null;
        });
      }
    }
  }

  void _filter(VoidCallback change) {
    change();
    _page = 0;
    _data = null;
    _load();
  }

  Future<void> _pickDates() async {
    _dialogOpen = true;
    final range = await showDateRangePicker(
      context: context,
      firstDate: DateTime(2000),
      lastDate: DateTime(2100, 12, 31),
      initialDateRange: DateTimeRange(
        start: DateTime(_start.year, _start.month, _start.day),
        end: DateTime(
          _end.year,
          _end.month,
          _end.day,
        ).subtract(const Duration(days: 1)),
      ),
    );
    if (!mounted) return;
    _dialogOpen = false;
    if (range == null) return;
    final start = DateTime.utc(
      range.start.year,
      range.start.month,
      range.start.day,
    );
    final end = DateTime.utc(
      range.end.year,
      range.end.month,
      range.end.day + 1,
    );
    if (end.difference(start).inDays > 3660) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('Choose a date range of no more than ten years.'),
        ),
      );
      return;
    }
    _filter(() {
      _start = start;
      _end = end;
    });
  }

  Future<void> _print() async {
    if (_printing || _loading || _data == null) return;
    final window = openReportPrintWindow();
    if (window == null) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text(
            'Allow browser pop-ups for this app, then try printing again.',
          ),
        ),
      );
      return;
    }
    final params = Map<String, dynamic>.from(_params);
    final scope = _scope;
    setState(() => _printing = true);
    try {
      final report = await ReportsService.loadComplete(
        params,
        cancelled: () => !mounted || window.isClosed,
      );
      if (!mounted || window.isClosed) return;
      window.render(buildReportPrintReport(report, scope));
    } catch (error) {
      final message = _errorText(error);
      window.error(message);
      if (mounted) {
        ScaffoldMessenger.of(
          context,
        ).showSnackBar(SnackBar(content: Text(message)));
      }
    } finally {
      if (mounted) setState(() => _printing = false);
    }
  }

  Widget _table(List<String> headers, List<Map<String, dynamic>> rows) =>
      LayoutBuilder(
        builder: (context, constraints) {
          if (constraints.maxWidth < 900) {
            return Column(
              children: rows.map((row) {
                final values = List<dynamic>.from(row['values'] as List);
                return Padding(
                  padding: const EdgeInsets.only(bottom: 12),
                  child: _panel(
                    Column(
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: [
                        for (var i = 0; i < headers.length; i++)
                          Padding(
                            padding: const EdgeInsets.only(bottom: 12),
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Text(
                                  headers[i],
                                  style: const TextStyle(
                                    color: AppColors.mutedText,
                                    fontSize: 12,
                                  ),
                                ),
                                const SizedBox(height: 4),
                                SelectableText(
                                  i < values.length ? _text(values[i]) : '-',
                                  style: const TextStyle(
                                    fontWeight: FontWeight.w500,
                                    height: 1.5,
                                  ),
                                ),
                              ],
                            ),
                          ),
                      ],
                    ),
                  ),
                );
              }).toList(),
            );
          }
          Widget cell(String text, {bool heading = false}) => Padding(
            padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 15),
            child: SelectableText(
              text,
              style: TextStyle(
                fontSize: 13,
                height: 1.5,
                fontWeight: heading ? FontWeight.w700 : FontWeight.w400,
              ),
            ),
          );
          return _panel(
            Table(
              defaultVerticalAlignment: TableCellVerticalAlignment.middle,
              border: const TableBorder(
                horizontalInside: BorderSide(color: Color(0xFFE4EDF2)),
              ),
              children: [
                TableRow(
                  decoration: const BoxDecoration(color: Color(0xFFF4F8FA)),
                  children: headers.map((h) => cell(h, heading: true)).toList(),
                ),
                for (final row in rows)
                  TableRow(
                    children: [
                      for (var i = 0; i < headers.length; i++)
                        cell(
                          i < (row['values'] as List).length
                              ? _text((row['values'] as List)[i])
                              : '-',
                        ),
                    ],
                  ),
              ],
            ),
          );
        },
      );
  @override
  Widget build(BuildContext context) => LayoutBuilder(
    builder: (context, constraints) {
      final types = List<String>.from(_options?['types'] ?? []);
      final branches = List<Map<String, dynamic>>.from(
        _options?['branches'] ?? [],
      );
      final rows = List<Map<String, dynamic>>.from(_data?['rows'] ?? []);
      final headers = List<String>.from(_data?['headers'] ?? []);
      final metrics = List<Map<String, dynamic>>.from(_data?['metrics'] ?? []);
      final total = _number(_data?['total_count']);
      final generated = DateTime.tryParse(
        _data?['generated_at']?.toString() ?? '',
      )?.toUtc();
      return ColoredBox(
        color: AppColors.background,
        child: ListView(
          padding: EdgeInsets.all(constraints.maxWidth < 600 ? 20 : 32),
          children: [
            Wrap(
              alignment: WrapAlignment.spaceBetween,
              spacing: 16,
              runSpacing: 12,
              crossAxisAlignment: WrapCrossAlignment.center,
              children: [
                const Text(
                  'Reports',
                  style: TextStyle(
                    fontSize: 28,
                    fontWeight: FontWeight.w700,
                    color: AppColors.darkText,
                  ),
                ),
                OutlinedButton.icon(
                  onPressed: _loading || _printing || _data == null
                      ? null
                      : _print,
                  style: OutlinedButton.styleFrom(
                    minimumSize: const Size(0, 44),
                  ),
                  icon: const Icon(Icons.print_outlined),
                  label: Text(_printing ? 'Preparing…' : 'Print report'),
                ),
              ],
            ),
            const SizedBox(height: 10),
            const Text(
              'Clear summaries for the information you are authorised to manage.',
              style: TextStyle(color: AppColors.mutedText, height: 1.5),
            ),
            const SizedBox(height: 24),
            Wrap(
              spacing: 12,
              runSpacing: 12,
              crossAxisAlignment: WrapCrossAlignment.center,
              children: [
                SizedBox(
                  width: 280,
                  child: DropdownButtonFormField<String>(
                    key: ValueKey('report-$_type-${types.join(',')}'),
                    initialValue: types.contains(_type) ? _type : null,
                    isExpanded: true,
                    decoration: _decoration('Report'),
                    items: types
                        .map(
                          (t) => DropdownMenuItem(
                            value: t,
                            child: Text(
                              _reportLabels[t] ?? t,
                              overflow: TextOverflow.ellipsis,
                            ),
                          ),
                        )
                        .toList(),
                    onChanged: _printing || types.isEmpty
                        ? null
                        : (v) => _filter(() => _type = v!),
                  ),
                ),
                SizedBox(
                  width: 220,
                  child: DropdownButtonFormField<String>(
                    key: ValueKey(
                      'branch-$_branch-${branches.map((b) => b['id']).join(',')}',
                    ),
                    initialValue: _branch ?? '',
                    isExpanded: true,
                    decoration: _decoration('Branch'),
                    items: [
                      const DropdownMenuItem(
                        value: '',
                        child: Text(
                          'All authorised branches',
                          overflow: TextOverflow.ellipsis,
                        ),
                      ),
                      for (final b in branches)
                        DropdownMenuItem(
                          value: b['id'] as String,
                          child: Text(
                            b['name'] as String,
                            overflow: TextOverflow.ellipsis,
                          ),
                        ),
                    ],
                    onChanged: _printing || branches.isEmpty
                        ? null
                        : (v) => _filter(() => _branch = v == '' ? null : v),
                  ),
                ),
                OutlinedButton.icon(
                  onPressed: _printing || _type == 'assets' ? null : _pickDates,
                  icon: const Icon(Icons.date_range_outlined),
                  label: Text(
                    _type == 'assets'
                        ? 'Current snapshot'
                        : '${_date(_start)} – ${_date(_end.subtract(const Duration(days: 1)))}',
                  ),
                ),
                TextButton(
                  onPressed: _printing || _type == 'assets'
                      ? null
                      : () {
                          final now = DateTime.now().toUtc();
                          _filter(() {
                            _start = DateTime.utc(now.year, now.month);
                            _end = DateTime.utc(now.year, now.month + 1);
                          });
                        },
                  child: const Text('This month'),
                ),
                TextButton(
                  onPressed: _printing || _type == 'assets'
                      ? null
                      : () {
                          final now = DateTime.now().toUtc();
                          _filter(() {
                            _start = DateTime.utc(now.year);
                            _end = DateTime.utc(now.year + 1);
                          });
                        },
                  child: const Text('This year'),
                ),
              ],
            ),
            const SizedBox(height: 20),
            if (_loading) const LinearProgressIndicator(),
            if (_error != null)
              _panel(
                Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(_error!, style: const TextStyle(color: Colors.red)),
                    TextButton(
                      onPressed: _load,
                      child: const Text('Try again'),
                    ),
                  ],
                ),
              ),
            if (_data != null && _error == null) ...[
              const SizedBox(height: 20),
              Text(
                _text(_data!['title']),
                style: const TextStyle(
                  fontSize: 22,
                  fontWeight: FontWeight.w700,
                  color: AppColors.darkText,
                ),
              ),
              const SizedBox(height: 8),
              Text(
                '${_text(_data!['period'])} · $_scope',
                style: const TextStyle(
                  color: AppColors.primaryBlue,
                  fontWeight: FontWeight.w600,
                ),
              ),
              const SizedBox(height: 12),
              _panel(
                Text(
                  _text(_data!['note']),
                  style: const TextStyle(
                    height: 1.6,
                    color: AppColors.mutedText,
                  ),
                ),
              ),
              const SizedBox(height: 20),
              LayoutBuilder(
                builder: (context, c) {
                  final columns = c.maxWidth >= 1000
                      ? metrics.length
                      : c.maxWidth >= 520
                      ? 2
                      : 1;
                  final width = (c.maxWidth - (columns - 1) * 16) / columns;
                  return Wrap(
                    spacing: 16,
                    runSpacing: 16,
                    children: metrics
                        .map(
                          (metric) => SizedBox(
                            width: width,
                            child: _panel(
                              Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  Text(
                                    _text(metric['label']),
                                    style: const TextStyle(
                                      color: AppColors.mutedText,
                                      fontSize: 13,
                                    ),
                                  ),
                                  const SizedBox(height: 12),
                                  Align(
                                    alignment: Alignment.centerLeft,
                                    child: FittedBox(
                                      fit: BoxFit.scaleDown,
                                      child: Text(
                                        _text(metric['value']),
                                        style: const TextStyle(
                                          fontSize: 26,
                                          fontWeight: FontWeight.w700,
                                          color: AppColors.darkText,
                                        ),
                                      ),
                                    ),
                                  ),
                                ],
                              ),
                            ),
                          ),
                        )
                        .toList(),
                  );
                },
              ),
              const SizedBox(height: 24),
              if (rows.isEmpty)
                _panel(
                  const Padding(
                    padding: EdgeInsets.all(24),
                    child: Text(
                      'No data for the selected report and filters.',
                      textAlign: TextAlign.center,
                    ),
                  ),
                ),
              if (rows.isNotEmpty) _table(headers, rows),
              const SizedBox(height: 18),
              Wrap(
                spacing: 12,
                runSpacing: 8,
                crossAxisAlignment: WrapCrossAlignment.center,
                children: [
                  OutlinedButton.icon(
                    onPressed: _loading || _printing || _page == 0
                        ? null
                        : () {
                            _page--;
                            _load();
                          },
                    icon: const Icon(Icons.chevron_left),
                    label: const Text('Previous'),
                  ),
                  Text(
                    'Page ${_page + 1} · $total summary rows',
                    style: const TextStyle(color: AppColors.mutedText),
                  ),
                  OutlinedButton.icon(
                    onPressed:
                        _loading || _printing || (_page + 1) * 25 >= total
                        ? null
                        : () {
                            _page++;
                            _load();
                          },
                    icon: const Icon(Icons.chevron_right),
                    label: const Text('Next'),
                  ),
                ],
              ),
              const SizedBox(height: 12),
              Text(
                'Generated ${generated == null ? '-' : '${_date(generated)} ${generated.hour.toString().padLeft(2, '0')}:${generated.minute.toString().padLeft(2, '0')}'}. Print includes all matching pages.',
                style: const TextStyle(
                  color: AppColors.mutedText,
                  fontSize: 12,
                  height: 1.5,
                ),
              ),
            ],
          ],
        ),
      );
    },
  );
}
