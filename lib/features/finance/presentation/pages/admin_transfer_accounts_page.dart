import 'dart:async';
import 'package:flutter/material.dart';
import 'package:supabase_flutter/supabase_flutter.dart';
import '../../../../core/theme/app_colors.dart';
import '../../data/transfer_accounts_service.dart';
import 'transfer_account_dialog.dart';
import '../widgets/branch_transfer_flyer_panel.dart';

String _text(dynamic value, [String fallback = 'Not added']) {
  final text = value?.toString().trim() ?? '';
  return text.isEmpty ? fallback : text;
}

int _number(dynamic value) => int.tryParse(value?.toString() ?? '') ?? 0;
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
Widget _badge(bool enabled) {
  final color = enabled ? const Color(0xFF25856A) : AppColors.mutedText;
  return Container(
    padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
    decoration: BoxDecoration(
      color: color.withValues(alpha: 0.10),
      borderRadius: BorderRadius.circular(10),
    ),
    child: Text(
      enabled ? 'Enabled' : 'Disabled',
      style: TextStyle(color: color, fontSize: 12, fontWeight: FontWeight.w600),
    ),
  );
}

class AdminTransferAccountsPage extends StatefulWidget {
  const AdminTransferAccountsPage({super.key});
  @override
  State<AdminTransferAccountsPage> createState() =>
      _AdminTransferAccountsPageState();
}

