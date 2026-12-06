import 'dart:async';

import 'package:flutter/material.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import '../../core/theme/app_colors.dart';

/// Returns the authorised management section selected by the user.
class AdminGlobalSearchDialog extends StatefulWidget {
  const AdminGlobalSearchDialog({super.key, required this.sections});

  final List<String> sections;

  @override
  State<AdminGlobalSearchDialog> createState() =>
      _AdminGlobalSearchDialogState();
}

class _AdminGlobalSearchDialogState extends State<AdminGlobalSearchDialog> {
  final _controller = TextEditingController();
  Timer? _debounce;
  List<Map<String, dynamic>> _results = [];
  String _query = '';
  String? _error;
  bool _loading = false;
  int _request = 0;

  @override
  void dispose() {
    _debounce?.cancel();
    _controller.dispose();
    super.dispose();
  }

  void _changed(String value) {
    _debounce?.cancel();
    final request = ++_request;
    setState(() {
      _query = value.trim();
      _error = null;
      _results = [];
      _loading = _query.length >= 2;
    });
    if (_query.length < 2) return;
    final query = _query;
    _debounce = Timer(const Duration(milliseconds: 350), () {
      _search(query, request);
    });
  }

  Future<void> _search(String query, int request) async {
    try {
      final response = await Supabase.instance.client.rpc(
        'search_management',
        params: {'p_query': query},
      );
      if (!mounted || request != _request) return;
      setState(() {
        _results = List<Map<String, dynamic>>.from(
          response as List,
        ).where((row) => widget.sections.contains(row['section'])).toList();
        _loading = false;
      });
    } catch (_) {
      if (!mounted || request != _request) return;
      setState(() {
        _loading = false;
        _error = 'Could not search. Please try again.';
      });
    }
  }

  IconData _icon(String section) => switch (section) {
    'Members' => Icons.people_outline,
    'Branches' => Icons.account_tree_outlined,
    'Service sessions' => Icons.schedule_outlined,
    'Communication' => Icons.campaign_outlined,
    _ => Icons.arrow_forward,
  };

  @override
  Widget build(BuildContext context) {
    final query = _query.toLowerCase();
    final sections = widget.sections
        .where(
          (section) => query.isEmpty || section.toLowerCase().contains(query),
        )
        .toList();
    final height = MediaQuery.sizeOf(context).height;
    return Dialog(
      insetPadding: const EdgeInsets.all(16),
      backgroundColor: Colors.white,
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(22)),
      child: SizedBox(
        width: 640,
        height: (height * 0.8).clamp(200.0, 620.0).toDouble(),
        child: Column(
          children: [
            Padding(
              padding: const EdgeInsets.fromLTRB(20, 12, 8, 4),
              child: Row(
                children: [
                  const Expanded(
                    child: Text(
                      'Search management',
                      style: TextStyle(
                        fontSize: 20,
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                  ),
                  IconButton(
                    tooltip: 'Close search',
                    onPressed: () => Navigator.pop(context),
                    icon: const Icon(Icons.close),
                  ),
                ],
              ),
            ),
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 8),
              child: TextField(
                controller: _controller,
                autofocus: true,
                maxLength: 100,
                onChanged: _changed,
                decoration: InputDecoration(
                  counterText: '',
                  hintText: 'Search people, services, announcements…',
                  prefixIcon: const Icon(Icons.search),
                  filled: true,
                  fillColor: const Color(0xFFF1F7FA),
                  border: OutlineInputBorder(
                    borderRadius: BorderRadius.circular(14),
                    borderSide: BorderSide.none,
                  ),
                ),
              ),
            ),
            if (_loading) const LinearProgressIndicator(),
            Expanded(
              child: ListView(
                padding: const EdgeInsets.fromLTRB(12, 8, 12, 16),
                children: [
                  if (sections.isNotEmpty) ...[
                    const Padding(
                      padding: EdgeInsets.all(8),
                      child: Text(
                        'GO TO SECTION',
                        style: TextStyle(
                          fontSize: 11,
                          color: AppColors.mutedText,
                          letterSpacing: 1,
                        ),
                      ),
                    ),
                    ...sections.map(
                      (section) => ListTile(
                        leading: Icon(
                          _icon(section),
                          color: AppColors.primaryBlue,
                        ),
                        title: Text(section),
                        trailing: const Icon(Icons.chevron_right),
                        onTap: () => Navigator.pop(context, section),
                      ),
                    ),
                  ],
                  if (_query.length < 2)
                    const Padding(
                      padding: EdgeInsets.all(12),
                      child: Text(
                        'Enter at least two characters to search records. '
                        'Only information you have permission to access appears.',
                        style: TextStyle(color: AppColors.mutedText),
                      ),
                    ),
                  if (_error != null)
                    Padding(
                      padding: const EdgeInsets.all(12),
                      child: Row(
                        children: [
                          Expanded(child: Text(_error!)),
                          TextButton(
                            onPressed: () => _changed(_controller.text),
                            child: const Text('Retry'),
                          ),
                        ],
                      ),
                    ),
                  if (_results.isNotEmpty) ...[
                    const Padding(
                      padding: EdgeInsets.all(8),
                      child: Text(
                        'MATCHING RECORDS · UP TO 5 PER SECTION',
                        style: TextStyle(
                          fontSize: 11,
                          color: AppColors.mutedText,
                        ),
                      ),
                    ),
                    ..._results.map((row) {
                      final section = row['section'] as String;
                      return ListTile(
                        leading: Icon(
                          _icon(section),
                          color: AppColors.primaryBlue,
                        ),
                        title: Text(
                          row['title'] as String? ?? 'Record',
                          maxLines: 2,
                          overflow: TextOverflow.ellipsis,
                        ),
                        subtitle: Text('$section · ${row['subtitle'] ?? ''}'),
                        trailing: const Icon(Icons.chevron_right),
                        onTap: () => Navigator.pop(context, section),
                      );
                    }),
                    const Padding(
                      padding: EdgeInsets.all(12),
                      child: Text(
                        'Select a result to open its section. Use the section search '
                        'to narrow the list further.',
                        style: TextStyle(
                          fontSize: 12,
                          color: AppColors.mutedText,
                        ),
                      ),
                    ),
                  ],
                  if (_query.length >= 2 &&
                      !_loading &&
                      _error == null &&
                      _results.isEmpty &&
                      sections.isEmpty)
                    const Padding(
                      padding: EdgeInsets.all(16),
                      child: Text('No matching records or sections found.'),
                    ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}
