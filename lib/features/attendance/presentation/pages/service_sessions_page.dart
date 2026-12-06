import 'dart:async';

import 'package:flutter/material.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import '../../../../core/theme/app_colors.dart';

class ServiceSessionsPage extends StatefulWidget {
  const ServiceSessionsPage({super.key});

  @override
  State<ServiceSessionsPage> createState() => _ServiceSessionsPageState();
}

class _ServiceSessionsPageState extends State<ServiceSessionsPage> {
  late Future<_SessionData> _pageFuture;
  final _searchController = TextEditingController();
  Timer? _searchDebounce;
  String _search = '';
  String _status = 'upcoming';
  DateTime? _filterDate;
  int _page = 0;
  static const _pageSize = 25;

  @override
  void dispose() {
    _searchDebounce?.cancel();
    _searchController.dispose();
    super.dispose();
  }

  void _searchChanged(String value) {
    _searchDebounce?.cancel();
    _searchDebounce = Timer(const Duration(milliseconds: 350), () {
      if (!mounted) return;
      _search = value.trim();
      _page = 0;
      _refresh();
    });
  }

  Future<void> _pickFilterDate() async {
    final today = DateTime.now().toUtc();
    final date = await showDatePicker(
      context: context,
      initialDate: _filterDate ?? DateTime(today.year, today.month, today.day),
      firstDate: DateTime(2000),
      lastDate: DateTime(2100),
    );
    if (date == null || !mounted) return;
    _filterDate = DateTime.utc(date.year, date.month, date.day);
    _status = 'all';
    _page = 0;
    _refresh();
  }

  @override
  void initState() {
    super.initState();
    _pageFuture = _loadPage();
  }

