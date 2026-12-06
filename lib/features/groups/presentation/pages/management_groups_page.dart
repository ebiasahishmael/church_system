import 'dart:async';
import '../../printing/group_print_platform.dart';
import '../../printing/group_print_report.dart';
import '../../printing/group_print_service.dart';
import 'package:flutter/material.dart';
import 'package:supabase_flutter/supabase_flutter.dart';
import '../../../../core/theme/app_colors.dart';
import '../../data/management_groups_service.dart';

String _text(dynamic value, [String fallback = 'Not added']) {
  final text = value?.toString().trim() ?? '';
  return text.isEmpty ? fallback : text;
}

int _number(dynamic value) => int.tryParse(value?.toString() ?? '') ?? 0;
String _errorText(Object error) => error is PostgrestException
    ? error.message
    : 'We could not complete this request. Please try again.';
InputDecoration _searchDecoration(String hint) => InputDecoration(
  hintText: hint,
  prefixIcon: const Icon(Icons.search_rounded),
  counterText: '',
  filled: true,
  fillColor: const Color(0xFFF4F8FA),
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

class ManagementGroupsPage extends StatefulWidget {
  const ManagementGroupsPage({super.key});
  @override
  State<ManagementGroupsPage> createState() => _ManagementGroupsPageState();
}

class _ManagementGroupsPageState extends State<ManagementGroupsPage>
    with WidgetsBindingObserver {
  final _groupSearch = TextEditingController();
  final _memberSearch = TextEditingController();
  Timer? _timer, _debounce;
  List<Map<String, dynamic>> _groups = [];
  List<Map<String, dynamic>> _members = [];
  String? _selectedId, _error;
  String _scope = '';
  bool _canManage = false,
      _loading = true,
      _dialogOpen = false,
      _changing = false;
  bool _printing = false;
  int _page = 0, _total = 0, _request = 0;
  Map<String, dynamic>? get _selected =>
      _groups.where((g) => g['id'] == _selectedId).firstOrNull;
  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    _refresh();
    _startTimer();
  }

  void _startTimer() {
    _timer?.cancel();
    _timer = Timer.periodic(const Duration(minutes: 1), (_) {
      if (!_loading &&
          !_dialogOpen &&
          !_changing &&
          !_printing &&
          !(_debounce?.isActive ?? false)) {
        _refresh();
      }
    });
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.resumed) {
      if (!_dialogOpen && !_changing) _refresh();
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
    _groupSearch.dispose();
    _memberSearch.dispose();
    super.dispose();
  }

  Future<void> _refresh() async {
    final request = ++_request;
    final search = _memberSearch.text.trim();
    final page = _page;
    setState(() {
      _loading = true;
      _error = null;
    });
    try {
      final data = await ManagementGroupsService.loadGroups(
        _groupSearch.text.trim(),
      );
      if (!mounted || request != _request) return;
      final groups = List<Map<String, dynamic>>.from(data['groups'] as List);
      final selected =
          groups.where((g) => g['id'] == _selectedId).firstOrNull ??
          groups.firstOrNull;
      final id = selected?['id'] as String?;
      final nextPage = id == _selectedId ? page : 0;
      final members = id == null
          ? <String, dynamic>{'rows': [], 'total_count': 0}
          : await ManagementGroupsService.loadMembers(
              groupId: id,
              search: search,
              page: nextPage,
            );
      if (!mounted || request != _request) return;
      final total = _number(members['total_count']);
      if (nextPage > 0 && nextPage * 25 >= total) {
        _page = total == 0 ? 0 : (total - 1) ~/ 25;
        _refresh();
        return;
      }
      setState(() {
        _groups = groups;
        _selectedId = id;
        _page = nextPage;
        _scope = _text(data['scope'], 'Your branch');
        _canManage = data['can_manage_catalogue'] == true;
        _members = List<Map<String, dynamic>>.from(members['rows'] as List);
        _total = total;
        _loading = false;
      });
    } catch (error) {
      if (!mounted || request != _request) return;
      setState(() {
        _loading = false;
        _error = _errorText(error);
      });
    }
  }

  void _search() {
    _debounce?.cancel();
    _debounce = Timer(const Duration(milliseconds: 350), () {
      if (mounted) {
        _page = 0;
        _refresh();
      }
    });
  }

  Future<void> _editGroup([Map<String, dynamic>? group]) async {
    _dialogOpen = true;
    final saved = await showDialog<bool>(
      context: context,
      barrierDismissible: false,
      builder: (_) => _GroupEditor(group: group),
    );
    if (!mounted) return;
    _dialogOpen = false;
    if (saved == true) {
      _groupSearch.clear();
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(group == null ? 'Group created.' : 'Group updated.'),
        ),
      );
      _refresh();
    }
  }

  Future<void> _deleteGroup() async {
    final group = _selected;
    if (group == null || !_canManage || _changing) return;
    _dialogOpen = true;
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        title: const Text('Delete group?'),
        content: Text(
          'Permanently delete ${_text(group['name'])} from all branches? All memberships in this group will be removed. Member profiles and other groups will be kept. This cannot be undone.',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(dialogContext, false),
            child: const Text('Cancel'),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(dialogContext, true),
            style: FilledButton.styleFrom(backgroundColor: Colors.red),
            child: const Text('Delete group'),
          ),
        ],
      ),
    );
    if (!mounted) return;
    _dialogOpen = false;
    if (confirmed != true) return;
    setState(() => _changing = true);
    try {
      await ManagementGroupsService.deleteGroup(group);
      if (!mounted) return;
      _selectedId = null;
      _page = 0;
      _memberSearch.clear();
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('Group deleted. Member profiles have been kept.'),
        ),
      );
      _refresh();
    } catch (error) {
      if (mounted) {
        ScaffoldMessenger.of(
          context,
        ).showSnackBar(SnackBar(content: Text(_errorText(error))));
      }
    } finally {
      if (mounted) setState(() => _changing = false);
    }
  }

  Future<void> _printMembers() async {
    final group = _selected;
    if (group == null ||
        _printing ||
        _loading ||
        _changing ||
        (_debounce?.isActive ?? false)) {
      return;
    }
    final window = openGroupPrintWindow();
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
    final id = group['id'] as String;
    final name = _text(group['name']);
    final scope = _scope;
    final search = _memberSearch.text.trim();
    setState(() => _printing = true);
    try {
      final rows = await loadGroupPrintRows(
        function: 'get_management_group_members',
        params: {'p_group_id': id, 'p_search': search, 'p_available': false},
        cancelled: () => !mounted || window.isClosed,
      );
      if (!mounted || window.isClosed) return;
      window.render(
        buildGroupPrintReport(
          rows,
          groupName: name,
          scope: scope,
          search: search,
        ),
      );
    } catch (error) {
      window.error(
        'Could not prepare the complete group member list. Please close this window and try again.',
      );
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            content: Text(
              'Could not prepare the group report. Please try again.',
            ),
          ),
        );
      }
    } finally {
      if (mounted) setState(() => _printing = false);
    }
  }

  Future<void> _addMembers() async {
    final group = _selected;
    if (group == null) return;
    _dialogOpen = true;
    await showDialog<void>(
      context: context,
      builder: (_) => _MemberPicker(
        groupId: group['id'] as String,
        groupName: _text(group['name']),
      ),
    );
    if (!mounted) return;
    _dialogOpen = false;
    _refresh();
  }

  Future<void> _remove(Map<String, dynamic> member) async {
    final group = _selected;
    if (group == null) return;
    _dialogOpen = true;
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        title: const Text('Remove from group?'),
        content: Text(
          'Remove ${_text(member['full_name'])} from ${_text(group['name'])}? Their member profile will be kept.',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(dialogContext, false),
            child: const Text('Cancel'),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(dialogContext, true),
            child: const Text('Remove'),
          ),
        ],
      ),
    );
    if (!mounted) return;
    _dialogOpen = false;
    if (confirmed != true) return;
    setState(() => _changing = true);
    try {
      await ManagementGroupsService.setMembership(
        groupId: group['id'] as String,
        member: member,
        add: false,
      );
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Member removed from the group.')),
      );
      _refresh();
    } catch (error) {
      if (mounted) {
        ScaffoldMessenger.of(
          context,
        ).showSnackBar(SnackBar(content: Text(_errorText(error))));
      }
    } finally {
      if (mounted) setState(() => _changing = false);
    }
  }

  Widget _groupList() => _panel(
    Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        const Text(
          'Church groups',
          style: TextStyle(fontSize: 18, fontWeight: FontWeight.w700),
        ),
        const SizedBox(height: 16),
        TextField(
          controller: _groupSearch,
          enabled: !_changing,
          maxLength: 100,
          decoration: _searchDecoration('Search groups'),
          onChanged: (_) => _search(),
          onSubmitted: (_) {
            _debounce?.cancel();
            _page = 0;
            _refresh();
          },
        ),
        const SizedBox(height: 14),
        if (_groups.isEmpty && !_loading)
          const Padding(
            padding: EdgeInsets.all(16),
            child: Text('No groups match this search.'),
          ),
        SizedBox(
          height: _groups.length > 6 ? 480 : (_groups.length * 76).toDouble(),
          child: ListView.separated(
            primary: false,
            itemCount: _groups.length,
            separatorBuilder: (_, _) => const SizedBox(height: 6),
            itemBuilder: (context, index) {
              final group = _groups[index];
              final selected = group['id'] == _selectedId;
              return Material(
                color: selected ? const Color(0xFFEAF6FB) : Colors.transparent,
                borderRadius: BorderRadius.circular(14),
                child: ListTile(
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(14),
                  ),
                  leading: Icon(
                    Icons.groups_outlined,
                    color: selected
                        ? AppColors.primaryBlue
                        : AppColors.mutedText,
                  ),
                  title: Text(
                    _text(group['name']),
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(
                      fontWeight: selected ? FontWeight.w700 : FontWeight.w500,
                    ),
                  ),
                  subtitle: Text(
                    '${group['member_count']} members · $_scope',
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                  ),
                  onTap: _changing
                      ? null
                      : () {
                          _debounce?.cancel();
                          _memberSearch.clear();
                          _selectedId = group['id'] as String;
                          _page = 0;
                          _refresh();
                        },
                ),
              );
            },
          ),
        ),
      ],
    ),
  );
  Widget _membershipPanel() {
    final group = _selected;
    if (group == null) {
      return _panel(
        const Padding(
          padding: EdgeInsets.all(32),
          child: Text('Select a group to view its members.'),
        ),
      );
    }
    return _panel(
      Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Wrap(
            alignment: WrapAlignment.spaceBetween,
            spacing: 16,
            runSpacing: 12,
            crossAxisAlignment: WrapCrossAlignment.center,
            children: [
              Text(
                _text(group['name']),
                style: const TextStyle(
                  fontSize: 23,
                  fontWeight: FontWeight.w700,
                  color: AppColors.darkText,
                ),
              ),
              Wrap(
                spacing: 8,
                runSpacing: 8,
                //Added crossAxisAlignment to center the buttons vertically
                crossAxisAlignment: WrapCrossAlignment.center,
                children: [
                  if (_canManage)
                    OutlinedButton.icon(
                      onPressed: _loading || _changing
                          ? null
                          : () => _editGroup(group),
                      icon: const Icon(Icons.edit_outlined),
                      label: const Text('Edit group'),
                      style: OutlinedButton.styleFrom(
                        minimumSize: const Size(0, 44),
                        padding: const EdgeInsets.symmetric(horizontal: 18),
                        tapTargetSize: MaterialTapTargetSize.shrinkWrap,
                      ),
                    ),
                  if (_canManage)
                    TextButton.icon(
                      onPressed: _loading || _changing || _printing
                          ? null
                          : _deleteGroup,
                      icon: const Icon(Icons.delete_outline),
                      label: const Text('Delete group'),
                      style: TextButton.styleFrom(
                        foregroundColor: Colors.red,
                        backgroundColor: const Color(0xFFFFF1F1),
                        minimumSize: const Size(0, 44),
                        padding: const EdgeInsets.symmetric(horizontal: 18),
                        tapTargetSize: MaterialTapTargetSize.shrinkWrap,
                        shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(14),
                        ),
                      ),
                    ),
                  OutlinedButton.icon(
                    onPressed:
                        _loading ||
                            _changing ||
                            _printing ||
                            _error != null ||
                            (_debounce?.isActive ?? false)
                        ? null
                        : _printMembers,
                    icon: const Icon(Icons.print_outlined),
                    label: Text(_printing ? 'Preparing…' : 'Print members'),
                    style: OutlinedButton.styleFrom(
                      minimumSize: const Size(0, 44),
                      padding: const EdgeInsets.symmetric(horizontal: 18),
                      tapTargetSize: MaterialTapTargetSize.shrinkWrap,
                    ),
                  ),
                  FilledButton.icon(
                    onPressed: _loading || _changing ? null : _addMembers,
                    icon: const Icon(Icons.person_add_alt_outlined),
                    label: const Text('Add members'),
                    style: FilledButton.styleFrom(
                      minimumSize: const Size(0, 44),
                      padding: const EdgeInsets.symmetric(horizontal: 18),
                      tapTargetSize: MaterialTapTargetSize.shrinkWrap,
                    ),
                  ),
                ],
              ),
            ],
          ),
          const SizedBox(height: 10),
          if (_text(group['description'], '').isNotEmpty)
            Padding(
              padding: const EdgeInsets.only(bottom: 10),
              child: Text(
                _text(group['description']),
                style: const TextStyle(color: AppColors.mutedText, height: 1.5),
              ),
            ),
          Text(
            '$_scope · Members update automatically every minute.',
            style: const TextStyle(color: AppColors.mutedText, fontSize: 12),
          ),
          const SizedBox(height: 20),
          TextField(
            controller: _memberSearch,
            enabled: !_changing,
            maxLength: 100,
            decoration: _searchDecoration(
              'Search name, phone, email or branch',
            ),
            onChanged: (_) => _search(),
            onSubmitted: (_) {
              _debounce?.cancel();
              _page = 0;
              _refresh();
            },
          ),
          const SizedBox(height: 18),
          Text(
            '$_total ${_total == 1 ? 'member' : 'members'} found',
            style: const TextStyle(color: AppColors.mutedText, fontSize: 12),
          ),
          const SizedBox(height: 12),
          _MemberRows(
            rows: _members,
            busy: _changing || _loading,
            add: false,
            onAction: _remove,
          ),
          if (_members.isEmpty && !_loading)
            const Padding(
              padding: EdgeInsets.symmetric(vertical: 32),
              child: Text(
                'No members match this group and search.',
                textAlign: TextAlign.center,
              ),
            ),
          const SizedBox(height: 16),
          _PageButtons(
            page: _page,
            total: _total,
            busy: _loading || _changing,
            onChanged: (page) {
              _page = page;
              _refresh();
            },
          ),
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context) => LayoutBuilder(
    builder: (context, constraints) => ListView(
      padding: EdgeInsets.all(constraints.maxWidth < 600 ? 20 : 32),
      children: [
        Wrap(
          alignment: WrapAlignment.spaceBetween,
          spacing: 16,
          runSpacing: 12,
          children: [
            const Text(
              'Ministries & Groups',
              style: TextStyle(
                fontSize: 28,
                fontWeight: FontWeight.w700,
                color: AppColors.darkText,
              ),
            ),
            if (_canManage)
              FilledButton.icon(
                onPressed: _loading || _changing ? null : () => _editGroup(),
                icon: const Icon(Icons.add),
                label: const Text('Create group'),
              ),
          ],
        ),
        const SizedBox(height: 10),
        const Text(
          'Connect members with their church community.',
          style: TextStyle(color: AppColors.mutedText),
        ),
        const SizedBox(height: 24),
        if (_loading)
          const Padding(
            padding: EdgeInsets.only(bottom: 16),
            child: LinearProgressIndicator(),
          ),
        if (_error != null)
          Padding(
            padding: const EdgeInsets.only(bottom: 16),
            child: Wrap(
              spacing: 12,
              children: [
                Text(_error!, style: const TextStyle(color: Colors.red)),
                TextButton(onPressed: _refresh, child: const Text('Try again')),
              ],
            ),
          ),
        if (_error == null && constraints.maxWidth >= 1100)
          Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              SizedBox(width: 320, child: _groupList()),
              const SizedBox(width: 24),
              Expanded(child: _membershipPanel()),
            ],
          )
        else if (_error == null) ...[
          _groupList(),
          const SizedBox(height: 20),
          _membershipPanel(),
        ],
      ],
    ),
  );
}

