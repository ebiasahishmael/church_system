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

  @override
  void initState() {
    super.initState();
    _pageFuture = _loadPage();
  }

  Future<_SessionData> _loadPage() async {
    final supabase = Supabase.instance.client;

    final results = await Future.wait([
      supabase.from('branches').select('id, name').order('name'),
      supabase
          .from('service_sessions')
          .select('id, title, starts_at, ends_at, branches(name)')
          .gte('ends_at', DateTime.now().toUtc().toIso8601String())
          .order('starts_at'),
    ]);

    return _SessionData(
      branches: List<Map<String, dynamic>>.from(results[0]),
      sessions: List<Map<String, dynamic>>.from(results[1]),
    );
  }

  void _refresh() {
    setState(() {
      _pageFuture = _loadPage();
    });
  }

  Future<void> _openCreateSession(List<Map<String, dynamic>> branches) async {
    final created = await showDialog<bool>(
      context: context,
      builder: (_) => _CreateServiceSessionDialog(branches: branches),
    );

    if (created == true) {
      _refresh();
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
      floatingActionButton: FutureBuilder<_SessionData>(
        future: _pageFuture,
        builder: (context, snapshot) {
          final branches = snapshot.data?.branches ?? [];

          return FloatingActionButton.extended(
            onPressed: branches.isEmpty
                ? null
                : () => _openCreateSession(branches),
            backgroundColor: AppColors.primaryBlue,
            foregroundColor: Colors.white,
            icon: const Icon(Icons.add),
            label: const Text('Schedule service'),
          );
        },
      ),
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
              padding: const EdgeInsets.all(28),
              children: [
                const Text(
                  'Service sessions',
                  style: TextStyle(
                    color: Color(0xFF173042),
                    fontSize: 28,
                    fontWeight: FontWeight.w700,
                  ),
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
                if (sessions.isEmpty)
                  const Center(
                    child: Padding(
                      padding: EdgeInsets.all(40),
                      child: Text(
                        'No upcoming service sessions yet.',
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
                              ],
                            ),
                          ),
                        ],
                      ),
                    );
                  }),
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
  const _SessionData({required this.branches, required this.sessions});

  final List<Map<String, dynamic>> branches;
  final List<Map<String, dynamic>> sessions;
}

class _CreateServiceSessionDialog extends StatefulWidget {
  const _CreateServiceSessionDialog({required this.branches});

  final List<Map<String, dynamic>> branches;

  @override
  State<_CreateServiceSessionDialog> createState() =>
      _CreateServiceSessionDialogState();
}

class _CreateServiceSessionDialogState
    extends State<_CreateServiceSessionDialog> {
  final _formKey = GlobalKey<FormState>();
  final _titleController = TextEditingController();

  String? _branchId;
  DateTime _selectedDate = DateTime.now().toUtc();
  TimeOfDay _startTime = const TimeOfDay(hour: 7, minute: 0);
  TimeOfDay _endTime = const TimeOfDay(hour: 9, minute: 30);
  bool _isSaving = false;

  @override
  void dispose() {
    _titleController.dispose();
    super.dispose();
  }

  Future<void> _pickDate() async {
    final date = await showDatePicker(
      context: context,
      initialDate: _selectedDate,
      firstDate: DateTime.now().subtract(const Duration(days: 1)),
      lastDate: DateTime.now().add(const Duration(days: 730)),
    );

    if (date == null) return;

    setState(() {
      _selectedDate = date.toUtc();
    });
  }

  Future<void> _pickStartTime() async {
    final time = await showTimePicker(
      context: context,
      initialTime: _startTime,
    );

    if (time == null) return;

    setState(() {
      _startTime = time;
    });
  }

  Future<void> _pickEndTime() async {
    final time = await showTimePicker(context: context, initialTime: _endTime);

    if (time == null) return;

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

      await Supabase.instance.client.from('service_sessions').insert({
        'branch_id': _branchId,
        'title': _titleController.text.trim(),
        'starts_at': startsAt.toIso8601String(),
        'ends_at': endsAt.toIso8601String(),
      });

      if (!mounted) return;
      Navigator.pop(context, true);
    } on PostgrestException catch (error) {
      if (!mounted) return;

      ScaffoldMessenger.of(
        context,
      ).showSnackBar(SnackBar(content: Text(error.message)));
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
      title: const Text('Schedule service'),
      content: SizedBox(
        width: 420,
        child: Form(
          key: _formKey,
          child: SingleChildScrollView(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                DropdownButtonFormField<String>(
                  value: _branchId,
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
              : const Text('Schedule'),
        ),
      ],
    );
  }
}