  Future<_SessionData> _loadPage() async {
    final search = _search;
    final status = _status;
    final filterDate = _filterDate;
    final page = _page;
    final supabase = Supabase.instance.client;
    final user = supabase.auth.currentUser;

    if (user == null) {
      throw StateError('Please sign in again.');
    }

    final profile = await supabase
        .from('profiles')
        .select('role, home_branch_id')
        .eq('id', user.id)
        .single();

    final isSuperAdmin = profile['role'] == 'super_admin';
    final branchId = profile['home_branch_id'] as String?;

    if (!isSuperAdmin && branchId == null) {
      throw StateError('Your account has no assigned branch.');
    }

    var branchesQuery = supabase.from('branches').select('id, name');

    if (!isSuperAdmin) {
      branchesQuery = branchesQuery.eq('id', branchId!);
    }
    final branches = List<Map<String, dynamic>>.from(
      await branchesQuery.order('name'),
    );

    var query = supabase
        .from('service_sessions')
        .select('id, branch_id, title, starts_at, ends_at, branches(name)');
    if (!isSuperAdmin) query = query.eq('branch_id', branchId!);

    final now = DateTime.now().toUtc().toIso8601String();
    if (status == 'upcoming') {
      query = query.gt('ends_at', now);
    } else if (status == 'past') {
      query = query.lte('ends_at', now);
    }
    final day = filterDate;
    if (day != null) {
      query = query
          .gte('starts_at', day.toIso8601String())
          .lt('starts_at', day.add(const Duration(days: 1)).toIso8601String());
    }
    if (search.isNotEmpty) {
      final matchingBranchIds = branches
          .where(
            (b) => (b['name'] as String).toLowerCase().contains(
              search.toLowerCase(),
            ),
          )
          .map((b) => b['id'] as String)
          .toList();
      // Quote the filter value so punctuation remains search text.
      final escaped = search.replaceAll(r'\', r'\\').replaceAll('"', r'\"');
      final filters = ['title.ilike."%$escaped%"'];
      if (matchingBranchIds.isNotEmpty) {
        filters.add('branch_id.in.(${matchingBranchIds.join(',')})');
      }
      query = query.or(filters.join(','));
    }
    final rows = List<Map<String, dynamic>>.from(
      await query
          .order('starts_at', ascending: status != 'past')
          .order('id')
          .range(page * _pageSize, (page + 1) * _pageSize),
    );
    return _SessionData(
      branches: branches,
      sessions: rows.take(_pageSize).toList(),
      hasNext: rows.length > _pageSize,
    );
  }

  void _refresh() {
    setState(() {
      _pageFuture = _loadPage();
    });
  }

  Future<void> _openCreateSession(
    List<Map<String, dynamic>> branches, {
    Map<String, dynamic>? session,
  }) async {
    final saved = await showDialog<bool>(
      context: context,
      builder: (_) =>
          _CreateServiceSessionDialog(branches: branches, session: session),
    );

    if (saved == true && mounted) {
      _refresh();
    }
  }

  Future<void> _deleteSession(Map<String, dynamic> session) async {
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        title: const Text('Delete service?'),
        content: Text(
          'Delete "${session['title']}"? '
          'Services with recorded attendance cannot be deleted.',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(dialogContext, false),
            child: const Text('Cancel'),
          ),
          TextButton(
            onPressed: () => Navigator.pop(dialogContext, true),
            style: TextButton.styleFrom(foregroundColor: Colors.red),
            child: const Text('Delete'),
          ),
        ],
      ),
    );

    if (confirmed != true || !mounted) return;

    try {
      await Supabase.instance.client
          .from('service_sessions')
          .delete()
          .eq('id', session['id']);

      if (!mounted) return;
      _refresh();
    } catch (error) {
      if (!mounted) return;

      final message = error is PostgrestException && error.code == '23503'
          ? 'This service has attendance records and cannot be deleted.'
          : 'Could not delete the service. Please try again.';

      ScaffoldMessenger.of(
        context,
      ).showSnackBar(SnackBar(content: Text(message)));
    }
  }

  String _formatGhanaDateTime(String? value) {
    if (value == null) return 'Date unavailable';

    final date = DateTime.tryParse(value)?.toUtc();

    if (date == null) return 'Date unavailable';

    const months = [
      'Jan',
      'Feb',
      'Mar',
      'Apr',
      'May',
      'Jun',
      'Jul',
      'Aug',
      'Sep',
      'Oct',
      'Nov',
      'Dec',
    ];

    final hour = date.hour.toString().padLeft(2, '0');
    final minute = date.minute.toString().padLeft(2, '0');

    return '${date.day} ${months[date.month - 1]} ${date.year} · $hour:$minute GMT';
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: AppColors.background,
      body: FutureBuilder<_SessionData>(
        future: _pageFuture,
        builder: (context, snapshot) {
          if (snapshot.connectionState != ConnectionState.done) {
            return const Center(child: CircularProgressIndicator());
          }

          if (snapshot.hasError) {
            return const Center(
              child: Text('We could not load service sessions.'),
            );
          }

          final data = snapshot.data!;
          final sessions = data.sessions;

          return RefreshIndicator(
            onRefresh: () async {
              _refresh();
              await _pageFuture;
            },
            child: ListView(
              physics: const AlwaysScrollableScrollPhysics(),
              padding: const EdgeInsets.all(28),
              children: [
                Row(
                  children: [
                    const Expanded(
                      child: Text(
                        'Service sessions',
                        style: TextStyle(
                          color: Color(0xFF173042),
                          fontSize: 28,
                          fontWeight: FontWeight.w700,
                        ),
                      ),
                    ),
                    const SizedBox(width: 12),
                    FilledButton.icon(
                      onPressed: data.branches.isEmpty
                          ? null
                          : () => _openCreateSession(data.branches),
                      icon: const Icon(Icons.add, size: 19),
                      label: const Text('Schedule service'),
                    ),
                  ],
                ),
                const SizedBox(height: 8),
                const Text(
                  'Schedule services for each branch. The static branch QR '
                  'automatically records members in the active service.',
                  style: TextStyle(color: Color(0xFF62747D)),
                ),
                const SizedBox(height: 24),
                Container(
                  padding: const EdgeInsets.all(18),
                  decoration: BoxDecoration(
                    color: const Color(0x1F1198CC),
                    borderRadius: BorderRadius.circular(16),
                  ),
                  child: const Row(
                    children: [
                      Icon(
                        Icons.qr_code_scanner_outlined,
                        color: AppColors.primaryBlue,
                      ),
                      SizedBox(width: 12),
                      Expanded(
                        child: Text(
                          'One printed QR code per branch supports both first '
                          'and second service automatically.',
                          style: TextStyle(color: Color(0xFF173042)),
                        ),
                      ),
                    ],
                  ),
                ),
                const SizedBox(height: 24),
                TextField(
                  controller: _searchController,
                  onChanged: _searchChanged,
                  decoration: InputDecoration(
                    hintText: 'Search service title or branch',
                    prefixIcon: const Icon(Icons.search),
                    suffixIcon: IconButton(
                      tooltip: 'Clear search',
                      onPressed: () {
                        _searchDebounce?.cancel();
                        _searchController.clear();
                        _search = '';
                        _page = 0;
                        _refresh();
                      },
                      icon: const Icon(Icons.close),
                    ),
                    filled: true,
                    fillColor: Colors.white,
                    border: OutlineInputBorder(
                      borderRadius: BorderRadius.circular(14),
                    ),
                  ),
                ),
                const SizedBox(height: 16),
                Wrap(
                  spacing: 12,
                  runSpacing: 12,
                  crossAxisAlignment: WrapCrossAlignment.center,
                  children: [
                    ...const {
                      'upcoming': 'Upcoming',
                      'past': 'Past',
                      'all': 'All',
                    }.entries.map(
                      (entry) => ChoiceChip(
                        label: Text(entry.value),
                        selected: _status == entry.key,
                        onSelected: (_) {
                          _status = entry.key;
                          _page = 0;
                          _refresh();
                        },
                      ),
                    ),
                    OutlinedButton.icon(
                      onPressed: _pickFilterDate,
                      icon: const Icon(Icons.calendar_today_outlined, size: 18),
                      label: Text(
                        _filterDate == null
                            ? 'Filter by date'
                            : '${_filterDate!.day}/${_filterDate!.month}/${_filterDate!.year}',
                      ),
                    ),
                    if (_filterDate != null)
                      TextButton(
                        onPressed: () {
                          _filterDate = null;
                          _page = 0;
                          _refresh();
                        },
                        child: const Text('Clear date'),
                      ),
                  ],
                ),
                const SizedBox(height: 10),
                const Text(
                  'Times and dates use Ghana time (GMT). Upcoming includes active services.',
                  style: TextStyle(color: AppColors.mutedText, fontSize: 12),
                ),
                const SizedBox(height: 20),
                if (sessions.isEmpty)
                  const Center(
                    child: Padding(
                      padding: EdgeInsets.all(40),
                      child: Text(
                        'No services match these filters.',
                        style: TextStyle(color: Color(0xFF62747D)),
                      ),
                    ),
                  )
                else
                  ...sessions.map((session) {
                    final branch = session['branches'];
                    final branchName = branch is Map
                        ? branch['name'] as String? ?? 'Branch'
                        : 'Branch';

                    return Container(
                      margin: const EdgeInsets.only(bottom: 12),
                      padding: const EdgeInsets.all(18),
                      decoration: BoxDecoration(
                        color: Colors.white,
                        borderRadius: BorderRadius.circular(16),
                      ),
                      child: Row(
                        children: [
                          const CircleAvatar(
                            backgroundColor: Color(0x1F1198CC),
                            child: Icon(
                              Icons.church_outlined,
                              color: AppColors.primaryBlue,
                            ),
                          ),
                          const SizedBox(width: 14),
                          Expanded(
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Text(
                                  session['title'] as String? ??
                                      'Church service',
                                  style: const TextStyle(
                                    fontWeight: FontWeight.w700,
                                    color: Color(0xFF173042),
                                  ),
                                ),
                                const SizedBox(height: 4),
                                Text(
                                  branchName,
                                  style: const TextStyle(
                                    color: Color(0xFF62747D),
                                  ),
                                ),
                                const SizedBox(height: 4),
                                Text(
                                  '${_formatGhanaDateTime(session['starts_at'] as String?)}'
                                  ' — '
                                  '${_formatGhanaDateTime(session['ends_at'] as String?)}',
                                  style: const TextStyle(
                                    color: Color(0xFF62747D),
                                    fontSize: 12,
                                  ),
                                ),
                                const SizedBox(height: 12),
                                Wrap(
                                  spacing: 8,
                                  children: [
                                    TextButton.icon(
                                      onPressed: () => _openCreateSession(
                                        data.branches,
                                        session: session,
                                      ),
                                      icon: const Icon(Icons.edit_outlined),
                                      label: const Text('Edit'),
                                    ),
                                    TextButton.icon(
                                      onPressed: () => _deleteSession(session),
                                      style: TextButton.styleFrom(
                                        foregroundColor: Colors.red,
                                      ),
                                      icon: const Icon(Icons.delete_outline),
                                      label: const Text('Delete'),
                                    ),
                                  ],
                                ),
                              ],
                            ),
                          ),
                        ],
                      ),
                    );
                  }),
                const SizedBox(height: 12),
                Wrap(
                  spacing: 12,
                  runSpacing: 8,
                  crossAxisAlignment: WrapCrossAlignment.center,
                  children: [
                    OutlinedButton.icon(
                      onPressed: _page == 0
                          ? null
                          : () {
                              _page--;
                              _refresh();
                            },
                      icon: const Icon(Icons.chevron_left),
                      label: const Text('Previous'),
                    ),
                    Text('Page ${_page + 1}'),
                    OutlinedButton.icon(
                      onPressed: !data.hasNext
                          ? null
                          : () {
                              _page++;
                              _refresh();
                            },
                      icon: const Icon(Icons.chevron_right),
                      label: const Text('Next'),
                    ),
                  ],
                ),
                const SizedBox(height: 90),
              ],
            ),
          );
        },
      ),
    );
  }
}