class _GroupEditor extends StatefulWidget {
  const _GroupEditor({this.group});
  final Map<String, dynamic>? group;
  @override
  State<_GroupEditor> createState() => _GroupEditorState();
}

class _GroupEditorState extends State<_GroupEditor> {
  final _form = GlobalKey<FormState>();
  late final TextEditingController _name, _description;
  bool _saving = false;
  String? _error;
  @override
  void initState() {
    super.initState();
    _name = TextEditingController(text: widget.group?['name'] as String? ?? '');
    _description = TextEditingController(
      text: widget.group?['description'] as String? ?? '',
    );
  }

  @override
  void dispose() {
    _name.dispose();
    _description.dispose();
    super.dispose();
  }

  Future<void> _save() async {
    if (_saving || !_form.currentState!.validate()) return;
    setState(() {
      _saving = true;
      _error = null;
    });
    try {
      await ManagementGroupsService.saveGroup(
        name: _name.text.trim(),
        description: _description.text.trim(),
        existing: widget.group,
      );
      if (mounted) Navigator.pop(context, true);
    } catch (error) {
      if (mounted) setState(() => _error = _errorText(error));
    } finally {
      if (mounted) setState(() => _saving = false);
    }
  }

  @override
  Widget build(BuildContext context) => PopScope(
    canPop: !_saving,
    child: AlertDialog(
      title: Text(widget.group == null ? 'Create group' : 'Edit group'),
      content: SizedBox(
        width: 480,
        child: SingleChildScrollView(
          child: Form(
            key: _form,
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                const Text(
                  'Group names and descriptions are shared across all branches.',
                  style: TextStyle(color: AppColors.mutedText),
                ),
                const SizedBox(height: 18),
                TextFormField(
                  controller: _name,
                  enabled: !_saving,
                  autofocus: true,
                  maxLength: 100,
                  textCapitalization: TextCapitalization.words,
                  decoration: const InputDecoration(labelText: 'Group name'),
                  validator: (v) => (v?.trim().length ?? 0) < 2
                      ? 'Enter a group name with at least two characters.'
                      : null,
                ),
                const SizedBox(height: 12),
                TextFormField(
                  controller: _description,
                  enabled: !_saving,
                  maxLength: 2000,
                  minLines: 3,
                  maxLines: 5,
                  decoration: const InputDecoration(
                    labelText: 'Description (optional)',
                  ),
                ),
                if (_error != null)
                  Text(_error!, style: const TextStyle(color: Colors.red)),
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
        FilledButton(
          onPressed: _saving ? null : _save,
          child: Text(_saving ? 'Saving…' : 'Save group'),
        ),
      ],
    ),
  );
}

class _MemberPicker extends StatefulWidget {
  const _MemberPicker({required this.groupId, required this.groupName});
  final String groupId, groupName;
  @override
  State<_MemberPicker> createState() => _MemberPickerState();
}

class _MemberPickerState extends State<_MemberPicker> {
  final _search = TextEditingController();
  Timer? _debounce;
  int _request = 0, _page = 0, _total = 0;
  bool _loading = true, _saving = false;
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
      final data = await ManagementGroupsService.loadMembers(
        groupId: widget.groupId,
        search: _search.text.trim(),
        page: _page,
        available: true,
      );
      if (!mounted || request != _request) return;
      final total = _number(data['total_count']);
      if (_page > 0 && _page * 25 >= total) {
        _page = total == 0 ? 0 : (total - 1) ~/ 25;
        _load();
        return;
      }
      setState(() {
        _rows = List<Map<String, dynamic>>.from(data['rows'] as List);
        _total = total;
        _loading = false;
      });
    } catch (error) {
      if (mounted && request == _request) {
        setState(() {
          _error = _errorText(error);
          _loading = false;
        });
      }
    }
  }