class _AdminTransferAccountsPageState extends State<AdminTransferAccountsPage>
    with WidgetsBindingObserver {
  final _search = TextEditingController();
  Timer? _timer, _debounce;
  Map<String, dynamic>? _data;
  String? _branch, _error;
  bool? _enabled;
  bool _loading = true, _dialogOpen = false;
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
      final data = await TransferAccountsService.load(
        search: _search.text.trim(),
        branch: _branch,
        enabled: _enabled,
        page: _page,
      );
      if (!mounted || request != _request) return;
      final total = _number(data['total_count']);
      if (_page > 0 && _page * 25 >= total) {
        _page = total == 0 ? 0 : (total - 1) ~/ 25;
        _load();
        return;
      }
      setState(() {
        _data = data;
        _loading = false;
      });
    } catch (error) {
      if (mounted && request == _request) {
        setState(() {
          _error = error is PostgrestException
              ? error.message
              : 'Could not load transfer accounts. Please try again.';
          _data = null;
          _loading = false;
        });
      }
    }
  }

  void _filter(VoidCallback change) {
    _debounce?.cancel();
    change();
    _page = 0;
    _load();
  }

  Future<void> _edit([Map<String, dynamic>? account]) async {
    final branches = List<Map<String, dynamic>>.from(_data?['branches'] ?? []);
    if (branches.isEmpty) return;
    _debounce?.cancel();
    _dialogOpen = true;
    final saved = await showDialog<bool>(
      context: context,
      barrierDismissible: false,
      builder: (_) => TransferAccountDialog(
        branches: branches,
        account: account,
        initialBranch: _branch,
      ),
    );
    if (!mounted) return;
    _dialogOpen = false;
    if (saved == true) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Transfer account details saved.')),
      );
      _load();
    }
  }

  Widget _records(List<Map<String, dynamic>> rows) => LayoutBuilder(
    builder: (context, constraints) {
      if (constraints.maxWidth < 1000) {
        return Column(
          children: rows
              .map(
                (row) => Padding(
                  padding: const EdgeInsets.only(bottom: 12),
                  child: _panel(
                    Column(
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: [
                        Wrap(
                          alignment: WrapAlignment.spaceBetween,
                          spacing: 12,
                          runSpacing: 8,
                          crossAxisAlignment: WrapCrossAlignment.center,
                          children: [
                            Text(
                              row['account_type'] == 'bank'
                                  ? 'Bank account'
                                  : 'Mobile Money',
                              style: const TextStyle(
                                color: AppColors.primaryBlue,
                                fontWeight: FontWeight.w600,
                              ),
                            ),
                            _badge(row['enabled'] == true),
                          ],
                        ),
                        const SizedBox(height: 12),
                        Text(
                          _text(row['provider_name']),
                          style: const TextStyle(
                            fontSize: 19,
                            fontWeight: FontWeight.w700,
                            color: AppColors.darkText,
                          ),
                        ),
                        const SizedBox(height: 6),
                        Text(
                          _text(row['branch_name']),
                          style: const TextStyle(color: AppColors.mutedText),
                        ),
                        const SizedBox(height: 16),
                        SelectableText(
                          _text(row['account_name']),
                          style: const TextStyle(fontSize: 15),
                        ),
                        const SizedBox(height: 6),
                        SelectableText(
                          _text(row['account_number']),
                          style: const TextStyle(
                            fontSize: 20,
                            fontWeight: FontWeight.w700,
                            color: AppColors.primaryBlue,
                          ),
                        ),
                        if (_text(row['instructions'], '').isNotEmpty)
                          Padding(
                            padding: const EdgeInsets.only(top: 12),
                            child: Text(
                              _text(row['instructions']),
                              style: const TextStyle(
                                color: AppColors.mutedText,
                                height: 1.5,
                              ),
                            ),
                          ),
                        Align(
                          alignment: Alignment.centerRight,
                          child: TextButton.icon(
                            onPressed: _loading ? null : () => _edit(row),
                            icon: const Icon(Icons.edit_outlined),
                            label: const Text('Edit account'),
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
      Widget cell(String text, {bool heading = false}) => Padding(
        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 16),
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
          columnWidths: const {
            0: FlexColumnWidth(1.6),
            1: FlexColumnWidth(1.2),
            2: FlexColumnWidth(1.7),
            3: FlexColumnWidth(1.4),
            4: FixedColumnWidth(100),
            5: FixedColumnWidth(60),
          },
          border: const TableBorder(
            horizontalInside: BorderSide(color: Color(0xFFE4EDF2)),
          ),
          children: [
            TableRow(
              decoration: const BoxDecoration(color: Color(0xFFF4F8FA)),
              children: [
                'Provider / type',
                'Branch',
                'Account name',
                'Account number',
                'Status',
                '',
              ].map((h) => cell(h, heading: true)).toList(),
            ),
            for (final row in rows)
              TableRow(
                children: [
                  cell(
                    '${_text(row['provider_name'])}\n${row['account_type'] == 'bank' ? 'Bank account' : 'Mobile Money'}',
                    heading: true,
                  ),
                  cell(_text(row['branch_name'])),
                  cell(_text(row['account_name'])),
                  cell(_text(row['account_number'])),
                  Padding(
                    padding: const EdgeInsets.all(8),
                    child: _badge(row['enabled'] == true),
                  ),
                  IconButton(
                    tooltip: 'Edit transfer account',
                    onPressed: _loading ? null : () => _edit(row),
                    icon: const Icon(
                      Icons.edit_outlined,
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
      final branches = List<Map<String, dynamic>>.from(
        _data?['branches'] ?? [],
      );
      final total = _number(_data?['total_count']);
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
                  'Transfer accounts',
                  style: TextStyle(
                    fontSize: 28,
                    fontWeight: FontWeight.w700,
                    color: AppColors.darkText,
                  ),
                ),
                FilledButton.icon(
                  onPressed: _loading || branches.isEmpty
                      ? null
                      : () => _edit(),
                  style: FilledButton.styleFrom(minimumSize: const Size(0, 44)),
                  icon: const Icon(Icons.add),
                  label: const Text('Add payment account'),
                ),
              ],
            ),
            const SizedBox(height: 10),
            const Text(
              'Manage the bank and Mobile Money details shown in the mobile Transfer tab. Disable an account to stop displaying it.',
              style: TextStyle(color: AppColors.mutedText, height: 1.5),
            ),
            const SizedBox(height: 24),
            if (branches.isNotEmpty) ...[
              BranchTransferFlyerPanel(branches: branches),
              const SizedBox(height: 24),
            ],
            TextField(
              controller: _search,
              maxLength: 100,
              decoration:
                  _decoration(
                    'Search provider, account name, number or branch',
                  ).copyWith(
                    counterText: '',
                    prefixIcon: const Icon(Icons.search),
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
                SizedBox(
                  width: 220,
                  child: DropdownButtonFormField<String>(
                    key: ValueKey(
                      'branch-$_branch-${branches.map((b) => b['id']).join(',')}',
                    ),
                    initialValue: branches.any((b) => b['id'] == _branch)
                        ? _branch
                        : '',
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
                    onChanged: (v) =>
                        _filter(() => _branch = v == '' ? null : v),
                  ),
                ),
                SizedBox(
                  width: 180,
                  child: DropdownButtonFormField<String>(
                    key: ValueKey(_enabled),
                    initialValue: _enabled == null
                        ? 'all'
                        : _enabled!
                        ? 'enabled'
                        : 'disabled',
                    decoration: _decoration('Visibility'),
                    items: const [
                      DropdownMenuItem(
                        value: 'all',
                        child: Text('All accounts'),
                      ),
                      DropdownMenuItem(
                        value: 'enabled',
                        child: Text('Enabled'),
                      ),
                      DropdownMenuItem(
                        value: 'disabled',
                        child: Text('Disabled'),
                      ),
                    ],
                    onChanged: (v) => _filter(
                      () => _enabled = v == 'all' ? null : v == 'enabled',
                    ),
                  ),
                ),
                TextButton(
                  onPressed: () {
                    _search.clear();
                    _filter(() {
                      _branch = null;
                      _enabled = null;
                    });
                  },
                  child: const Text('Reset filters'),
                ),
              ],
            ),
            const SizedBox(height: 16),
            Text(
              '$total accounts · ${_number(_data?['enabled_count'])} enabled in these results · Updates automatically every minute.',
              style: const TextStyle(color: AppColors.mutedText, fontSize: 12),
            ),
            const SizedBox(height: 16),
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
            if (_data != null) ...[
              if (rows.isEmpty && !_loading)
                _panel(
                  const Padding(
                    padding: EdgeInsets.all(24),
                    child: Text(
                      'No transfer accounts match these filters.',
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
                    'Page ${_page + 1}',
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
