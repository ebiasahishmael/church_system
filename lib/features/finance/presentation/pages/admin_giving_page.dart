import 'dart:async';

import '../../printing/finance_print_platform.dart';
import '../../printing/finance_print_report.dart';
import '../../printing/finance_print_service.dart';

import 'package:flutter/material.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import '../../../../core/theme/app_colors.dart';

class AdminGivingPage extends StatefulWidget {
  const AdminGivingPage({super.key});

  @override
  State<AdminGivingPage> createState() => _AdminGivingPageState();
}

class _AdminGivingPageState extends State<AdminGivingPage>
    with WidgetsBindingObserver {
  final _searchController = TextEditingController();
  final _horizontalController = ScrollController();
  Timer? _debounce;
  Timer? _refreshTimer;
  Map<String, dynamic>? _data;
  String? _error;
  bool _loading = false;
  bool _printing = false;
  int _request = 0;
  int _page = 0;
  String _search = '';
  String? _branch;
  String? _status;
  String? _category;
  String? _environment;
  String? _method;
  late DateTime _start;
  late DateTime _end;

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
    _refreshTimer?.cancel();
    _refreshTimer = Timer.periodic(const Duration(minutes: 1), (_) {
      if (!_loading && !(_debounce?.isActive ?? false)) _load();
    });
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.resumed) {
      _load();
      _startTimer();
    } else {
      _refreshTimer?.cancel();
    }
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    _refreshTimer?.cancel();
    _debounce?.cancel();
    _searchController.dispose();
    _horizontalController.dispose();
    super.dispose();
  }

  int _number(dynamic value) => int.tryParse(value?.toString() ?? '') ?? 0;

  String _money(dynamic value) {
    final pesewas = _number(value);
    final whole = (pesewas.abs() ~/ 100).toString().replaceAllMapped(
      RegExp(r'(\d)(?=(\d{3})+(?!\d))'),
      (match) => '${match[1]},',
    );
    return 'GH₵${pesewas < 0 ? '-' : ''}$whole.${(pesewas.abs() % 100).toString().padLeft(2, '0')}';
  }

  String _label(dynamic value) {
    final text = value?.toString().trim() ?? '';
    if (text.isEmpty) return 'Not provided';
    return text
        .replaceAll('_', ' ')
        .split(' ')
        .map(
          (word) => word.isEmpty
              ? ''
              : '${word[0].toUpperCase()}${word.substring(1)}',
        )
        .join(' ');
  }

  String _date(DateTime value) => '${value.day}/${value.month}/${value.year}';

  String _timestamp(dynamic value) {
    final date = DateTime.tryParse(value?.toString() ?? '')?.toUtc();
    if (date == null) return 'Not recorded';
    return '${_date(date)} ${date.hour.toString().padLeft(2, '0')}:'
        '${date.minute.toString().padLeft(2, '0')} GMT';
  }

  Future<void> _printReport() async {
    if (_printing || _loading || (_debounce?.isActive ?? false)) return;
    final window = openFinancePrintWindow();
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
    final params = <String, dynamic>{
      'p_start': _start.toIso8601String(),
      'p_end': _end.toIso8601String(),
      'p_branch_id': _branch,
      'p_search': _search,
      'p_status': _status,
      'p_category': _category,
      'p_environment': _environment,
      'p_method': _method,
    };

    final branches = List<Map<String, dynamic>>.from(_data?['branches'] ?? []);
    final branch = branches.where((b) => b['id'] == _branch).firstOrNull;
    final caption =
        '${_start.day}/${_start.month}/${_start.year} – ${_end.subtract(const Duration(days: 1)).day}/${_end.subtract(const Duration(days: 1)).month}/${_end.subtract(const Duration(days: 1)).year} GMT | Branch: ${_branch == null ? 'All authorised branches' : branch?['name'] ?? _branch} | '
        'Status: ${_status ?? 'All'} | Giving type: ${_category ?? 'All'} | Environment: ${_environment ?? 'All'} | Method: ${_method ?? 'All'} | Search: $_search';
    setState(() => _printing = true);
    try {
      final rows = await loadFinancePrintRows(
        function: 'get_management_giving',
        params: params,
        cancelled: () => !mounted || window.isClosed,
      );
      if (!mounted || window.isClosed) return;
      window.render(buildGivingPrintReport(rows, caption));
    } catch (error) {
      window.error(
        'Could not prepare the complete report. Please close this window and try again.',
      );
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('Could not prepare the report. Please try again.'),
        ),
      );
    } finally {
      if (mounted) setState(() => _printing = false);
    }
  }

  Future<void> _load() async {
    final request = ++_request;
    final params = <String, dynamic>{
      'p_start': _start.toIso8601String(),
      'p_end': _end.toIso8601String(),
      'p_search': _search,
      'p_branch_id': _branch,
      'p_status': _status,
      'p_category': _category,
      'p_environment': _environment,
      'p_method': _method,
      'p_page': _page,
    };
    setState(() {
      _loading = true;
      _error = null;
    });
    try {
      final result = await Supabase.instance.client.rpc(
        'get_management_giving',
        params: params,
      );
      if (!mounted || request != _request) return;
      final data = Map<String, dynamic>.from(result as Map);
      final count = _number(data['total_count']);
      if (_page > 0 && _page * 25 >= count) {
        _page = count == 0 ? 0 : (count - 1) ~/ 25;
        _load();
        return;
      }
      setState(() {
        _data = data;
        _loading = false;
      });
    } catch (error) {
      if (!mounted || request != _request) return;
      setState(() {
        _loading = false;
        _error = error is PostgrestException && error.code == '42501'
            ? 'Your account does not have access to these finance records.'
            : 'Could not load finance records. Retrying automatically.';
      });
    }
  }

  void _filter(VoidCallback update) {
    _debounce?.cancel();
    update();
    _search = _searchController.text.trim();
    _page = 0;
    _load();
  }

  Future<void> _pickDates() async {
    final range = await showDateRangePicker(
      context: context,
      firstDate: DateTime(2000),
      lastDate: DateTime(2100),
      initialDateRange: DateTimeRange(
        start: _start,
        end: _end.subtract(const Duration(days: 1)),
      ),
    );
    if (!mounted || range == null) return;
    _filter(() {
      _start = DateTime.utc(
        range.start.year,
        range.start.month,
        range.start.day,
      );
      _end = DateTime.utc(range.end.year, range.end.month, range.end.day + 1);
    });
  }

  Widget _dropdown(
    String label,
    String? value,
    List<String> options,
    ValueChanged<String?> changed, {
    Map<String, String>? labels,
  }) {
    final values = {...options, ?value}.toList();
    return SizedBox(
      width: 200,
      child: DropdownButtonFormField<String>(
        key: ValueKey('$label-$value'),
        initialValue: value ?? '',
        isExpanded: true,
        decoration: InputDecoration(
          labelText: label,
          filled: true,
          fillColor: Colors.white,
          border: OutlineInputBorder(borderRadius: BorderRadius.circular(12)),
        ),
        items: [
          const DropdownMenuItem(value: '', child: Text('All')),
          ...values.map(
            (item) => DropdownMenuItem(
              value: item,
              child: Text(
                labels?[item] ?? _label(item),
                overflow: TextOverflow.ellipsis,
              ),
            ),
          ),
        ],
        onChanged: (next) => _filter(() => changed(next == '' ? null : next)),
      ),
    );
  }

  Widget _metric(String title, String value, Color color) => Container(
    padding: const EdgeInsets.all(20),
    decoration: BoxDecoration(
      color: Colors.white,
      borderRadius: BorderRadius.circular(20),
      border: Border.all(color: const Color(0xFFE4EDF2)),
    ),
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(title, style: const TextStyle(color: AppColors.mutedText)),
        const SizedBox(height: 12),
        Text(
          value,
          style: TextStyle(
            fontSize: 25,
            fontWeight: FontWeight.w700,
            color: color,
          ),
        ),
      ],
    ),
  );

  void _details(Map<String, dynamic> row) {
    final entries = <String, String>{
      'Member': row['member_name'] as String? ?? 'Church member',
      'Phone': row['member_phone'] as String? ?? 'Not provided',
      'Branch': row['branch_name'] as String? ?? 'Not assigned',
      'Giving type': _label(row['category']),
      'Amount': _money(row['amount_pesewas']),
      'Status': _label(row['status']),
      'Environment': _label(row['environment']),
      'Payment method': _label(row['payment_method']),
      'Created': _timestamp(row['created_at']),
      'Confirmed': _timestamp(row['confirmed_at']),
      'Provider reference':
          row['provider_reference'] as String? ?? 'Not provided',
      'Transfer reference':
          row['transfer_reference'] as String? ?? 'Not provided',
      'Transaction ID': row['id'] as String,
    };
    showDialog<void>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        title: const Text('Giving transaction'),
        content: SizedBox(
          width: 520,
          child: SingleChildScrollView(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: entries.entries
                  .map(
                    (entry) => Padding(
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
                  )
                  .toList(),
            ),
          ),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(dialogContext),
            child: const Text('Close'),
          ),
        ],
      ),
    );
  }

  List<String> _options(String key) => List<String>.from(_data?[key] ?? []);

  @override
  Widget build(BuildContext context) {
    final data = _data;
    final rows = List<Map<String, dynamic>>.from(data?['rows'] ?? []);
    final branches = List<Map<String, dynamic>>.from(data?['branches'] ?? []);
    final total = _number(data?['total_count']);
    return ColoredBox(
      color: AppColors.background,
      child: ListView(
        padding: const EdgeInsets.all(24),
        children: [
          Wrap(
            alignment: WrapAlignment.spaceBetween,
            spacing: 16,
            runSpacing: 12,
            children: [
              const Text(
                'Giving & Finance',
                style: TextStyle(
                  fontSize: 28,
                  fontWeight: FontWeight.w700,
                  color: AppColors.darkText,
                ),
              ),
              OutlinedButton.icon(
                onPressed:
                    _printing ||
                        _loading ||
                        _error != null ||
                        _data == null ||
                        (_debounce?.isActive ?? false)
                    ? null
                    : _printReport,
                icon: const Icon(Icons.print_outlined),
                label: Text(_printing ? 'Preparing…' : 'Print'),
              ),
            ],
          ),
          const SizedBox(height: 8),
          const Text(
            'Review giving transactions. Updates automatically every minute.',
            style: TextStyle(color: AppColors.mutedText),
          ),
          const SizedBox(height: 24),
          TextField(
            controller: _searchController,
            maxLength: 100,
            decoration: InputDecoration(
              counterText: '',
              hintText: 'Search member, phone, branch or payment reference',
              prefixIcon: const Icon(Icons.search),
              suffixIcon: IconButton(
                tooltip: 'Clear search',
                icon: const Icon(Icons.close),
                onPressed: () {
                  _searchController.clear();
                  _filter(() {});
                },
              ),
              filled: true,
              fillColor: Colors.white,
              border: OutlineInputBorder(
                borderRadius: BorderRadius.circular(14),
              ),
            ),
            onChanged: (value) {
              _debounce?.cancel();
              _debounce = Timer(const Duration(milliseconds: 350), () {
                if (mounted) _filter(() {});
              });
            },
          ),
          const SizedBox(height: 20),
          Wrap(
            spacing: 12,
            runSpacing: 16,
            crossAxisAlignment: WrapCrossAlignment.center,
            children: [
              OutlinedButton.icon(
                onPressed: _pickDates,
                icon: const Icon(Icons.date_range_outlined),
                label: Text(
                  '${_date(_start)} – ${_date(_end.subtract(const Duration(days: 1)))}',
                ),
              ),
              _dropdown(
                'Branch',
                _branch,
                branches.map((b) => b['id'] as String).toList(),
                (value) => _branch = value,
                labels: {
                  for (final b in branches)
                    b['id'] as String: b['name'] as String,
                },
              ),
              _dropdown(
                'Status',
                _status,
                _options('statuses'),
                (v) => _status = v,
              ),
              _dropdown(
                'Giving type',
                _category,
                _options('categories'),
                (v) => _category = v,
              ),
              _dropdown('Environment', _environment, [
                'live',
                'test',
              ], (v) => _environment = v),
              _dropdown(
                'Payment method',
                _method,
                _options('methods'),
                (v) => _method = v,
              ),
              TextButton(
                onPressed: () {
                  _searchController.clear();
                  _filter(() {
                    final now = DateTime.now().toUtc();
                    _start = DateTime.utc(now.year, now.month);
                    _end = DateTime.utc(now.year, now.month + 1);
                    _branch = null;
                    _status = null;
                    _category = null;
                    _environment = null;
                    _method = null;
                  });
                },
                child: const Text('Reset filters'),
              ),
            ],
          ),
          const SizedBox(height: 12),
          const Text(
            'Date range uses transaction creation dates in Ghana time (GMT). '
            'Totals cover all matching records, not just this page. '
            'Test payments are excluded from the live total.',
            style: TextStyle(
              color: AppColors.mutedText,
              fontSize: 12,
              height: 1.5,
            ),
          ),
          const SizedBox(height: 20),
          if (_loading) const LinearProgressIndicator(),
          if (_error != null)
            Padding(
              padding: const EdgeInsets.symmetric(vertical: 16),
              child: Text(_error!, style: const TextStyle(color: Colors.red)),
            ),
          if (!_loading && _error == null && data == null)
            const Text('No finance data available.'),
          if (data != null) ...[
            if (_error != null || _loading)
              const Padding(
                padding: EdgeInsets.symmetric(vertical: 8),
                child: Text(
                  'Showing the last loaded results.',
                  style: TextStyle(color: AppColors.mutedText),
                ),
              ),
            LayoutBuilder(
              builder: (context, constraints) {
                final columns = constraints.maxWidth >= 1100
                    ? 4
                    : constraints.maxWidth >= 600
                    ? 2
                    : 1;
                final width =
                    (constraints.maxWidth - (columns - 1) * 16) / columns;
                return Wrap(
                  spacing: 16,
                  runSpacing: 16,
                  children: [
                    SizedBox(
                      width: width,
                      child: _metric(
                        'Confirmed live giving',
                        _money(data['live_pesewas']),
                        const Color(0xFF25856A),
                      ),
                    ),
                    SizedBox(
                      width: width,
                      child: _metric(
                        'Confirmed test payments',
                        _money(data['test_pesewas']),
                        const Color(0xFF7665AD),
                      ),
                    ),
                    SizedBox(
                      width: width,
                      child: _metric(
                        'Pending transactions',
                        '${data['pending_count']}',
                        AppColors.primaryBlue,
                      ),
                    ),
                    SizedBox(
                      width: width,
                      child: _metric(
                        'Matching transactions',
                        '$total',
                        AppColors.darkText,
                      ),
                    ),
                  ],
                );
              },
            ),
            const SizedBox(height: 24),
            if (rows.isEmpty)
              const Padding(
                padding: EdgeInsets.all(24),
                child: Text('No transactions match these filters.'),
              )
            else
              LayoutBuilder(
                builder: (context, constraints) {
                  if (constraints.maxWidth < 1100) {
                    return Column(
                      children: rows
                          .map(
                            (row) => Card(
                              margin: const EdgeInsets.only(bottom: 10),
                              child: ListTile(
                                title: Text(
                                  '${row['member_name'] ?? 'Church member'} · ${_money(row['amount_pesewas'])}',
                                ),
                                subtitle: Text(
                                  '${row['branch_name'] ?? 'No branch'} · ${_label(row['category'])}\n'
                                  '${_label(row['status'])} · ${_label(row['environment'])} · ${_timestamp(row['created_at'])}',
                                ),
                                isThreeLine: true,
                                trailing: const Icon(Icons.chevron_right),
                                onTap: () => _details(row),
                              ),
                            ),
                          )
                          .toList(),
                    );
                  }
                  return Material(
                    color: Colors.white,
                    borderRadius: BorderRadius.circular(18),
                    clipBehavior: Clip.antiAlias,
                    child: Scrollbar(
                      controller: _horizontalController,
                      child: SingleChildScrollView(
                        controller: _horizontalController,
                        scrollDirection: Axis.horizontal,
                        child: DataTable(
                          columnSpacing: 20,
                          dataRowMinHeight: 64,
                          dataRowMaxHeight: 80,
                          columns: const [
                            DataColumn(label: Text('Member / branch')),
                            DataColumn(label: Text('Created (GMT)')),
                            DataColumn(label: Text('Giving type')),
                            DataColumn(label: Text('Amount'), numeric: true),
                            DataColumn(label: Text('Status')),
                            DataColumn(label: Text('Environment')),
                            DataColumn(label: Text('Details')),
                          ],
                          rows: rows
                              .map(
                                (row) => DataRow(
                                  cells: [
                                    DataCell(
                                      SizedBox(
                                        width: 190,
                                        child: Column(
                                          mainAxisAlignment:
                                              MainAxisAlignment.center,
                                          crossAxisAlignment:
                                              CrossAxisAlignment.start,
                                          children: [
                                            Text(
                                              row['member_name'] as String? ??
                                                  'Church member',
                                              maxLines: 1,
                                              overflow: TextOverflow.ellipsis,
                                            ),
                                            Text(
                                              row['branch_name'] as String? ??
                                                  'No branch',
                                              maxLines: 1,
                                              overflow: TextOverflow.ellipsis,
                                              style: const TextStyle(
                                                color: AppColors.mutedText,
                                                fontSize: 12,
                                              ),
                                            ),
                                          ],
                                        ),
                                      ),
                                    ),
                                    DataCell(
                                      Text(_timestamp(row['created_at'])),
                                    ),
                                    DataCell(Text(_label(row['category']))),
                                    DataCell(
                                      Text(_money(row['amount_pesewas'])),
                                    ),
                                    DataCell(Text(_label(row['status']))),
                                    DataCell(Text(_label(row['environment']))),
                                    DataCell(
                                      IconButton(
                                        tooltip: 'View transaction',
                                        onPressed: () => _details(row),
                                        icon: const Icon(Icons.chevron_right),
                                      ),
                                    ),
                                  ],
                                ),
                              )
                              .toList(),
                        ),
                      ),
                    ),
                  );
                },
              ),
            const SizedBox(height: 16),
            Wrap(
              spacing: 12,
              runSpacing: 8,
              crossAxisAlignment: WrapCrossAlignment.center,
              children: [
                OutlinedButton(
                  onPressed: _loading || _page == 0
                      ? null
                      : () {
                          _page--;
                          _load();
                        },
                  child: const Text('Previous'),
                ),
                Text('Page ${_page + 1} · $total transactions'),
                OutlinedButton(
                  onPressed: _loading || (_page + 1) * 25 >= total
                      ? null
                      : () {
                          _page++;
                          _load();
                        },
                  child: const Text('Next'),
                ),
              ],
            ),
          ],
          const SizedBox(height: 24),
        ],
      ),
    );
  }
}
