import 'dart:async';
import 'package:flutter/material.dart';
import '../../../../core/theme/app_colors.dart';
import '../../data/assets_service.dart';
import '../../printing/asset_print_platform.dart';
import '../../printing/asset_print_report.dart';
import '../../printing/asset_print_service.dart';
import 'assets_ui.dart';
import 'asset_edit_dialog.dart';

class AdminAssetsPage extends StatefulWidget {
  const AdminAssetsPage({super.key});
  @override
  State<AdminAssetsPage> createState() => _AdminAssetsPageState();
}

class _AdminAssetsPageState extends State<AdminAssetsPage>
    with WidgetsBindingObserver, SingleTickerProviderStateMixin {
  final _search = TextEditingController();
  late final TabController _tabs;
  bool _deleted = false;
  Timer? _timer, _debounce;
  Map<String, dynamic>? _data, _options;
  String? _branch, _category, _status, _condition, _error;
  bool _loading = true, _dialogOpen = false, _printing = false;
  int _page = 0, _request = 0;
  @override
  void initState() {
    super.initState();
    _tabs = TabController(length: 2, vsync: this);
    WidgetsBinding.instance.addObserver(this);
    _load();
    _startTimer();
  }

  void _startTimer() {
    _timer?.cancel();
    _timer = Timer.periodic(const Duration(minutes: 1), (_) {
      if (!_loading &&
          !_dialogOpen &&
          !_printing &&
          !(_debounce?.isActive ?? false)) {
        _load();
      }
    });
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.resumed) {
      if (!_dialogOpen && !_printing) _load();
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
    _tabs.dispose();
    super.dispose();
  }

  Future<void> _load() async {
    final request = ++_request;
    setState(() {
      _loading = true;
      _error = null;
    });
    try {
      final options = await AssetsService.options();
      if (!mounted || request != _request) return;
      final branches = List<Map<String, dynamic>>.from(
        options['branches'] as List,
      );
      if (_branch != null && !branches.any((b) => b['id'] == _branch)) {
        _branch = null;
      }
      final data = await AssetsService.load(
        search: _search.text.trim(),
        branch: _branch,
        category: _category,
        status: _status,
        condition: _condition,
        page: _page,
        deleted: _deleted,
      );
      if (!mounted || request != _request) return;
      final total = assetNumber(data['total_count']);
      if (_page > 0 && _page * 25 >= total) {
        _page = total == 0 ? 0 : (total - 1) ~/ 25;
        _load();
        return;
      }
      setState(() {
        _options = options;
        _data = data;
        _loading = false;
      });
    } catch (error) {
      if (mounted && request == _request) {
        setState(() {
          _loading = false;
          _error = assetError(error);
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
    if (options == null || _deleted) return;
    _debounce?.cancel();
    _dialogOpen = true;
    final saved = await showDialog<bool>(
      context: context,
      barrierDismissible: false,
      builder: (_) => AssetEditDialog(
        options: options,
        record: row,
        initialBranch: _branch,
      ),
    );
    if (!mounted) return;
    _dialogOpen = false;
    if (saved == true) {
      ScaffoldMessenger.of(
        context,
      ).showSnackBar(const SnackBar(content: Text('Asset saved.')));
      _load();
    }
  }

  bool _deleting = false;

  Future<void> _deleteAsset(Map<String, dynamic> row) async {
    if (_deleting || _loading || _printing || _deleted) return;
    _debounce?.cancel();
    _dialogOpen = true;
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        title: const Text('Delete asset?'),
        content: Text(
          'Move ${assetText(row['name'])} (${assetText(row['asset_code'])}) from ${assetText(row['branch_name'])} to Deleted assets? All ${row['quantity']} units will leave the active register. You can restore it for three calendar months; after that it will be permanently removed automatically.',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(dialogContext, false),
            child: const Text('Cancel'),
          ),
          FilledButton.icon(
            onPressed: () => Navigator.pop(dialogContext, true),
            style: FilledButton.styleFrom(
              backgroundColor: Colors.red,
              minimumSize: const Size(0, 44),
            ),
            icon: const Icon(Icons.delete_outline),
            label: const Text('Delete asset'),
          ),
        ],
      ),
    );
    if (!mounted) return;
    if (confirmed != true) {
      _dialogOpen = false;
      return;
    }
    setState(() => _deleting = true);
    try {
      await AssetsService.deleteAsset(row);
      if (!mounted) return;
      ScaffoldMessenger.of(
        context,
      ).showSnackBar(const SnackBar(content: Text('Asset deleted.')));
    } catch (error) {
      if (mounted) {
        ScaffoldMessenger.of(
          context,
        ).showSnackBar(SnackBar(content: Text(assetError(error))));
      }
    } finally {
      if (mounted) {
        setState(() {
          _deleting = false;
          _dialogOpen = false;
        });
        _load();
      }
    }
  }

  Future<void> _restoreAsset(Map<String, dynamic> row) async {
    if (_deleting || _loading || _printing || row['restore_allowed'] != true) {
      return;
    }
    _debounce?.cancel();
    _dialogOpen = true;
    setState(() => _deleting = true);
    try {
      await AssetsService.restoreAsset(row);
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Asset restored to the active register.')),
      );
    } catch (error) {
      if (mounted) {
        ScaffoldMessenger.of(
          context,
        ).showSnackBar(SnackBar(content: Text(assetError(error))));
      }
    } finally {
      if (mounted) {
        setState(() {
          _deleting = false;
          _dialogOpen = false;
        });
        _load();
      }
    }
  }

  Widget _assetAction(Map<String, dynamic> row, {bool compact = false}) {
    final blocked =
        _loading ||
        _deleting ||
        _printing ||
        (_deleted && row['restore_allowed'] != true);
    final VoidCallback? action = blocked
        ? null
        : () {
            if (_deleted) {
              _restoreAsset(row);
            } else {
              _deleteAsset(row);
            }
          };
    final icon = Icon(_deleted ? Icons.restore : Icons.delete_outline);
    final label = _deleted
        ? (row['restore_allowed'] == true ? 'Restore asset' : 'Removal pending')
        : 'Delete asset';
    if (compact) {
      return IconButton(
        tooltip: label,
        onPressed: action,
        color: _deleted ? AppColors.primaryBlue : Colors.red,
        icon: icon,
      );
    }
    return TextButton.icon(
      onPressed: action,
      style: TextButton.styleFrom(
        foregroundColor: _deleted ? AppColors.primaryBlue : Colors.red,
        minimumSize: const Size(0, 44),
      ),
      icon: icon,
      label: Text(label),
    );
  }

  Future<void> _details(Map<String, dynamic> row) async {
    _dialogOpen = true;
    final action = await showDialog<String>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        title: Text(assetText(row['name'])),
        content: SizedBox(
          width: 650,
          child: SingleChildScrollView(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Align(
                  alignment: Alignment.centerLeft,
                  child: assetStatusBadge(row['status'] as String?),
                ),
                const SizedBox(height: 20),
                for (final e in <String, String>{
                  'Asset code': assetText(row['asset_code']),
                  'Branch': assetText(row['branch_name']),
                  'Category': assetText(row['category']),
                  'Quantity': assetText(row['quantity']),
                  'Condition': assetConditions[row['condition']] ?? 'Not added',
                  'Location': assetText(row['location']),
                  'Custodian': assetText(row['custodian']),
                  'Custodian phone': assetText(row['custodian_phone']),
                  'Model / serial reference': assetText(
                    row['serial_reference'],
                  ),
                  'Acquired': assetDate(row['acquired_on']),
                  if (_deleted) 'Deleted': assetDate(row['deleted_at']),
                  if (_deleted)
                    'Permanent removal due': assetDate(row['purge_after']),
                  'Last updated': assetDate(row['updated_at']),
                }.entries)
                  Padding(
                    padding: const EdgeInsets.only(bottom: 14),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          e.key,
                          style: const TextStyle(
                            fontSize: 12,
                            color: AppColors.mutedText,
                          ),
                        ),
                        const SizedBox(height: 4),
                        SelectableText(e.value),
                      ],
                    ),
                  ),
                const Divider(),
                const SizedBox(height: 12),
                const Text(
                  'Notes',
                  style: TextStyle(fontWeight: FontWeight.w700),
                ),
                const SizedBox(height: 8),
                SelectableText(
                  assetText(row['notes'], 'No notes added.'),
                  style: const TextStyle(height: 1.6),
                ),
              ],
            ),
          ),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(dialogContext),
            child: const Text('Close'),
          ),
          if (_deleted)
            FilledButton.icon(
              onPressed: row['restore_allowed'] == true
                  ? () => Navigator.pop(dialogContext, 'restore')
                  : null,
              icon: const Icon(Icons.restore),
              label: Text(
                row['restore_allowed'] == true
                    ? 'Restore asset'
                    : 'Removal pending',
              ),
            )
          else ...[
            TextButton.icon(
              onPressed: () => Navigator.pop(dialogContext, 'delete'),
              style: TextButton.styleFrom(
                foregroundColor: Colors.red,
                minimumSize: const Size(0, 44),
              ),
              icon: const Icon(Icons.delete_outline),
              label: const Text('Delete asset'),
            ),
            FilledButton.icon(
              onPressed: () => Navigator.pop(dialogContext, 'edit'),
              icon: const Icon(Icons.edit_outlined),
              label: const Text('Edit asset'),
            ),
          ],
        ],
      ),
    );
    if (!mounted) return;
    _dialogOpen = false;
    if (action == 'edit') await _edit(row);
    if (action == 'delete') await _deleteAsset(row);
    if (action == 'restore') await _restoreAsset(row);
  }

  Future<void> _print() async {
    if (_printing ||
        _deleting ||
        _loading ||
        _error != null ||
        (_debounce?.isActive ?? false)) {
      return;
    }
    final window = openAssetPrintWindow();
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
      'p_search': _search.text.trim(),
      'p_branch_id': _branch,
      'p_category': _category,
      'p_status': _status,
      'p_condition': _condition,
      'p_deleted': _deleted,
    };
    final branches = List<Map<String, dynamic>>.from(
      _options?['branches'] ?? [],
    );
    final branch = branches.where((b) => b['id'] == _branch).firstOrNull;
    final caption =
        'Branch: ${_branch == null ? 'All authorised branches' : branch?['name'] ?? _branch} | Category: ${_category ?? 'All'} | Status: ${assetStatuses[_status] ?? 'All'} | Condition: ${assetConditions[_condition] ?? 'All'} | Search: ${_search.text.trim().isEmpty ? 'None' : _search.text.trim()}';
    final deletedReport = _deleted;
    setState(() => _printing = true);
    try {
      final rows = await loadAssetPrintRows(
        function: 'list_asset_register',
        params: params,
        cancelled: () => !mounted || window.isClosed,
      );
      if (!mounted || window.isClosed) return;
      window.render(
        buildAssetPrintReport(rows, caption, deleted: deletedReport),
      );
    } catch (error) {
      window.error(
        'Could not prepare the complete asset register. Please close this window and try again.',
      );
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            content: Text(
              'Could not prepare the asset report. Please try again.',
            ),
          ),
        );
      }
    } finally {
      if (mounted) setState(() => _printing = false);
    }
  }

  Widget _select(
    String label,
    String? value,
    Map<String, String> options,
    ValueChanged<String?> changed,
  ) {
    final values = {
      ...options,
      if (value != null && !options.containsKey(value)) value: value,
    };
    return SizedBox(
      width: 205,
      child: DropdownButtonFormField<String>(
        key: ValueKey('$label-$value-${values.keys.join(',')}'),
        initialValue: value ?? '',
        isExpanded: true,
        decoration: assetDecoration(label),
        items: [
          const DropdownMenuItem(value: '', child: Text('All')),
          for (final e in values.entries)
            DropdownMenuItem(
              value: e.key,
              child: Text(e.value, overflow: TextOverflow.ellipsis),
            ),
        ],
        onChanged: (v) => _filter(() => changed(v == '' ? null : v)),
      ),
    );
  }

  Widget _metric(String label, dynamic value, Color color) => assetPanel(
    Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          label,
          style: const TextStyle(color: AppColors.mutedText, fontSize: 13),
        ),
        const SizedBox(height: 12),
        Text(
          '${assetNumber(value)}',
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
      if (constraints.maxWidth < 1100) {
        return Column(
          children: rows
              .map(
                (row) => Padding(
                  padding: const EdgeInsets.only(bottom: 12),
                  child: assetPanel(
                    Column(
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: [
                        Wrap(
                          alignment: WrapAlignment.spaceBetween,
                          spacing: 12,
                          runSpacing: 8,
                          crossAxisAlignment: WrapCrossAlignment.center,
                          children: [
                            assetStatusBadge(row['status'] as String?),
                          ],
                        ),
                        const SizedBox(height: 14),
                        Text(
                          assetText(row['name']),
                          style: const TextStyle(
                            fontSize: 19,
                            fontWeight: FontWeight.w700,
                          ),
                        ),
                        const SizedBox(height: 8),
                        Text(
                          '${assetText(row['branch_name'])} · ${assetText(row['category'])}\nQuantity: ${row['quantity']} · ${assetConditions[row['condition']]}\nLocation: ${assetText(row['location'])}\nCustodian: ${assetText(row['custodian'], 'Unassigned')}',
                          style: const TextStyle(
                            color: AppColors.mutedText,
                            height: 1.6,
                          ),
                        ),
                        if (_deleted)
                          Padding(
                            padding: const EdgeInsets.symmetric(vertical: 8),
                            child: Text(
                              'Deleted: ${assetDate(row['deleted_at'])} · Permanent removal due: ${assetDate(row['purge_after'])} GMT',
                              style: const TextStyle(
                                fontSize: 12,
                                color: AppColors.mutedText,
                              ),
                            ),
                          ),
                        Wrap(
                          alignment: WrapAlignment.end,
                          spacing: 8,
                          runSpacing: 8,
                          crossAxisAlignment: WrapCrossAlignment.center,
                          children: [
                            _assetAction(row),
                            TextButton.icon(
                              onPressed: _loading || _deleting || _printing
                                  ? null
                                  : () => _details(row),
                              style: TextButton.styleFrom(
                                minimumSize: const Size(0, 44),
                              ),
                              icon: const Icon(Icons.chevron_right),
                              label: const Text('View asset'),
                            ),
                          ],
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
        padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 16),
        child: Text(
          text,
          style: TextStyle(
            fontSize: 13,
            height: 1.5,
            fontWeight: bold ? FontWeight.w700 : FontWeight.w400,
          ),
        ),
      );
      return assetPanel(
        Table(
          defaultVerticalAlignment: TableCellVerticalAlignment.middle,
          columnWidths: const {
            0: FlexColumnWidth(2),
            1: FlexColumnWidth(1.3),
            2: FixedColumnWidth(65),
            3: FlexColumnWidth(1),
            4: FlexColumnWidth(1.2),
            5: FlexColumnWidth(1.3),
            6: FlexColumnWidth(1.3),
            7: FixedColumnWidth(104),
          },
          border: const TableBorder(
            horizontalInside: BorderSide(color: Color(0xFFE4EDF2)),
          ),
          children: [
            TableRow(
              decoration: const BoxDecoration(color: Color(0xFFF4F8FA)),
              children: [
                'Asset / category',
                'Branch',
                'Qty',
                'Condition',
                'Status',
                'Location',
                'Custodian',
                '',
              ].map((t) => cell(t, bold: true)).toList(),
            ),
            for (final row in rows)
              TableRow(
                children: [
                  cell(
                    '${assetText(row['name'])}\n${row['category']}',
                    bold: true,
                  ),
                  cell(assetText(row['branch_name'])),
                  cell('${row['quantity']}'),
                  cell(assetConditions[row['condition']] ?? 'Not added'),
                  cell(
                    '${assetStatuses[row['status']] ?? 'Not added'}${_deleted ? '\nRemoval due: ${assetDate(row['purge_after'])}' : ''}',
                  ),
                  cell(assetText(row['location'])),
                  cell(assetText(row['custodian'], 'Unassigned')),
                  Wrap(
                    alignment: WrapAlignment.center,
                    children: [
                      IconButton(
                        tooltip: 'View asset',
                        onPressed: _loading || _deleting || _printing
                            ? null
                            : () => _details(row),
                        icon: const Icon(
                          Icons.chevron_right,
                          color: AppColors.primaryBlue,
                        ),
                      ),
                      _assetAction(row, compact: true),
                    ],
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
      final total = assetNumber(_data?['total_count']);
      final branches = List<Map<String, dynamic>>.from(
        _options?['branches'] ?? [],
      );
      final categories = List<String>.from(_options?['categories'] ?? []);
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
                  'Church Assets',
                  style: TextStyle(
                    color: AppColors.darkText,
                    fontSize: 28,
                    fontWeight: FontWeight.w700,
                  ),
                ),
                Wrap(
                  spacing: 12,
                  runSpacing: 12,
                  crossAxisAlignment: WrapCrossAlignment.center,
                  children: [
                    OutlinedButton.icon(
                      onPressed:
                          _loading ||
                              _deleting ||
                              _printing ||
                              _data == null ||
                              _error != null ||
                              (_debounce?.isActive ?? false)
                          ? null
                          : _print,
                      style: OutlinedButton.styleFrom(
                        minimumSize: const Size(0, 44),
                      ),
                      icon: const Icon(Icons.print_outlined),
                      label: Text(
                        _printing
                            ? 'Preparing…'
                            : _deleted
                            ? 'Print deleted assets'
                            : 'Print assets',
                      ),
                    ),
                    if (!_deleted)
                      FilledButton.icon(
                        onPressed:
                            _loading ||
                                _deleting ||
                                _printing ||
                                branches.isEmpty
                            ? null
                            : () => _edit(),
                        style: FilledButton.styleFrom(
                          minimumSize: const Size(0, 44),
                        ),
                        icon: const Icon(Icons.add),
                        label: const Text('Add asset'),
                      ),
                  ],
                ),
              ],
            ),
            const SizedBox(height: 10),
            const Text(
              'Manage equipment, quantities, condition and responsibility across your church.',
              style: TextStyle(color: AppColors.mutedText, height: 1.5),
            ),
            const SizedBox(height: 18),
            TabBar(
              controller: _tabs,
              onTap: (index) => _filter(() {
                _deleted = index == 1;
                _data = null;
              }),
              tabs: const [
                Tab(text: 'Active assets'),
                Tab(text: 'Deleted assets'),
              ],
            ),
            if (_deleted)
              const Padding(
                padding: EdgeInsets.only(top: 12),
                child: Text(
                  'Deleted assets are excluded from the active register. Restore them before the removal date shown. After three calendar months, scheduled cleanup removes them permanently.',
                  style: TextStyle(
                    color: AppColors.mutedText,
                    fontSize: 12,
                    height: 1.5,
                  ),
                ),
              ),
            const SizedBox(height: 24),
            TextField(
              controller: _search,
              maxLength: 100,
              decoration:
                  assetDecoration(
                    'Search asset code, name, location, category or custodian',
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
                _select('Branch', _branch, {
                  for (final b in branches)
                    b['id'] as String: b['name'] as String,
                }, (v) => _branch = v),
                _select('Category', _category, {
                  for (final c in categories) c: c,
                }, (v) => _category = v),
                _select('Status', _status, assetStatuses, (v) => _status = v),
                _select(
                  'Condition',
                  _condition,
                  assetConditions,
                  (v) => _condition = v,
                ),
                TextButton(
                  onPressed: () {
                    _search.clear();
                    _filter(() {
                      _branch = null;
                      _category = null;
                      _status = null;
                      _condition = null;
                    });
                  },
                  child: const Text('Reset filters'),
                ),
              ],
            ),
            const SizedBox(height: 12),
            const Text(
              'Counts follow the selected tab and filters. Total units includes retired equipment in that tab. Updates automatically every minute.',
              style: TextStyle(color: AppColors.mutedText, fontSize: 12),
            ),
            const SizedBox(height: 20),
            if (_loading) const LinearProgressIndicator(),
            if (_error != null)
              assetPanel(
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
                          _deleted ? 'Deleted records' : 'Asset records',
                          total,
                          AppColors.darkText,
                        ),
                      ),
                      SizedBox(
                        width: width,
                        child: _metric(
                          _deleted ? 'Deleted units' : 'Total units',
                          _data!['total_units'],
                          AppColors.primaryBlue,
                        ),
                      ),
                      SizedBox(
                        width: width,
                        child: _metric(
                          'Maintenance units',
                          _data!['maintenance_units'],
                          const Color(0xFFB78020),
                        ),
                      ),
                      SizedBox(
                        width: width,
                        child: _metric(
                          'Retired units',
                          _data!['retired_units'],
                          AppColors.mutedText,
                        ),
                      ),
                    ],
                  );
                },
              ),
              const SizedBox(height: 24),
              if (rows.isEmpty && !_loading)
                assetPanel(
                  Padding(
                    padding: const EdgeInsets.all(28),
                    child: Text(
                      _deleted
                          ? 'No deleted assets match these filters.'
                          : 'No assets match these filters. Add an asset to get started.',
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
