import 'dart:async';
import 'package:flutter/material.dart';
import '../../data/pastoral_service.dart';
import 'pastoral_ui.dart';

class PastoralMemberPicker extends StatefulWidget {
  const PastoralMemberPicker({super.key, required this.branch});
  final String branch;
  @override
  State<PastoralMemberPicker> createState() => _PastoralMemberPickerState();
}

class _PastoralMemberPickerState extends State<PastoralMemberPicker> {
  final _search = TextEditingController();
  Timer? _debounce;
  int _page = 0, _total = 0, _request = 0;
  bool _loading = true;
  String? _error;
  List<Map<String, dynamic>> _rows = [];
  @override
  void initState() {
    super.initState();
    _load();
  }

  @override
  void dispose() {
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
      final data = await PastoralService.members(
        branch: widget.branch,
        search: _search.text.trim(),
        page: _page,
      );
      if (!mounted || request != _request) return;
      setState(() {
        _rows = List<Map<String, dynamic>>.from(data['rows'] as List);
        _total = careNumber(data['total_count']);
        _loading = false;
      });
    } catch (error) {
      if (mounted && request == _request) {
        setState(() {
          _error = careError(error);
          _loading = false;
        });
      }
    }
  }

  @override
  Widget build(BuildContext context) => AlertDialog(
    title: const Text('Select a member'),
    content: SizedBox(
      width: 600,
      height: 440,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          TextField(
            controller: _search,
            maxLength: 100,
            decoration: careDecoration('Search name or phone'),
            onChanged: (_) {
              _debounce?.cancel();
              _debounce = Timer(const Duration(milliseconds: 350), () {
                if (mounted) {
                  _page = 0;
                  _load();
                }
              });
            },
            onSubmitted: (_) {
              _debounce?.cancel();
              _page = 0;
              _load();
            },
          ),
          if (_loading) const LinearProgressIndicator(),
          if (_error != null)
            TextButton(onPressed: _load, child: Text('$_error · Retry')),
          Expanded(
            child: ListView.separated(
              itemCount: _rows.length,
              separatorBuilder: (_, _) => const Divider(height: 1),
              itemBuilder: (context, index) {
                final row = _rows[index];
                return ListTile(
                  title: Text(careText(row['full_name'], 'Church member')),
                  subtitle: Text(
                    '${careText(row['phone'])} · ${row['record_source'] == 'manual' ? 'Manual registration' : 'App member'}',
                  ),
                  trailing: const Icon(Icons.chevron_right),
                  onTap: _loading ? null : () => Navigator.pop(context, row),
                );
              },
            ),
          ),
          if (!_loading && _rows.isEmpty)
            const Padding(
              padding: EdgeInsets.all(16),
              child: Text('No matching members in this branch.'),
            ),
          Wrap(
            spacing: 12,
            crossAxisAlignment: WrapCrossAlignment.center,
            children: [
              TextButton(
                onPressed: _loading || _page == 0
                    ? null
                    : () {
                        _page--;
                        _load();
                      },
                child: const Text('Previous'),
              ),
              Text('Page ${_page + 1} · $_total results'),
              TextButton(
                onPressed: _loading || (_page + 1) * 25 >= _total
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
      ),
    ),
    actions: [
      TextButton(
        onPressed: () => Navigator.pop(context),
        child: const Text('Cancel'),
      ),
    ],
  );
}