  Future<void> _add(Map<String, dynamic> member) async {
    _debounce?.cancel();
    setState(() => _saving = true);
    try {
      await ManagementGroupsService.setMembership(
        groupId: widget.groupId,
        member: member,
        add: true,
      );
      if (!mounted) return;
      _load();
    } catch (error) {
      if (mounted) setState(() => _error = _errorText(error));
    } finally {
      if (mounted) setState(() => _saving = false);
    }
  }

  @override
  Widget build(BuildContext context) => PopScope(
    canPop: !_saving,
    child: AlertDialog(
      title: Text('Add members to ${widget.groupName}'),
      content: SizedBox(
        width: 1000,
        height: 520,
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            const Text(
              'Only members you are authorised to manage are listed. Existing group members are excluded.',
              style: TextStyle(color: AppColors.mutedText, fontSize: 12),
            ),
            const SizedBox(height: 16),
            TextField(
              controller: _search,
              enabled: !_saving,
              maxLength: 100,
              decoration: _searchDecoration(
                'Search name, phone, email or branch',
              ),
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
            const SizedBox(height: 12),
            if (_loading) const LinearProgressIndicator(),
            if (_error != null)
              Wrap(
                spacing: 8,
                children: [
                  Text(_error!, style: const TextStyle(color: Colors.red)),
                  TextButton(onPressed: _load, child: const Text('Try again')),
                ],
              ),
            Expanded(
              child: SingleChildScrollView(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    _MemberRows(
                      rows: _rows,
                      busy: _loading || _saving,
                      add: true,
                      onAction: _add,
                    ),
                    if (_rows.isEmpty && !_loading)
                      const Padding(
                        padding: EdgeInsets.all(24),
                        child: Text('No available members match this search.'),
                      ),
                  ],
                ),
              ),
            ),
            _PageButtons(
              page: _page,
              total: _total,
              busy: _loading || _saving,
              onChanged: (page) {
                _page = page;
                _load();
              },
            ),
          ],
        ),
      ),
      actions: [
        TextButton(
          onPressed: _saving ? null : () => Navigator.pop(context),
          child: const Text('Done'),
        ),
      ],
    ),
  );
}

