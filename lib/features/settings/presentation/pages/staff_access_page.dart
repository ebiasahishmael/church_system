import 'package:flutter/material.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import '../../../../core/theme/app_colors.dart';

class StaffAccessPage extends StatefulWidget {
  const StaffAccessPage({super.key});

  @override
  State<StaffAccessPage> createState() => _StaffAccessPageState();
}

class _StaffAccessPageState extends State<StaffAccessPage> {
  final _searchController = TextEditingController();
  final _client = Supabase.instance.client;

  late Future<List<Map<String, dynamic>>> _branchesFuture;

  List<Map<String, dynamic>> _results = [];
  Map<String, dynamic>? _selectedAccount;

  String _selectedRole = 'member';
  String? _selectedBranch;
  String? _error;

  bool _searching = false;
  bool _saving = false;
  bool _hasSearched = false;

  static const _roles = {
    'member': 'Member — no management access',
    'admin': 'Administrator',
    'branch_admin': 'Branch administrator',
    'pastor': 'Pastor',
    'finance_officer': 'Finance officer',
    'attendance_officer': 'Attendance & Communication officer',
    'super_admin': 'Super administrator',
  };

  @override
  void initState() {
    super.initState();
    _branchesFuture = _loadBranches();
  }

  Future<List<Map<String, dynamic>>> _loadBranches() async {
    final rows = await _client
        .from('branches')
        .select('id, name')
        .order('name');

    return List<Map<String, dynamic>>.from(rows);
  }

  @override
  void dispose() {
    _searchController.dispose();
    super.dispose();
  }

  Future<void> _search() async {
    if (_searching || _saving) return;

    final search = _searchController.text.trim();

    if (search.length < 2) {
      setState(() {
        _error = 'Enter at least two characters.';
      });
      return;
    }

    setState(() {
      _searching = true;
      _error = null;
      _selectedAccount = null;
      _results = [];
    });

    try {
      final response = await _client.rpc(
        'search_staff_accounts',
        params: {'p_search': search},
      );

      if (!mounted) return;

      setState(() {
        _results = List<Map<String, dynamic>>.from(response as List);
        _hasSearched = true;
      });
    } on PostgrestException catch (error) {
      if (!mounted) return;
      setState(() => _error = error.message);
    } catch (_) {
      if (!mounted) return;
      setState(() => _error = 'Could not search accounts. Please try again.');
    } finally {
      if (mounted) {
        setState(() => _searching = false);
      }
    }
  }

  void _selectAccount(Map<String, dynamic> account) {
    setState(() {
      _selectedAccount = account;
      _selectedRole = account['role'] as String? ?? 'member';
      _selectedBranch = account['home_branch_id'] as String?;
      _error = null;
    });
  }