class _SessionData {
  const _SessionData({
    required this.branches,
    required this.sessions,
    required this.hasNext,
  });

  final bool hasNext;

  final List<Map<String, dynamic>> branches;
  final List<Map<String, dynamic>> sessions;
}

class _CreateServiceSessionDialog extends StatefulWidget {
  const _CreateServiceSessionDialog({required this.branches, this.session});

  final List<Map<String, dynamic>> branches;
  final Map<String, dynamic>? session;

  @override
  State<_CreateServiceSessionDialog> createState() =>
      _CreateServiceSessionDialogState();
}

class _CreateServiceSessionDialogState
    extends State<_CreateServiceSessionDialog> {
  final _formKey = GlobalKey<FormState>();
  final _titleController = TextEditingController();

  String? _branchId;
  DateTime _selectedDate = DateTime.utc(
    DateTime.now().toUtc().year,
    DateTime.now().toUtc().month,
    DateTime.now().toUtc().day,
  );
  TimeOfDay _startTime = const TimeOfDay(hour: 7, minute: 0);
  TimeOfDay _endTime = const TimeOfDay(hour: 9, minute: 30);
  bool _isSaving = false;

  @override
  void initState() {
    super.initState();
    if (widget.session == null && widget.branches.length == 1) {
      _branchId = widget.branches.single['id'] as String;
    }

    final session = widget.session;
    if (session == null) return;

    final start = DateTime.parse(session['starts_at'] as String).toUtc();
    final end = DateTime.parse(session['ends_at'] as String).toUtc();

    _titleController.text = session['title'] as String? ?? '';
    _branchId = session['branch_id'] as String?;
    _selectedDate = DateTime.utc(start.year, start.month, start.day);
    _startTime = TimeOfDay(hour: start.hour, minute: start.minute);
    _endTime = TimeOfDay(hour: end.hour, minute: end.minute);
  }

  @override
  void dispose() {
    _titleController.dispose();
    super.dispose();
  }

  Future<void> _pickDate() async {
    final date = await showDatePicker(
      context: context,
      initialDate: _selectedDate,
      firstDate: DateTime(2000),
      lastDate: DateTime(2100),
    );

    if (date == null || !mounted) return;

    setState(() {
      _selectedDate = DateTime.utc(date.year, date.month, date.day);
    });
  }

  Future<void> _pickStartTime() async {
    final time = await showTimePicker(
      context: context,
      initialTime: _startTime,
    );

    if (time == null || !mounted) return;

    setState(() {
      _startTime = time;
    });
  }

  Future<void> _pickEndTime() async {
    final time = await showTimePicker(context: context, initialTime: _endTime);

    if (time == null || !mounted) return;

    setState(() {
      _endTime = time;
    });
  }

  Future<void> _save() async {
    if (!_formKey.currentState!.validate()) return;

    final startsAt = DateTime.utc(
      _selectedDate.year,
      _selectedDate.month,
      _selectedDate.day,
      _startTime.hour,
      _startTime.minute,
    );

    final endsAt = DateTime.utc(
      _selectedDate.year,
      _selectedDate.month,
      _selectedDate.day,
      _endTime.hour,
      _endTime.minute,
    );

    if (!endsAt.isAfter(startsAt)) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('The ending time must be after the starting time.'),
        ),
      );
      return;
    }

    try {
      setState(() {
        _isSaving = true;
      });

      final values = {
        'branch_id': _branchId,
        'title': _titleController.text.trim(),
        'starts_at': startsAt.toIso8601String(),
        'ends_at': endsAt.toIso8601String(),
      };

      final table = Supabase.instance.client.from('service_sessions');

      if (widget.session == null) {
        await table.insert(values);
      } else {
        await table.update(values).eq('id', widget.session!['id']);
      }

      if (!mounted) return;
      Navigator.pop(context, true);
    } on PostgrestException catch (error) {
      if (!mounted) return;

      final message = error.code == '23P01'
          ? 'This branch already has a service during those times. '
                'Choose another time.'
          : error.code == '23514'
          ? 'Please select a branch and valid service times. '
                'The ending time must be after the starting time.'
          : error.message;

      ScaffoldMessenger.of(
        context,
      ).showSnackBar(SnackBar(content: Text(message)));
    } finally {
      if (mounted) {
        setState(() {
          _isSaving = false;
        });
      }
    }
  }

  String _formatTime(TimeOfDay time) {
    final hour = time.hour.toString().padLeft(2, '0');
    final minute = time.minute.toString().padLeft(2, '0');

    return '$hour:$minute';
  }

  @override
  Widget build(BuildContext context) {
    return AlertDialog(
      title: Text(widget.session == null ? 'Schedule service' : 'Edit service'),
      content: SizedBox(
        width: 420,
        child: Form(
          key: _formKey,
          child: SingleChildScrollView(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                DropdownButtonFormField<String>(
                  initialValue: _branchId,
                  decoration: const InputDecoration(labelText: 'Branch'),
                  items: widget.branches
                      .map(
                        (branch) => DropdownMenuItem(
                          value: branch['id'] as String,
                          child: Text(branch['name'] as String),
                        ),
                      )
                      .toList(),
                  onChanged: (value) {
                    setState(() {
                      _branchId = value;
                    });
                  },
                  validator: (value) =>
                      value == null ? 'Select a branch.' : null,
                ),
                const SizedBox(height: 16),
                TextFormField(
                  controller: _titleController,
                  decoration: const InputDecoration(
                    labelText: 'Service title',
                    hintText: 'e.g. First Sunday Service',
                  ),
                  validator: (value) {
                    if (value == null || value.trim().isEmpty) {
                      return 'Enter a service title.';
                    }
                    return null;
                  },
                ),
                const SizedBox(height: 16),
                ListTile(
                  contentPadding: EdgeInsets.zero,
                  leading: const Icon(Icons.calendar_today_outlined),
                  title: const Text('Service date'),
                  subtitle: Text(
                    '${_selectedDate.day}/${_selectedDate.month}/${_selectedDate.year}',
                  ),
                  trailing: const Icon(Icons.chevron_right),
                  onTap: _pickDate,
                ),
                ListTile(
                  contentPadding: EdgeInsets.zero,
                  leading: const Icon(Icons.schedule_outlined),
                  title: const Text('Starts at'),
                  subtitle: Text('${_formatTime(_startTime)} GMT'),
                  trailing: const Icon(Icons.chevron_right),
                  onTap: _pickStartTime,
                ),
                ListTile(
                  contentPadding: EdgeInsets.zero,
                  leading: const Icon(Icons.schedule_outlined),
                  title: const Text('Ends at'),
                  subtitle: Text('${_formatTime(_endTime)} GMT'),
                  trailing: const Icon(Icons.chevron_right),
                  onTap: _pickEndTime,
                ),
              ],
            ),
          ),
        ),
      ),
      actions: [
        TextButton(
          onPressed: _isSaving ? null : () => Navigator.pop(context),
          child: const Text('Cancel'),
        ),
        FilledButton(
          onPressed: _isSaving ? null : _save,
          child: _isSaving
              ? const SizedBox(
                  height: 18,
                  width: 18,
                  child: CircularProgressIndicator(
                    strokeWidth: 2,
                    color: Colors.white,
                  ),
                )
              : Text(widget.session == null ? 'Schedule' : 'Save changes'),
        ),
      ],
    );
  }
}
