import 'package:flutter/material.dart';
import '../../data/pastoral_service.dart';
import 'pastoral_ui.dart';
import 'pastoral_member_picker.dart';

class PastoralCaseDialog extends StatefulWidget {
  const PastoralCaseDialog({
    super.key,
    required this.options,
    this.record,
    this.initialBranch,
  });
  final Map<String, dynamic> options;
  final Map<String, dynamic>? record;
  final String? initialBranch;
  @override
  State<PastoralCaseDialog> createState() => _PastoralCaseDialogState();
}

class _PastoralCaseDialogState extends State<PastoralCaseDialog> {
  final _form = GlobalKey<FormState>();
  late final TextEditingController _title, _name, _phone, _notes;
  String? _branch, _assignee, _memberId, _memberSource, _error;
  String _type = 'prayer', _status = 'open', _priority = 'normal';
  DateTime? _due;
  bool _saving = false;
  List<Map<String, dynamic>> get _branches =>
      List<Map<String, dynamic>>.from(widget.options['branches'] as List);
  List<Map<String, dynamic>> get _pastors =>
      List<Map<String, dynamic>>.from(widget.options['pastors'] as List)
          .where((p) => p['branch_id'] == _branch || p['role'] == 'super_admin')
          .toList();
  @override
  void initState() {
    super.initState();
    final r = widget.record;
    _title = TextEditingController(text: r?['title'] as String? ?? '');
    _name = TextEditingController(text: r?['contact_name'] as String? ?? '');
    _phone = TextEditingController(text: r?['contact_phone'] as String? ?? '');
    _notes = TextEditingController(text: r?['notes'] as String? ?? '');
    _branch =
        r?['branch_id'] as String? ??
        widget.initialBranch ??
        (_branches.length == 1 ? _branches.first['id'] as String : null);
    _assignee = r?['assigned_pastor_id'] as String?;
    _due = DateTime.tryParse(r?['due_date']?.toString() ?? '');
    _type = r?['case_type'] as String? ?? 'prayer';
    _status = r?['status'] as String? ?? 'open';
    _priority = r?['priority'] as String? ?? 'normal';
    _memberId = r?['member_id'] as String? ?? r?['manual_member_id'] as String?;
    _memberSource = r?['member_id'] != null
        ? 'app'
        : r?['manual_member_id'] != null
        ? 'manual'
        : null;
  }

  @override
  void dispose() {
    _title.dispose();
    _name.dispose();
    _phone.dispose();
    _notes.dispose();
    super.dispose();
  }

  Future<void> _chooseMember() async {
    if (_branch == null) return;
    final member = await showDialog<Map<String, dynamic>>(
      context: context,
      builder: (_) => PastoralMemberPicker(branch: _branch!),
    );
    if (!mounted || member == null) return;
    setState(() {
      _memberId = member['id'] as String;
      _memberSource = member['record_source'] as String;
      _name.text = careText(member['full_name'], 'Church member');
      _phone.text = member['phone'] as String? ?? '';
    });
  }

  Future<void> _chooseDate() async {
    final now = DateTime.now().toUtc();
    final due = _due ?? now;
    final picked = await showDatePicker(
      context: context,
      initialDate: DateTime(due.year, due.month, due.day),
      firstDate: DateTime(1900),
      lastDate: DateTime(2100, 12, 31),
    );
    if (mounted && picked != null) setState(() => _due = picked);
  }

  Future<void> _save() async {
    if (_saving) return;
    final errors = _form.currentState!.validateGranularly();
    if (errors.isNotEmpty) {
      await Scrollable.ensureVisible(
        errors.first.context,
        duration: const Duration(milliseconds: 250),
        alignment: 0.15,
      );
      return;
    }
    setState(() {
      _saving = true;
      _error = null;
    });
    try {
      await PastoralService.save({
        'branch_id': _branch,
        'case_type': _type,
        'title': _title.text.trim(),
        'contact_name': _name.text.trim(),
        'contact_phone': _phone.text.trim(),
        'member_source': _memberSource,
        'member_id': _memberId,
        'notes': _notes.text.trim(),
        'status': _status,
        'priority': _priority,
        'due_date': _due == null ? null : careDateKey(_due!),
        'assigned_pastor_id': _assignee,
      }, widget.record);
      if (mounted) Navigator.pop(context, true);
    } catch (error) {
      if (mounted) setState(() => _error = careError(error));
    } finally {
      if (mounted) setState(() => _saving = false);
    }
  }

