import 'dart:async';

import '../../printing/finance_print_platform.dart';
import '../../printing/finance_print_report.dart';
import '../../printing/finance_print_service.dart';

import 'package:flutter/material.dart';
import 'package:supabase_flutter/supabase_flutter.dart';
import 'package:url_launcher/url_launcher.dart';

import '../../../../core/services/finance_ledger_service.dart';
import '../../../../core/services/r2_media_service.dart';
import '../../../../core/theme/app_colors.dart';
import '../../../../core/utils/finance_format.dart';
import 'finance_charts.dart';
import 'finance_entry_dialog.dart';
import 'finance_void_dialog.dart';

class FinanceLedgerPage extends StatefulWidget {
  const FinanceLedgerPage({super.key});
  @override
  State<FinanceLedgerPage> createState() => _FinanceLedgerPageState();
}

class _FinanceLedgerPageState extends State<FinanceLedgerPage>
    with WidgetsBindingObserver, SingleTickerProviderStateMixin {
  late final TabController _ledgerTabs;
  final _searchController = TextEditingController();
  Timer? _timer;
  Timer? _debounce;
  int _request = 0;
  int _page = 0;
  bool _loading = false;
  bool _printing = false;
  bool _dialogOpen = false;
  bool _showVoided = false;
  String? _error;
  String? _branch;
  String? _type;
  String? _category;
  Map<String, dynamic>? _data;
  late DateTime _start;
  late DateTime _end;

  @override
  void initState() {
    super.initState();
    _ledgerTabs = TabController(length: 2, vsync: this);
    WidgetsBinding.instance.addObserver(this);
    final now = DateTime.now().toUtc();
    _start = DateTime.utc(now.year);
    _end = DateTime.utc(now.year + 1);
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
    _ledgerTabs.dispose();
    _searchController.dispose();
    super.dispose();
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
      'p_start': FinanceLedgerService.dateKey(_start),
      'p_end': FinanceLedgerService.dateKey(_end),
      'p_branch_id': _branch,
      'p_search': _searchController.text.trim(),
      'p_type': _type,
      'p_category': _category,
      'p_show_voided': _showVoided,
    };
    final voided = _showVoided;
    final branches = List<Map<String, dynamic>>.from(_data?['branches'] ?? []);
    final branch = branches.where((b) => b['id'] == _branch).firstOrNull;
    final caption =
        '${_start.day}/${_start.month}/${_start.year} – ${_end.subtract(const Duration(days: 1)).day}/${_end.subtract(const Duration(days: 1)).month}/${_end.subtract(const Duration(days: 1)).year} GMT | Branch: ${_branch == null ? 'All authorised branches' : branch?['name'] ?? _branch} | '
        'Type: ${_type ?? 'All'} | Category: ${_category ?? 'All'} | Search: ${_searchController.text.trim()}';
    setState(() => _printing = true);
    try {
      final rows = await loadFinancePrintRows(
        function: 'get_finance_ledger',
        params: params,
        cancelled: () => !mounted || window.isClosed,
      );
      if (!mounted || window.isClosed) return;
      window.render(buildLedgerPrintReport(rows, caption, voided: voided));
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
    setState(() => _loading = true);
    try {
      final data = await FinanceLedgerService.load(
        start: _start,
        end: _end,
        branchId: _branch,
        search: _searchController.text.trim(),
        type: _type,
        category: _category,
        showVoided: _showVoided,
        page: _page,
      );
      if (!mounted || request != _request) return;
      final count = financeNumber(data['total_count']);
      if (_page > 0 && _page * 25 >= count) {
        _page = count == 0 ? 0 : (count - 1) ~/ 25;
        _load();
        return;
      }
      setState(() {
        _data = data;
        _error = null;
        _loading = false;
      });
    } catch (error) {
      if (!mounted || request != _request) return;
      setState(() {
        _loading = false;
        _error = error is PostgrestException
            ? error.message
            : 'Could not load the ledger. Retrying automatically.';
      });
    }
  }

  void _filter(VoidCallback change) {
    _debounce?.cancel();
    change();
    _page = 0;
    _load();
  }

  List<Map<String, dynamic>> _rows(String key) =>
      List<Map<String, dynamic>>.from(_data?[key] ?? []);

  Future<void> _add() async {
    _dialogOpen = true;
    final saved = await showDialog<bool>(
      context: context,
      barrierDismissible: false,
      builder: (_) => FinanceEntryDialog(
        branches: _rows('branches'),
        initialBranch: _branch,
      ),
    );
    _dialogOpen = false;
    if (!mounted || saved != true) return;
    _page = 0;
    _load();
    ScaffoldMessenger.of(
      context,
    ).showSnackBar(const SnackBar(content: Text('Finance entry saved.')));
  }

  Future<void> _edit(Map<String, dynamic> row) async {
    _dialogOpen = true;
    final saved = await showDialog<bool>(
      context: context,
      barrierDismissible: false,
      builder: (_) =>
          FinanceEntryDialog(branches: _rows('branches'), entry: row),
    );
    _dialogOpen = false;
    if (!mounted || saved != true) return;
    _load();
    ScaffoldMessenger.of(
      context,
    ).showSnackBar(const SnackBar(content: Text('Ledger entry updated.')));
  }

  Future<void> _restore(Map<String, dynamic> row) async {
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        title: const Text('Restore ledger entry?'),
        content: const Text(
          'This entry will return to the active ledger and be included in totals again.',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(dialogContext, false),
            child: const Text('Cancel'),
          ),
          TextButton(
            onPressed: () => Navigator.pop(dialogContext, true),
            child: const Text('Restore'),
          ),
        ],
      ),
    );
    if (confirmed != true || !mounted) return;
    try {
      await FinanceLedgerService.restore(row['id'] as String);
      if (!mounted) return;
      _load();
    } on PostgrestException catch (error) {
      if (!mounted) return;
      ScaffoldMessenger.of(
        context,
      ).showSnackBar(SnackBar(content: Text(error.message)));
    } catch (_) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Could not restore this entry.')),
      );
    }
  }

  bool _canRestore(Map<String, dynamic> row) {
    final date = DateTime.tryParse(row['voided_at']?.toString() ?? '');
    return date != null &&
        DateTime.now().toUtc().isBefore(date.add(const Duration(days: 30)));
  }

  Future<void> _dates() async {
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

  Future<void> _receipt(String path) async {
    _dialogOpen = true;
    try {
      final url = await R2MediaService.resolveImagePath(path);
      if (!mounted) return;
      final pdf = Uri.parse(url).path.toLowerCase().endsWith('.pdf');
      await showDialog<void>(
        context: context,
        builder: (dialogContext) => AlertDialog(
          title: const Text('Receipt'),
          content: SizedBox(
            width: 640,
            child: pdf
                ? const Text(
                    'Download this PDF to view the receipt. The download link expires shortly.',
                  )
                : Image.network(
                    url,
                    height: 420,
                    fit: BoxFit.contain,
                    errorBuilder: (_, error, stack) => const Text(
                      'Could not load the receipt. Close and reopen to retry.',
                    ),
                  ),
          ),
          actions: [
            if (pdf)
              TextButton(
                onPressed: () async {
                  final opened = await launchUrl(
                    Uri.parse(url),
                    mode: LaunchMode.externalApplication,
                    webOnlyWindowName: '_blank',
                  );
                  if (!opened && dialogContext.mounted) {
                    ScaffoldMessenger.of(dialogContext).showSnackBar(
                      const SnackBar(
                        content: Text(
                          'Could not open the PDF. Please allow the download and try again.',
                        ),
                      ),
                    );
                  }
                },
                child: const Text('Download PDF'),
              ),
            TextButton(
              onPressed: () => Navigator.pop(dialogContext),
              child: const Text('Close'),
            ),
          ],
        ),
      );
    } catch (_) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            content: Text('Could not load the receipt. Please try again.'),
          ),
        );
      }
    } finally {
      _dialogOpen = false;
    }
  }

  Future<void> _void(Map<String, dynamic> row) async {
    _dialogOpen = true;
    final reason = await showDialog<String>(
      context: context,
      builder: (_) => const FinanceVoidDialog(),
    );
    if (!mounted) {
      _dialogOpen = false;
      return;
    }
    if (reason == null) {
      _dialogOpen = false;
      return;
    }
    try {
      await FinanceLedgerService.voidEntry(row['id'] as String, reason);
      if (!mounted) return;
      _load();
    } on PostgrestException catch (error) {
      if (mounted) {
        ScaffoldMessenger.of(
          context,
        ).showSnackBar(SnackBar(content: Text(error.message)));
      }
    } catch (_) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('Could not void the entry.')),
        );
      }
    } finally {
      _dialogOpen = false;
    }
  }

  Future<void> _details(Map<String, dynamic> row) async {
    _dialogOpen = true;
    final action = await showDialog<String>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        title: Text(
          row['source'] == 'giving'
              ? 'Automatic giving income'
              : 'Finance entry',
        ),
        content: SizedBox(
          width: 520,
          child: SingleChildScrollView(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  financeMoney(row['amount_pesewas']),
                  style: const TextStyle(
                    fontSize: 24,
                    fontWeight: FontWeight.w700,
                  ),
                ),
                const SizedBox(height: 16),
                ...<String, String>{
                  'Date': financeDate(row['entry_date']),
                  'Branch': row['branch_name'] as String? ?? 'Not assigned',
                  'Type': row['entry_type'] as String,
                  'Category': row['category'] as String,
                  'Description': row['description'] as String,
                  'Payment method': row['payment_method'] as String,
                  'Recorded by':
                      row['recorded_by'] as String? ?? 'Not recorded',
                  if (row['voided_at'] != null)
                    'Voided': '${row['voided_at']} · ${row['void_reason']}',
                  'Record ID': row['id'] as String,
                }.entries.map(
                  (entry) => Padding(
                    padding: const EdgeInsets.only(bottom: 12),
                    child: Text('${entry.key}: ${entry.value}'),
                  ),
                ),
                if (row['voided_at'] != null)
                  Text(
                    'Eligible for permanent deletion on ${financeDate(DateTime.parse(row['voided_at'] as String).add(const Duration(days: 30)))}.',
                  ),
                if (row['source'] == 'giving')
                  const Text(
                    'Read-only: this income comes from a confirmed live payment.',
                  ),
              ],
            ),
          ),
        ),
        actions: [
          if (row['receipt_path'] != null)
            TextButton(
              onPressed: () {
                Navigator.pop(dialogContext, 'receipt');
              },
              child: const Text('View receipt'),
            ),
          if (row['source'] == 'manual' && row['voided_at'] == null)
            TextButton(
              onPressed: () => Navigator.pop(dialogContext, 'edit'),
              child: const Text('Edit entry'),
            ),
          if (row['voided_at'] != null && _canRestore(row))
            TextButton(
              onPressed: () => Navigator.pop(dialogContext, 'restore'),
              child: const Text('Restore entry'),
            ),
          if (row['source'] == 'manual' && row['voided_at'] == null)
            TextButton(
              onPressed: () {
                Navigator.pop(dialogContext, 'void');
              },
              child: const Text(
                'Void entry',
                style: TextStyle(color: Colors.red),
              ),
            ),
          TextButton(
            onPressed: () => Navigator.pop(dialogContext),
            child: const Text('Close'),
          ),
        ],
      ),
    );
    _dialogOpen = false;
    if (!mounted) return;
    if (action == 'receipt') await _receipt(row['receipt_path'] as String);
    if (action == 'void') await _void(row);
    if (action == 'edit') await _edit(row);
    if (action == 'restore') await _restore(row);
  }

  Widget _select(
    String label,
    String? value,
    Map<String, String> options,
    ValueChanged<String?> update,
  ) {
    return SizedBox(
      width: 210,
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
          ...options.entries.map(
            (e) => DropdownMenuItem(
              value: e.key,
              child: Text(e.value, overflow: TextOverflow.ellipsis),
            ),
          ),
          if (value != null && !options.containsKey(value))
            DropdownMenuItem(value: value, child: Text(value)),
        ],
        onChanged: (v) => _filter(() => update(v == '' ? null : v)),
      ),
    );
  }

  Widget _metric(String title, String value) => Container(
    padding: const EdgeInsets.all(20),
    decoration: BoxDecoration(
      color: Colors.white,
      borderRadius: BorderRadius.circular(18),
      border: Border.all(color: const Color(0xFFE4EDF2)),
    ),
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(title),
        const SizedBox(height: 10),
        Text(
          value,
          style: const TextStyle(fontSize: 24, fontWeight: FontWeight.w700),
        ),
      ],
    ),
  );

  @override
  Widget build(BuildContext context) {
    final data = _data;
    final rows = _rows('rows');
    final branches = _rows('branches');
    final total = financeNumber(data?['total_count']);
    final income = financeNumber(data?['income_pesewas']);
    final expense = financeNumber(data?['expense_pesewas']);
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
                'Income & expenses',
                style: TextStyle(fontSize: 28, fontWeight: FontWeight.w700),
              ),
              Wrap(
                spacing: 12,
                runSpacing: 12,
                children: [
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
                  FilledButton.icon(
                    onPressed: branches.isEmpty ? null : _add,
                    icon: const Icon(Icons.add),
                    label: const Text('Add entry'),
                  ),
                ],
              ),
            ],
          ),
          const SizedBox(height: 10),
          const Text(
            'Confirmed live giving is added automatically. Enter only other income and expenses. '
            'Giving uses its confirmation date; manual entries use the entered date. '
            'Dates use Ghana time (GMT). Updates automatically every minute.',
            style: TextStyle(color: AppColors.mutedText, height: 1.5),
          ),
          const SizedBox(height: 16),
          TabBar(
            controller: _ledgerTabs,
            onTap: (index) => _filter(() => _showVoided = index == 1),
            tabs: const [
              Tab(text: 'Active ledger'),
              Tab(text: 'Voided entries (30 days)'),
            ],
          ),
          if (_showVoided)
            const Padding(
              padding: EdgeInsets.only(top: 12),
              child: Text(
                'Voided entries are excluded from totals. Restore them within 30 days. '
                'After 30 days, the scheduled job permanently deletes them and their edit history. '
                'The date filter below uses the date they were voided.',
              ),
            ),
          const SizedBox(height: 20),
          TextField(
            controller: _searchController,
            maxLength: 100,
            decoration: const InputDecoration(
              labelText: 'Search description, category, member or branch',
              counterText: '',
              prefixIcon: Icon(Icons.search),
            ),
            onChanged: (_) {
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
                onPressed: _dates,
                icon: const Icon(Icons.date_range),
                label: Text(
                  '${financeDate(_start)} – ${financeDate(_end.subtract(const Duration(days: 1)))}',
                ),
              ),
              _select('Branch', _branch, {
                for (final b in branches)
                  b['id'] as String: b['name'] as String,
              }, (v) => _branch = v),
              _select('Entry type', _type, {
                'income': 'Income',
                'expense': 'Expense',
              }, (v) => _type = v),
              _select('Category', _category, {
                for (final v in List<String>.from(
                  data?['category_options'] ?? [],
                ))
                  v: v,
              }, (v) => _category = v),
              TextButton(
                onPressed: () {
                  _searchController.clear();
                  _filter(() {
                    final now = DateTime.now().toUtc();
                    _start = DateTime.utc(now.year);
                    _end = DateTime.utc(now.year + 1);
                    _branch = null;
                    _type = null;
                    _category = null;
                    _showVoided = false;
                    _ledgerTabs.index = 0;
                  });
                },
                child: const Text('Reset filters'),
              ),
            ],
          ),
          const SizedBox(height: 20),
          if (_loading) const LinearProgressIndicator(),
          if (_error != null)
            Padding(
              padding: const EdgeInsets.symmetric(vertical: 12),
              child: Text(_error!, style: const TextStyle(color: Colors.red)),
            ),
          if (data != null) ...[
            if (_loading || _error != null)
              const Padding(
                padding: EdgeInsets.symmetric(vertical: 8),
                child: Text('Showing the last loaded results.'),
              ),
            if (!_showVoided) ...[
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
                        child: _metric('Total income', financeMoney(income)),
                      ),
                      SizedBox(
                        width: width,
                        child: _metric(
                          'Giving income',
                          financeMoney(data['giving_pesewas']),
                        ),
                      ),
                      SizedBox(
                        width: width,
                        child: _metric('Total expenses', financeMoney(expense)),
                      ),
                      SizedBox(
                        width: width,
                        child: _metric(
                          'Net income for this period',
                          financeMoney(income - expense),
                        ),
                      ),
                    ],
                  );
                },
              ),
              const SizedBox(height: 10),
              const Text(
                'Totals and charts follow the selected filters. Voided entries are excluded. '
                'Net income is not your bank balance.',
                style: TextStyle(fontSize: 12, color: AppColors.mutedText),
              ),
              const SizedBox(height: 24),
              FinanceCharts(
                months: _rows('months'),
                categories: _rows('categories'),
              ),
              const SizedBox(height: 24),
            ],
            Text(
              _showVoided ? 'Voided entries' : 'Ledger entries',
              style: TextStyle(fontSize: 20, fontWeight: FontWeight.w700),
            ),
            const SizedBox(height: 12),
            if (rows.isEmpty)
              const Padding(
                padding: EdgeInsets.all(24),
                child: Text('No entries match these filters.'),
              ),
            ...rows.map(
              (row) => Card(
                margin: const EdgeInsets.only(bottom: 10),
                child: ListTile(
                  leading: Icon(
                    row['entry_type'] == 'income'
                        ? Icons.south_west
                        : Icons.north_east,
                    color: row['voided_at'] != null
                        ? Colors.grey
                        : row['entry_type'] == 'income'
                        ? FinanceCharts.incomeColor
                        : FinanceCharts.expenseColor,
                  ),
                  title: Text(
                    '${row['category']} · ${financeMoney(row['amount_pesewas'])}'
                    '${row['voided_at'] != null ? ' · VOIDED' : ''}',
                  ),
                  subtitle: Text(
                    '${financeDate(row['entry_date'])} · ${row['branch_name'] ?? 'No branch'} · '
                    '${row['source'] == 'giving' ? 'Automatic giving' : row['entry_type']}\n${row['description']}',
                  ),
                  trailing: Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      if (row['source'] == 'manual' && row['voided_at'] == null)
                        IconButton(
                          tooltip: 'Edit ledger entry',
                          onPressed: () => _edit(row),
                          icon: const Icon(Icons.edit_outlined),
                        ),
                      const Icon(Icons.chevron_right),
                    ],
                  ),
                  onTap: () => _details(row),
                ),
              ),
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
                Text('Page ${_page + 1} · $total entries'),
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
        ],
      ),
    );
  }
}
