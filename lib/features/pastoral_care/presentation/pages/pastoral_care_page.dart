import 'dart:async';
import 'package:flutter/material.dart';
import '../../../../core/theme/app_colors.dart';
import '../../data/pastoral_service.dart';
import 'pastoral_ui.dart';
import 'pastoral_case_dialog.dart';

class PastoralCarePage extends StatefulWidget {
  const PastoralCarePage({super.key});
  @override
  State<PastoralCarePage> createState() => _PastoralCarePageState();
}

class _PastoralCarePageState extends State<PastoralCarePage>
    with WidgetsBindingObserver {
  final _search = TextEditingController();
  Timer? _timer, _debounce;
  Map<String, dynamic>? _data, _options;
  String? _error, _branch, _type, _status;
  bool _loading = true, _dialogOpen = false, _mine = false, _overdue = false;
  int _page = 0, _request = 0;
  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    _load();
    _startTimer();
  }

  void _startTimer() {
    _timer?.cancel();
    _timer = Timer.periodic(const Duration(minutes: 1), (_) {
      if (!_loading && !_dialogOpen && !(_debounce?.isActive ?? false)) _load();
    });
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.resumed) {
      if (!_dialogOpen) _load();
      _startTimer();
    } else {
      _timer?.cancel();
    }
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    _timer?.cancel();
    _debounce?.cancel();
    _search.dispose();
    super.dispose();
  }

  Future<void> _load() async {
    final request = ++_request;
    setState(() {
      _loading = true;
      _error = null;
    });
    try {
      final options = await PastoralService.options();
      if (!mounted || request != _request) return;
      final branches = List<Map<String, dynamic>>.from(
        options['branches'] as List,
      );
      if (_branch != null && !branches.any((b) => b['id'] == _branch)) {
        _branch = null;
      }
      final data = await PastoralService.load(
        search: _search.text.trim(),
        branch: _branch,
        type: _type,
        status: _status,
        mine: _mine,
        overdue: _overdue,
        page: _page,
      );
      if (!mounted || request != _request) return;
      final total = careNumber(data['total_count']);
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
          _error = careError(error);
          _loading = false;
          _data = null;
          _options = null;
        });
      }
    }
  }

  void _filter(VoidCallback update) {
    _debounce?.cancel();
    update();
    _page = 0;
    _load();
  }

  Future<void> _edit([Map<String, dynamic>? row]) async {
    final options = _options;
    if (options == null) return;
    _debounce?.cancel();
    _dialogOpen = true;
    final saved = await showDialog<bool>(
      context: context,
      barrierDismissible: false,
      builder: (_) => PastoralCaseDialog(
        options: options,
        record: row,
        initialBranch: _branch,
      ),
    );
    if (!mounted) return;
    _dialogOpen = false;
    if (saved == true) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Pastoral care record saved.')),
      );
      _load();
    }
  }

  Future<void> _details(Map<String, dynamic> row) async {
    _dialogOpen = true;
    final edit = await showDialog<bool>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        title: Text(careText(row['title'])),
        content: SizedBox(
          width: 650,
          child: SingleChildScrollView(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              mainAxisSize: MainAxisSize.min,
              children: [
                Wrap(
                  spacing: 8,
                  runSpacing: 8,
                  children: [
                    careBadge(
                      careTypes[row['case_type']] ?? 'Care record',
                      AppColors.primaryBlue,
                    ),
                    careBadge(
                      careStatuses[row['status']] ?? 'Open',
                      careStatusColor(row['status'] as String?),
                    ),
                    if (row['priority'] == 'urgent')
                      careBadge('Urgent', Colors.red),
                    if (row['overdue'] == true)
                      careBadge('Overdue', Colors.orange.shade800),
                  ],
                ),
                const SizedBox(height: 20),
                for (final entry in <String, String>{
                  'Person': careText(row['contact_name']),
                  'Phone': careText(row['contact_phone']),
                  'Branch': careText(row['branch_name']),
                  'Assigned to': careText(row['assigned_name'], 'Unassigned'),
                  'Due date (GMT)': careDate(row['due_date']),
                  'Created': careDate(row['created_at']),
                  'Last updated': careDate(row['updated_at']),
                }.entries)
                  Padding(
                    padding: const EdgeInsets.only(bottom: 14),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          entry.key,
                          style: const TextStyle(
                            color: AppColors.mutedText,
                            fontSize: 12,
                          ),
                        ),
                        const SizedBox(height: 4),
                        SelectableText(entry.value),
                      ],
                    ),
                  ),
                const Divider(),
                const SizedBox(height: 12),
                const Text(
                  'Care notes / visit outcome',
                  style: TextStyle(fontWeight: FontWeight.w700),
                ),
                const SizedBox(height: 8),
                SelectableText(
                  careText(row['notes'], 'No notes added.'),
                  style: const TextStyle(height: 1.6),
                ),
              ],
            ),
          ),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(dialogContext, false),
            child: const Text('Close'),
          ),
          FilledButton.icon(
            onPressed: () => Navigator.pop(dialogContext, true),
            icon: const Icon(Icons.edit_outlined),
            label: const Text('Edit record'),
          ),
        ],
      ),
    );
    if (!mounted) return;
    _dialogOpen = false;
    if (edit == true) await _edit(row);
  }

  Widget _select(
    String label,
    String? value,
    Map<String, String> choices,
    ValueChanged<String?> change,
  ) => SizedBox(
    width: 205,
    child: DropdownButtonFormField<String>(
      key: ValueKey('$label-$value-${choices.keys.join(',')}'),
      initialValue: value ?? '',
      isExpanded: true,
      decoration: careDecoration(label),
      items: [
        const DropdownMenuItem(value: '', child: Text('All')),
        for (final e in choices.entries)
          DropdownMenuItem(
            value: e.key,
            child: Text(e.value, overflow: TextOverflow.ellipsis),
          ),
      ],
      onChanged: (v) => _filter(() => change(v == '' ? null : v)),
    ),
  );
  Widget _metric(String label, int count, Color color) => carePanel(
    Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          label,
          style: const TextStyle(color: AppColors.mutedText, fontSize: 13),
        ),
        const SizedBox(height: 12),
        Text(
          '$count',
          style: TextStyle(
            fontSize: 28,
            fontWeight: FontWeight.w700,
            color: color,
          ),
        ),
      ],
    ),
  );
  Widget _records(List<Map<String, dynamic>> rows) => LayoutBuilder(
    builder: (context, constraints) {
      if (constraints.maxWidth < 1000) {
        return Column(
          children: rows
              .map(
                (row) => Padding(
                  padding: const EdgeInsets.only(bottom: 12),
                  child: carePanel(
                    Column(
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: [
                        Wrap(
                          spacing: 8,
                          runSpacing: 8,
                          children: [
                            careBadge(
                              careTypes[row['case_type']] ?? 'Care record',
                              AppColors.primaryBlue,
                            ),
                            careBadge(
                              careStatuses[row['status']] ?? 'Open',
                              careStatusColor(row['status'] as String?),
                            ),
                            if (row['priority'] == 'urgent')
                              careBadge('Urgent', Colors.red),
                            if (row['overdue'] == true)
                              careBadge('Overdue', Colors.orange.shade800),
                          ],
                        ),
                        const SizedBox(height: 14),
                        Text(
                          careText(row['title']),
                          style: const TextStyle(
                            fontSize: 18,
                            fontWeight: FontWeight.w700,
                          ),
                        ),
                        const SizedBox(height: 8),
                        Text(
                          '${careText(row['contact_name'])} · ${careText(row['contact_phone'])}\n${careText(row['branch_name'])}\nAssigned: ${careText(row['assigned_name'], 'Unassigned')}\nDue: ${careDate(row['due_date'])}',
                          style: const TextStyle(
                            height: 1.6,
                            color: AppColors.mutedText,
                          ),
                        ),
                        Align(
                          alignment: Alignment.centerRight,
                          child: TextButton.icon(
                            onPressed: _loading ? null : () => _details(row),
                            icon: const Icon(Icons.chevron_right),
                            label: const Text('View record'),
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
              )
              .toList(),
        );
      }
      Widget cell(String text, {bool bold = false}) => Padding(
        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 18),
        child: Text(
          text,
          style: TextStyle(
            fontSize: 13,
            height: 1.5,
            fontWeight: bold ? FontWeight.w700 : FontWeight.w400,
          ),
        ),
      );
      return carePanel(
        Table(
          defaultVerticalAlignment: TableCellVerticalAlignment.middle,
          columnWidths: const {
            0: FlexColumnWidth(2.2),
            1: FlexColumnWidth(1.5),
            2: FlexColumnWidth(1.3),
            3: FlexColumnWidth(1.3),
            4: FlexColumnWidth(1),
            5: FixedColumnWidth(80),
          },
          border: const TableBorder(
            horizontalInside: BorderSide(color: Color(0xFFE4EDF2)),
          ),
          children: [
            TableRow(
              decoration: const BoxDecoration(color: Color(0xFFF4F8FA)),
              children: [
                'Record / type',
                'Person / branch',
                'Assigned to',
                'Due date',
                'Status',
                '',
              ].map((t) => cell(t, bold: true)).toList(),
            ),
            for (final row in rows)
              TableRow(
                children: [
                  cell(
                    '${careText(row['title'])}\n${careTypes[row['case_type']]}${row['priority'] == 'urgent' ? ' · URGENT' : ''}',
                    bold: true,
                  ),
                  cell(
                    '${careText(row['contact_name'])}\n${careText(row['branch_name'])}',
                  ),
                  cell(careText(row['assigned_name'], 'Unassigned')),
                  cell(
                    '${careDate(row['due_date'])}${row['overdue'] == true ? '\nOVERDUE' : ''}',
                  ),
                  cell(careStatuses[row['status']] ?? 'Open'),
                  IconButton(
                    tooltip: 'View care record',
                    onPressed: _loading ? null : () => _details(row),
                    icon: const Icon(
                      Icons.chevron_right,
                      color: AppColors.primaryBlue,
                    ),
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
      final rows = List<Map<String, dynamic>>.from(_data?['rows'] ?? []);
      final total = careNumber(_data?['total_count']);
      final branches = List<Map<String, dynamic>>.from(
        _options?['branches'] ?? [],
      );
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
                  'Pastoral Care',
                  style: TextStyle(
                    color: AppColors.darkText,
                    fontSize: 28,
                    fontWeight: FontWeight.w700,
                  ),
                ),
                FilledButton.icon(
                  onPressed: _loading || branches.isEmpty
                      ? null
                      : () => _edit(),
                  icon: const Icon(Icons.add),
                  label: const Text('New care record'),
                ),
              ],
            ),
            const SizedBox(height: 10),
            const Text(
              'Prayer requests, visits and follow-ups. Private to authorised pastoral staff.',
              style: TextStyle(color: AppColors.mutedText, height: 1.5),
            ),
            const SizedBox(height: 24),
            TextField(
              controller: _search,
              maxLength: 100,
              decoration:
                  careDecoration(
                    'Search title, person, phone, branch or assigned pastor',
                  ).copyWith(
                    prefixIcon: const Icon(Icons.search),
                    counterText: '',
                    suffixIcon: IconButton(
                      tooltip: 'Clear search',
                      onPressed: () {
                        _search.clear();
                        _filter(() {});
                      },
                      icon: const Icon(Icons.close),
                    ),
                  ),
              onChanged: (_) {
                _debounce?.cancel();
                _debounce = Timer(const Duration(milliseconds: 350), () {
                  if (mounted) _filter(() {});
                });
              },
              onSubmitted: (_) => _filter(() {}),
            ),
            const SizedBox(height: 16),
            Wrap(
              spacing: 12,
              runSpacing: 12,
              crossAxisAlignment: WrapCrossAlignment.center,
              children: [
                _select('Branch', _branch, {
                  for (final b in branches)
                    b['id'] as String: b['name'] as String,
                }, (v) => _branch = v),
                _select('Care type', _type, careTypes, (v) => _type = v),
                _select('Status', _status, careStatuses, (v) => _status = v),
                FilterChip(
                  label: const Text('Assigned to me'),
                  selected: _mine,
                  onSelected: (v) => _filter(() => _mine = v),
                ),
                FilterChip(
                  label: const Text('Overdue only'),
                  selected: _overdue,
                  onSelected: (v) => _filter(() => _overdue = v),
                ),
                TextButton(
                  onPressed: () {
                    _search.clear();
                    _filter(() {
                      _branch = null;
                      _type = null;
                      _status = null;
                      _mine = false;
                      _overdue = false;
                    });
                  },
                  child: const Text('Reset filters'),
                ),
              ],
            ),
            const SizedBox(height: 12),
            const Text(
              'Due dates use Ghana time (GMT). Updates automatically every minute. Counts follow the selected filters.',
              style: TextStyle(fontSize: 12, color: AppColors.mutedText),
            ),
            const SizedBox(height: 20),
            if (_loading) const LinearProgressIndicator(),
            if (_error != null)
              carePanel(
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
              const SizedBox(height: 16),
              LayoutBuilder(
                builder: (context, c) {
                  final columns = c.maxWidth >= 900
                      ? 4
                      : c.maxWidth >= 520
                      ? 2
                      : 1;
                  final width = (c.maxWidth - (columns - 1) * 16) / columns;
                  return Wrap(
                    spacing: 16,
                    runSpacing: 16,
                    children: [
                      SizedBox(
                        width: width,
                        child: _metric(
                          'Matching records',
                          total,
                          AppColors.darkText,
                        ),
                      ),
                      SizedBox(
                        width: width,
                        child: _metric(
                          'Active care',
                          careNumber(_data!['active_count']),
                          AppColors.primaryBlue,
                        ),
                      ),
                      SizedBox(
                        width: width,
                        child: _metric(
                          'Overdue',
                          careNumber(_data!['overdue_count']),
                          Colors.orange.shade800,
                        ),
                      ),
                      SizedBox(
                        width: width,
                        child: _metric(
                          'Completed',
                          careNumber(_data!['completed_count']),
                          const Color(0xFF25856A),
                        ),
                      ),
                    ],
                  );
                },
              ),
              const SizedBox(height: 24),
              if (rows.isEmpty && !_loading)
                carePanel(
                  const Padding(
                    padding: EdgeInsets.all(28),
                    child: Text(
                      'No pastoral care records match these filters.',
                      textAlign: TextAlign.center,
                    ),
                  ),
                ),
              if (rows.isNotEmpty) _records(rows),
              const SizedBox(height: 18),
              Wrap(
                spacing: 12,
                runSpacing: 8,
                crossAxisAlignment: WrapCrossAlignment.center,
                children: [
                  OutlinedButton.icon(
                    onPressed: _loading || _page == 0
                        ? null
                        : () {
                            _page--;
                            _load();
                          },
                    icon: const Icon(Icons.chevron_left),
                    label: const Text('Previous'),
                  ),
                  Text(
                    'Page ${_page + 1} · $total records',
                    style: const TextStyle(color: AppColors.mutedText),
                  ),
                  OutlinedButton.icon(
                    onPressed: _loading || (_page + 1) * 25 >= total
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
            ],
          ],
        ),
      );
    },
  );
}