  Widget _select(
    String label,
    String? value,
    Map<String, String> options,
    ValueChanged<String?> change, {
    bool required = false,
    bool enabled = true,
  }) => DropdownButtonFormField<String>(
    key: ValueKey('$label-$value-${options.keys.join(',')}'),
    initialValue: value,
    isExpanded: true,
    decoration: careDecoration(label),
    items: options.entries
        .map(
          (e) => DropdownMenuItem(
            value: e.key,
            child: Text(e.value, overflow: TextOverflow.ellipsis),
          ),
        )
        .toList(),
    validator: required
        ? (v) => v == null || v.isEmpty ? 'Please select $label.' : null
        : null,
    onChanged: _saving || !enabled ? null : change,
  );
  @override
  Widget build(BuildContext context) {
    final pastors = {
      for (final p in _pastors) p['id'] as String: careText(p['name']),
    };
    if (_assignee != null && !pastors.containsKey(_assignee)) {
      pastors[_assignee!] =
          '${careText(widget.record?['assigned_name'], 'Previous assignee')} (check assignment)';
    }
    return PopScope(
      canPop: !_saving,
      child: AlertDialog(
        title: Text(
          widget.record == null
              ? 'New pastoral care record'
              : 'Edit pastoral care record',
        ),
        content: SizedBox(
          width: 680,
          child: SingleChildScrollView(
            child: Form(
              key: _form,
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                mainAxisSize: MainAxisSize.min,
                children: [
                  const Text(
                    'Private pastoral information · only authorised pastors and super admins can access this record.',
                    style: TextStyle(fontSize: 12, color: Colors.blueGrey),
                  ),
                  const SizedBox(height: 20),
                  _select(
                    'Branch',
                    _branch,
                    {
                      for (final b in _branches)
                        b['id'] as String: b['name'] as String,
                    },
                    (value) {
                      setState(() {
                        _branch = value;
                        _assignee = null;
                        _memberId = null;
                        _memberSource = null;
                        _name.clear();
                        _phone.clear();
                      });
                    },
                    required: true,
                    enabled: widget.record == null,
                  ),
                  const SizedBox(height: 16),
                  _select(
                    'Care type',
                    _type,
                    careTypes,
                    (v) => setState(() => _type = v!),
                    required: true,
                  ),
                  const SizedBox(height: 16),
                  TextFormField(
                    controller: _title,
                    enabled: !_saving,
                    maxLength: 150,
                    decoration: careDecoration('Title'),
                    textCapitalization: TextCapitalization.sentences,
                    validator: (v) => (v?.trim().length ?? 0) < 2
                        ? 'Please enter a title with at least two characters.'
                        : null,
                  ),
                  const SizedBox(height: 16),
                  Wrap(
                    spacing: 12,
                    runSpacing: 8,
                    children: [
                      OutlinedButton.icon(
                        onPressed: _saving || _branch == null
                            ? null
                            : _chooseMember,
                        icon: const Icon(Icons.person_search_outlined),
                        label: const Text('Select registered member'),
                      ),
                      if (_memberId != null)
                        TextButton(
                          onPressed: _saving
                              ? null
                              : () => setState(() {
                                  _memberId = null;
                                  _memberSource = null;
                                }),
                          child: const Text('Enter contact manually'),
                        ),
                    ],
                  ),
                  const SizedBox(height: 12),
                  TextFormField(
                    controller: _name,
                    enabled: !_saving && _memberId == null,
                    maxLength: 150,
                    decoration: careDecoration('Person / contact name'),
                    textCapitalization: TextCapitalization.words,
                    validator: (v) => (v?.trim().length ?? 0) < 2
                        ? 'Please enter the person’s name.'
                        : null,
                  ),
                  const SizedBox(height: 16),
                  TextFormField(
                    controller: _phone,
                    enabled: !_saving && _memberId == null,
                    maxLength: 40,
                    keyboardType: TextInputType.phone,
                    decoration: careDecoration('Phone (optional)'),
                  ),
                  const SizedBox(height: 16),
                  _select(
                    'Assigned pastor / super admin',
                    _assignee ?? '',
                    {'': 'Unassigned', ...pastors},
                    (v) => setState(() => _assignee = v == '' ? null : v),
                  ),
                  const SizedBox(height: 16),
                  _select(
                    'Status',
                    _status,
                    careStatuses,
                    (v) => setState(() => _status = v!),
                  ),
                  const SizedBox(height: 16),
                  _select('Priority', _priority, const {
                    'normal': 'Normal',
                    'urgent': 'Urgent',
                  }, (v) => setState(() => _priority = v!)),
                  const SizedBox(height: 16),
                  Wrap(
                    spacing: 12,
                    runSpacing: 8,
                    crossAxisAlignment: WrapCrossAlignment.center,
                    children: [
                      OutlinedButton.icon(
                        onPressed: _saving ? null : _chooseDate,
                        icon: const Icon(Icons.calendar_today_outlined),
                        label: Text(
                          _due == null
                              ? 'Select due date (optional)'
                              : careDate(careDateKey(_due!)),
                        ),
                      ),
                      if (_due != null)
                        TextButton(
                          onPressed: _saving
                              ? null
                              : () => setState(() => _due = null),
                          child: const Text('Clear date'),
                        ),
                    ],
                  ),
                  const SizedBox(height: 16),
                  TextFormField(
                    controller: _notes,
                    enabled: !_saving,
                    minLines: 5,
                    maxLines: 10,
                    maxLength: 10000,
                    decoration: careDecoration(
                      'Care notes / visit outcome (optional)',
                    ),
                    textCapitalization: TextCapitalization.sentences,
                  ),
                  if (_error != null)
                    Padding(
                      padding: const EdgeInsets.only(top: 12),
                      child: SelectableText(
                        _error!,
                        style: const TextStyle(color: Colors.red),
                      ),
                    ),
                ],
              ),
            ),
          ),
        ),
        actions: [
          TextButton(
            onPressed: _saving ? null : () => Navigator.pop(context, false),
            child: const Text('Cancel'),
          ),
          FilledButton.icon(
            onPressed: _saving ? null : _save,
            icon: const Icon(Icons.check),
            label: Text(_saving ? 'Saving…' : 'Save record'),
          ),
        ],
      ),
    );
  }
}