class _PageButtons extends StatelessWidget {
  const _PageButtons({
    required this.page,
    required this.total,
    required this.busy,
    required this.onChanged,
  });
  final int page, total;
  final bool busy;
  final ValueChanged<int> onChanged;
  @override
  Widget build(BuildContext context) => Wrap(
    spacing: 12,
    runSpacing: 8,
    crossAxisAlignment: WrapCrossAlignment.center,
    children: [
      OutlinedButton.icon(
        onPressed: busy || page == 0 ? null : () => onChanged(page - 1),
        icon: const Icon(Icons.chevron_left),
        label: const Text('Previous'),
      ),
      Text(
        'Page ${page + 1} · $total results',
        style: const TextStyle(color: AppColors.mutedText, fontSize: 12),
      ),
      OutlinedButton.icon(
        onPressed: busy || (page + 1) * 25 >= total
            ? null
            : () => onChanged(page + 1),
        icon: const Icon(Icons.chevron_right),
        label: const Text('Next'),
      ),
    ],
  );
}

class _MemberRows extends StatelessWidget {
  const _MemberRows({
    required this.rows,
    required this.busy,
    required this.add,
    required this.onAction,
  });
  final List<Map<String, dynamic>> rows;
  final bool busy, add;
  final ValueChanged<Map<String, dynamic>> onAction;
  Widget _button(Map<String, dynamic> row) => TextButton.icon(
    onPressed: busy ? null : () => onAction(row),
    icon: Icon(
      add ? Icons.person_add_alt_outlined : Icons.person_remove_outlined,
      size: 18,
    ),
    label: Text(add ? 'Add' : 'Remove'),
    style: TextButton.styleFrom(
      foregroundColor: add ? AppColors.primaryBlue : Colors.red,
    ),
  );
  Widget _cell(String value) => Padding(
    padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 16),
    child: Text(value, style: const TextStyle(fontSize: 13, height: 1.5)),
  );
  @override
  Widget build(BuildContext context) => LayoutBuilder(
    builder: (context, constraints) {
      if (constraints.maxWidth < 720) {
        return Column(
          children: rows
              .map(
                (row) => Padding(
                  padding: const EdgeInsets.only(bottom: 10),
                  child: Material(
                    color: const Color(0xFFF4F8FA),
                    borderRadius: BorderRadius.circular(14),
                    child: ListTile(
                      contentPadding: const EdgeInsets.all(14),
                      title: Text(
                        _text(row['full_name']),
                        style: const TextStyle(fontWeight: FontWeight.w700),
                      ),
                      subtitle: Text(
                        '${_text(row['branch_name'])}\n${_text(row['phone'])} · ${_text(row['email'])}\n${row['record_source'] == 'manual' ? 'Manual registration' : 'App member'}',
                      ),
                      trailing: _button(row),
                    ),
                  ),
                ),
              )
              .toList(),
        );
      }
      return Table(
        columnWidths: const {
          0: FlexColumnWidth(2),
          1: FlexColumnWidth(1.3),
          2: FlexColumnWidth(1.3),
          3: FlexColumnWidth(1.8),
          4: FixedColumnWidth(110),
        },
        defaultVerticalAlignment: TableCellVerticalAlignment.middle,
        border: const TableBorder(
          horizontalInside: BorderSide(color: Color(0xFFE4EDF2)),
        ),
        children: [
          TableRow(
            decoration: const BoxDecoration(color: Color(0xFFF4F8FA)),
            children: [
              'Member',
              'Branch',
              'Phone',
              'Email',
              '',
            ].map(_cell).toList(),
          ),
          for (final row in rows)
            TableRow(
              children: [
                _cell(
                  '${_text(row['full_name'])}\n${row['record_source'] == 'manual' ? 'Manual registration' : 'App member'}',
                ),
                _cell(_text(row['branch_name'])),
                _cell(_text(row['phone'])),
                _cell(_text(row['email'])),
                _button(row),
              ],
            ),
        ],
      );
    },
  );
}