  Future<void> _save() async {
    final account = _selectedAccount;
    if (account == null || _saving) return;

    if (_selectedRole != 'member' &&
        _selectedRole != 'super_admin' &&
        _selectedBranch == null) {
      setState(() {
        _error = 'Select a branch for this staff account.';
      });
      return;
    }

    final confirmed = await showDialog<bool>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        title: const Text('Update staff access?'),
        content: Text(
          'Assign ${_roles[_selectedRole]} to '
          '${account['full_name']}?',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(dialogContext, false),
            child: const Text('Cancel'),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(dialogContext, true),
            child: const Text('Save access'),
          ),
        ],
      ),
    );

    if (confirmed != true || !mounted) return;

    setState(() {
      _saving = true;
      _error = null;
    });

    try {
      await _client.rpc(
        'set_staff_access',
        params: {
          'p_user_id': account['id'],
          'p_role': _selectedRole,
          'p_branch_id': _selectedBranch,
        },
      );

      if (!mounted) return;

      final updated = <String, dynamic>{
        ...account,
        'role': _selectedRole,
        'home_branch_id': _selectedBranch,
      };

      setState(() {
        _selectedAccount = updated;
        _results = _results
            .map((item) => item['id'] == updated['id'] ? updated : item)
            .toList();
      });

      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Staff access updated successfully.')),
      );
    } on PostgrestException catch (error) {
      if (!mounted) return;
      setState(() => _error = error.message);
    } catch (_) {
      if (!mounted) return;
      setState(() => _error = 'Could not save access. Please try again.');
    } finally {
      if (mounted) {
        setState(() => _saving = false);
      }
    }
  }

  InputDecoration _decoration(String label) {
    return InputDecoration(
      labelText: label,
      filled: true,
      fillColor: Colors.white,
      border: OutlineInputBorder(borderRadius: BorderRadius.circular(14)),
    );
  }

  @override
  Widget build(BuildContext context) {
    final account = _selectedAccount;
    final isOwnAccount =
        account != null && account['id'] == _client.auth.currentUser?.id;
    final busy = _searching || _saving;

    return SingleChildScrollView(
      padding: const EdgeInsets.all(24),
      child: Align(
        alignment: Alignment.topLeft,
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 800),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Text(
                'Staff access',
                style: Theme.of(context).textTheme.headlineSmall,
              ),
              const SizedBox(height: 8),
              const Text(
                'Find an existing member account and assign its management role.',
                style: TextStyle(color: AppColors.mutedText),
              ),
              const SizedBox(height: 24),
              TextField(
                controller: _searchController,
                enabled: !busy,
                textInputAction: TextInputAction.search,
                onSubmitted: (_) => _search(),
                decoration: _decoration(
                  'Search by name, email or phone',
                ).copyWith(prefixIcon: const Icon(Icons.search)),
              ),
              const SizedBox(height: 12),
              Align(
                alignment: Alignment.centerLeft,
                child: FilledButton.icon(
                  onPressed: busy ? null : _search,
                  icon: const Icon(Icons.search),
                  label: Text(_searching ? 'Searching...' : 'Search accounts'),
                ),
              ),
              if (_error != null)
                Padding(
                  padding: const EdgeInsets.symmetric(vertical: 12),
                  child: Text(
                    _error!,
                    style: const TextStyle(color: Colors.red),
                  ),
                ),
              const SizedBox(height: 16),
              if (_hasSearched && !_searching && _results.isEmpty)
                const Text(
                  'No matching accounts found. '
                  'The person must create an account first.',
                ),
              ..._results.map((item) {
                final role = item['role'] as String? ?? 'member';
                final selected = item['id'] == account?['id'];

                return Card(
                  color: selected ? const Color(0xFFEAF7FC) : Colors.white,
                  child: ListTile(
                    leading: const Icon(
                      Icons.person_outline,
                      color: AppColors.primaryBlue,
                    ),
                    title: Text(
                      item['full_name'] as String? ?? 'Church member',
                    ),
                    subtitle: Text(
                      [
                        item['email'] as String? ?? '',
                        item['phone'] as String? ?? '',
                        _roles[role] ?? role,
                      ].where((value) => value.trim().isNotEmpty).join('\n'),
                    ),
                    trailing: selected
                        ? const Icon(
                            Icons.check_circle,
                            color: AppColors.primaryBlue,
                          )
                        : const Icon(Icons.chevron_right),
                    onTap: busy ? null : () => _selectAccount(item),
                  ),
                );
              }),
              if (account != null) ...[
                const SizedBox(height: 24),
                Text(
                  'Access for ${account['full_name']}',
                  style: Theme.of(context).textTheme.titleLarge,
                ),
                const SizedBox(height: 16),
                if (isOwnAccount)
                  const Text(
                    'You cannot change your own access here.',
                    style: TextStyle(color: AppColors.mutedText),
                  )
                else ...[
                  DropdownButtonFormField<String>(
                    key: ValueKey('role-${account['id']}'),
                    initialValue: _selectedRole,
                    isExpanded: true,
                    decoration: _decoration('Account role'),
                    items: _roles.entries
                        .map(
                          (role) => DropdownMenuItem(
                            value: role.key,
                            child: Text(role.value),
                          ),
                        )
                        .toList(),
                    onChanged: busy
                        ? null
                        : (value) {
                            if (value != null) {
                              setState(() => _selectedRole = value);
                            }
                          },
                  ),
                  const SizedBox(height: 16),
                  FutureBuilder<List<Map<String, dynamic>>>(
                    future: _branchesFuture,
                    builder: (context, snapshot) {
                      if (snapshot.hasError) {
                        return TextButton(
                          onPressed: () {
                            setState(() {
                              _branchesFuture = _loadBranches();
                            });
                          },
                          child: const Text('Could not load branches. Retry'),
                        );
                      }

                      if (!snapshot.hasData) {
                        return const LinearProgressIndicator();
                      }

                      return DropdownButtonFormField<String>(
                        key: ValueKey('branch-${account['id']}'),
                        initialValue: _selectedBranch ?? 'none',
                        isExpanded: true,
                        decoration: _decoration('Home branch'),
                        items: [
                          const DropdownMenuItem(
                            value: 'none',
                            child: Text('No branch selected'),
                          ),
                          ...snapshot.data!.map(
                            (branch) => DropdownMenuItem(
                              value: branch['id'] as String,
                              child: Text(branch['name'] as String),
                            ),
                          ),
                        ],
                        onChanged: busy
                            ? null
                            : (value) {
                                setState(() {
                                  _selectedBranch = value == 'none'
                                      ? null
                                      : value;
                                });
                              },
                      );
                    },
                  ),
                  const SizedBox(height: 8),
                  const Text(
                    'Changing the home branch also changes the branch content '
                    'this person receives in the member app.',
                    style: TextStyle(color: AppColors.mutedText),
                  ),
                  const SizedBox(height: 20),
                  FilledButton.icon(
                    onPressed: busy ? null : _save,
                    icon: const Icon(Icons.save_outlined),
                    label: Text(_saving ? 'Saving...' : 'Save staff access'),
                  ),
                ],
              ],
            ],
          ),
        ),
      ),
    );
  }
}
