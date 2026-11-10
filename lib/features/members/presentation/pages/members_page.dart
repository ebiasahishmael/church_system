import 'package:flutter/material.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import '../../../../core/theme/app_colors.dart';

class MembersPage extends StatefulWidget {
  const MembersPage({super.key});

  @override
  State<MembersPage> createState() => _MembersPageState();
}

class _MembersPageState extends State<MembersPage> {
  final _searchController = TextEditingController();

  static const _pageSize = 25;

  late Future<List<Map<String, dynamic>>> _future;

  String _search = '';
  int _page = 0;

  @override
  void initState() {
    super.initState();
    _future = _load();
  }

  @override
  void dispose() {
    _searchController.dispose();
    super.dispose();
  }

  Future<List<Map<String, dynamic>>> _load() async {
    final client = Supabase.instance.client;

    final response = await client.rpc(
      'list_management_members',
      params: {
        'p_search': _search,
        'p_offset': _page * _pageSize,
        'p_limit': _pageSize,
      },
    );

    final members = List<Map<String, dynamic>>.from(response as List);

    return Future.wait(
      members.map((member) async {
        final data = Map<String, dynamic>.from(member);
        final path = data['avatar_path'] as String?;

        data['avatar_url'] = null;

        if (path != null && path.trim().isNotEmpty) {
          try {
            data['avatar_url'] = await client.storage
                .from('avatars')
                .createSignedUrl(path, 3600);
          } catch (_) {
            // Keep initials if the photo cannot be loaded.
          }
        }

        return data;
      }),
    );
  }

  void _applySearch() {
    FocusScope.of(context).unfocus();

    setState(() {
      _search = _searchController.text.trim();
      _page = 0;
      _future = _load();
    });
  }

  void _refresh() {
    setState(() {
      _future = _load();
    });
  }

  void _changePage(int page) {
    setState(() {
      _page = page;
      _future = _load();
    });
  }

  String _text(dynamic value, String fallback) {
    final text = value?.toString().trim() ?? '';
    return text.isEmpty ? fallback : text;
  }

  String _initials(String name) {
    final words = name.trim().split(RegExp(r'\s+'));

    return words
        .where((word) => word.isNotEmpty)
        .take(2)
        .map((word) => word.substring(0, 1).toUpperCase())
        .join();
  }

  String _category(dynamic value) {
    switch (value?.toString()) {
      case 'male':
        return 'Male';
      case 'female':
        return 'Female';
      case 'child':
        return 'Children';
      default:
        return 'Not added';
    }
  }

  List<Map<String, dynamic>> _dependants(Map<String, dynamic> member) {
    final value = member['dependants'];

    if (value is! List) return [];

    return value
        .whereType<Map>()
        .map((item) => Map<String, dynamic>.from(item))
        .toList();
  }

  Widget _detailField(String label, dynamic value) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          label,
          style: const TextStyle(color: AppColors.mutedText, fontSize: 12),
        ),
        const SizedBox(height: 6),
        Text(
          _text(value, 'Not added'),
          style: const TextStyle(
            color: AppColors.darkText,
            fontSize: 14,
            fontWeight: FontWeight.w500,
            height: 1.5,
          ),
        ),
      ],
    );
  }

  Widget _memberDetails(Map<String, dynamic> member) {
    final contacts = _dependants(member);

    return LayoutBuilder(
      builder: (context, constraints) {
        final columns = constraints.maxWidth >= 850
            ? 3
            : constraints.maxWidth >= 520
            ? 2
            : 1;

        final fieldWidth =
            (constraints.maxWidth - (columns - 1) * 24) / columns;

        return Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            const Divider(height: 1, color: Color(0xFFE4EDF2)),
            const SizedBox(height: 24),
            const Text(
              'Personal information',
              style: TextStyle(
                color: AppColors.darkText,
                fontSize: 15,
                fontWeight: FontWeight.w700,
              ),
            ),
            const SizedBox(height: 20),
            Wrap(
              spacing: 24,
              runSpacing: 24,
              children: [
                SizedBox(
                  width: fieldWidth,
                  child: _detailField('Email', member['email']),
                ),
                SizedBox(
                  width: fieldWidth,
                  child: _detailField(
                    'Date of birth',
                    _birthDate(member['date_of_birth']),
                  ),
                ),
                SizedBox(
                  width: fieldWidth,
                  child: _detailField('Day born', member['day_born']),
                ),
                SizedBox(
                  width: fieldWidth,
                  child: _detailField('Phone number', member['phone']),
                ),
                SizedBox(
                  width: fieldWidth,
                  child: _detailField('Branch', member['branch_name']),
                ),
                SizedBox(
                  width: fieldWidth,
                  child: _detailField(
                    'Gender',
                    _category(member['member_category']),
                  ),
                ),
                SizedBox(
                  width: fieldWidth,
                  child: _detailField(
                    'Marital status',
                    member['marital_status'],
                  ),
                ),
                SizedBox(
                  width: fieldWidth,
                  child: _detailField(
                    'Occupation / school',
                    member['occupation'],
                  ),
                ),
                SizedBox(
                  width: fieldWidth,
                  child: _detailField('Residence', member['residence']),
                ),
              ],
            ),
            const SizedBox(height: 28),
            const Divider(height: 1, color: Color(0xFFE4EDF2)),
            const SizedBox(height: 24),
            const Text(
              'Church groups',
              style: TextStyle(
                color: AppColors.darkText,
                fontSize: 15,
                fontWeight: FontWeight.w700,
              ),
            ),
            const SizedBox(height: 12),
            Text(
              _text(member['group_names'], 'No groups selected'),
              style: const TextStyle(
                color: AppColors.darkText,
                fontSize: 14,
                height: 1.6,
              ),
            ),
            const SizedBox(height: 28),
            const Divider(height: 1, color: Color(0xFFE4EDF2)),
            const SizedBox(height: 24),
            const Text(
              'Family & dependants',
              style: TextStyle(
                color: AppColors.darkText,
                fontSize: 15,
                fontWeight: FontWeight.w700,
              ),
            ),
            const SizedBox(height: 16),
            if (contacts.isEmpty)
              const Text(
                'No family contacts added.',
                style: TextStyle(color: AppColors.mutedText, fontSize: 13),
              )
            else
              Wrap(
                spacing: 24,
                runSpacing: 16,
                children: contacts.map((contact) {
                  return SizedBox(
                    width: fieldWidth,
                    child: Container(
                      padding: const EdgeInsets.all(16),
                      decoration: BoxDecoration(
                        color: const Color(0xFFF1F7FA),
                        borderRadius: BorderRadius.circular(14),
                      ),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            _text(contact['name'], 'Unnamed contact'),
                            style: const TextStyle(
                              color: AppColors.darkText,
                              fontSize: 14,
                              fontWeight: FontWeight.w700,
                            ),
                          ),
                          const SizedBox(height: 6),
                          Text(
                            _text(
                              contact['relationship'],
                              'Relationship not added',
                            ),
                            style: const TextStyle(
                              color: AppColors.mutedText,
                              fontSize: 12,
                            ),
                          ),
                          const SizedBox(height: 10),
                          Text(
                            _text(contact['phone'], 'Phone not added'),
                            style: const TextStyle(
                              color: AppColors.darkText,
                              fontSize: 13,
                            ),
                          ),
                        ],
                      ),
                    ),
                  );
                }).toList(),
              ),
            const SizedBox(height: 8),
          ],
        );
      },
    );
  }

  String _birthDate(dynamic value) {
    final date = DateTime.tryParse(value?.toString() ?? '');

    if (date == null) return 'Not added';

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

    return '${date.day} ${months[date.month - 1]} ${date.year}';
  }

  String _gender(dynamic value) {
    switch (value?.toString().toLowerCase()) {
      case 'male':
        return 'Male';
      case 'female':
        return 'Female';
      default:
        return 'Not recorded';
    }
  }

  Widget _summaryField(String label, dynamic value) {
    return Column(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          label,
          style: const TextStyle(color: AppColors.mutedText, fontSize: 11),
        ),
        const SizedBox(height: 6),
        Text(
          _text(value, 'Not added'),
          style: const TextStyle(
            color: AppColors.darkText,
            fontSize: 13,
            fontWeight: FontWeight.w500,
            height: 1.5,
          ),
        ),
      ],
    );
  }

  Widget _membersTable(List<Map<String, dynamic>> members) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        const Padding(
          padding: EdgeInsets.only(bottom: 14),
          child: Text(
            'Select a member to view their full details.',
            style: TextStyle(color: AppColors.mutedText, fontSize: 12),
          ),
        ),
        for (final member in members)
          Padding(
            padding: const EdgeInsets.only(bottom: 14),
            child: Material(
              color: Colors.white,
              clipBehavior: Clip.antiAlias,
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(18),
                side: const BorderSide(color: Color(0xFFE4EDF2)),
              ),
              child: ExpansionTile(
                key: PageStorageKey('member-${member['id']}'),
                tilePadding: const EdgeInsets.all(20),
                childrenPadding: const EdgeInsets.fromLTRB(20, 0, 20, 24),
                shape: const Border(),
                collapsedShape: const Border(),
                iconColor: AppColors.primaryBlue,
                collapsedIconColor: AppColors.mutedText,
                title: LayoutBuilder(
                  builder: (context, constraints) {
                    final singleRow = constraints.maxWidth >= 1100;

                    final columns = constraints.maxWidth >= 900
                        ? 3
                        : constraints.maxWidth >= 560
                        ? 2
                        : 1;

                    final fieldWidth =
                        (constraints.maxWidth - (columns - 1) * 24) / columns;

                    final usableWidth = constraints.maxWidth - 80;

                    final identityWidth = singleRow
                        ? usableWidth * 0.24
                        : fieldWidth;
                    final phoneWidth = singleRow
                        ? usableWidth * 0.16
                        : fieldWidth;
                    final maritalWidth = singleRow
                        ? usableWidth * 0.13
                        : fieldWidth;
                    final dayWidth = singleRow
                        ? usableWidth * 0.12
                        : fieldWidth;
                    final genderWidth = singleRow
                        ? usableWidth * 0.10
                        : fieldWidth;
                    final addressWidth = singleRow
                        ? usableWidth * 0.25
                        : fieldWidth;

                    final name = _text(member['full_name'], 'Church member');

                    final avatarUrl = member['avatar_url'] as String?;

                    return Wrap(
                      spacing: singleRow ? 16 : 24,
                      runSpacing: 20,
                      crossAxisAlignment: WrapCrossAlignment.center,
                      children: [
                        SizedBox(
                          width: identityWidth,
                          child: Row(
                            children: [
                              CircleAvatar(
                                radius: 25,
                                backgroundColor: const Color(0xFFEAF6FB),
                                foregroundImage: avatarUrl == null
                                    ? null
                                    : NetworkImage(avatarUrl),
                                onForegroundImageError: avatarUrl == null
                                    ? null
                                    : (error, stackTrace) {},
                                child: Text(
                                  _initials(name),
                                  style: const TextStyle(
                                    color: AppColors.primaryBlue,
                                    fontSize: 14,
                                    fontWeight: FontWeight.w700,
                                  ),
                                ),
                              ),
                              const SizedBox(width: 12),
                              Expanded(
                                child: Column(
                                  crossAxisAlignment: CrossAxisAlignment.start,
                                  children: [
                                    Text(
                                      name,
                                      style: const TextStyle(
                                        color: AppColors.darkText,
                                        fontSize: 15,
                                        fontWeight: FontWeight.w700,
                                        height: 1.4,
                                      ),
                                    ),
                                    const SizedBox(height: 5),
                                    Text(
                                      _text(
                                        member['branch_name'],
                                        'Branch not selected',
                                      ),
                                      style: const TextStyle(
                                        color: AppColors.mutedText,
                                        fontSize: 12,
                                        height: 1.4,
                                      ),
                                    ),
                                  ],
                                ),
                              ),
                            ],
                          ),
                        ),
                        SizedBox(
                          width: phoneWidth,
                          child: _summaryField('Phone', member['phone']),
                        ),
                        SizedBox(
                          width: maritalWidth,
                          child: _summaryField(
                            'Marital status',
                            member['marital_status'],
                          ),
                        ),
                        SizedBox(
                          width: dayWidth,
                          child: _summaryField('Day born', member['day_born']),
                        ),
                        SizedBox(
                          width: genderWidth,
                          child: _summaryField(
                            'Gender',
                            _gender(member['member_category']),
                          ),
                        ),
                        SizedBox(
                          width: addressWidth,
                          child: _summaryField('Address', member['residence']),
                        ),
                      ],
                    );
                  },
                ),
                children: [_memberDetails(member)],
              ),
            ),
          ),
      ],
    );
  }

  @override
  Widget build(BuildContext context) {
    return LayoutBuilder(
      builder: (context, constraints) {
        final padding = constraints.maxWidth < 600 ? 20.0 : 32.0;

        return FutureBuilder<List<Map<String, dynamic>>>(
          future: _future,
          builder: (context, snapshot) {
            final loading = snapshot.connectionState != ConnectionState.done;

            final members = snapshot.data ?? [];

            final total = members.isEmpty
                ? 0
                : int.tryParse(members.first['total_count'].toString()) ?? 0;

            return ListView(
              padding: EdgeInsets.all(padding),
              children: [
                const Text(
                  'Your church community',
                  style: TextStyle(
                    color: AppColors.darkText,
                    fontSize: 28,
                    fontWeight: FontWeight.w700,
                    letterSpacing: -0.6,
                  ),
                ),
                const SizedBox(height: 8),
                const Text(
                  'Find members by name, email address, or phone number.',
                  style: TextStyle(color: AppColors.mutedText, height: 1.5),
                ),
                const SizedBox(height: 24),
                Row(
                  children: [
                    Expanded(
                      child: TextField(
                        controller: _searchController,
                        textInputAction: TextInputAction.search,
                        onSubmitted: (_) => _applySearch(),
                        decoration: InputDecoration(
                          hintText: 'Search members',
                          prefixIcon: const Icon(Icons.search_rounded),
                          suffixIcon: IconButton(
                            tooltip: 'Clear search',
                            onPressed: () {
                              _searchController.clear();
                              _applySearch();
                            },
                            icon: const Icon(Icons.close, size: 18),
                          ),
                          filled: true,
                          fillColor: Colors.white,
                          border: OutlineInputBorder(
                            borderRadius: BorderRadius.circular(14),
                            borderSide: const BorderSide(
                              color: Color(0xFFE4EDF2),
                            ),
                          ),
                        ),
                      ),
                    ),
                    const SizedBox(width: 8),
                    IconButton.filled(
                      tooltip: 'Search members',
                      onPressed: loading ? null : _applySearch,
                      icon: const Icon(Icons.search_rounded),
                    ),
                    const SizedBox(width: 4),
                    IconButton(
                      tooltip: 'Refresh members',
                      onPressed: loading ? null : _refresh,
                      icon: const Icon(Icons.refresh_rounded),
                    ),
                  ],
                ),
                const SizedBox(height: 24),
                if (loading)
                  const Padding(
                    padding: EdgeInsets.all(40),
                    child: Center(child: CircularProgressIndicator()),
                  )
                else if (snapshot.hasError)
                  Center(
                    child: TextButton.icon(
                      onPressed: _refresh,
                      icon: const Icon(Icons.refresh),
                      label: const Text('Could not load members. Retry'),
                    ),
                  )
                else ...[
                  Text(
                    '$total ${total == 1 ? 'member' : 'members'} found',
                    style: const TextStyle(
                      color: AppColors.mutedText,
                      fontSize: 12,
                    ),
                  ),
                  const SizedBox(height: 16),
                  if (members.isEmpty)
                    const Padding(
                      padding: EdgeInsets.all(32),
                      child: Text(
                        'No members match this search.',
                        textAlign: TextAlign.center,
                        style: TextStyle(color: AppColors.mutedText),
                      ),
                    ),
                  if (members.isNotEmpty) _membersTable(members),
                ],
                const SizedBox(height: 16),
                Wrap(
                  spacing: 12,
                  runSpacing: 12,
                  crossAxisAlignment: WrapCrossAlignment.center,
                  children: [
                    OutlinedButton.icon(
                      onPressed: loading || _page == 0
                          ? null
                          : () => _changePage(_page - 1),
                      icon: const Icon(Icons.chevron_left),
                      label: const Text('Previous'),
                    ),
                    Text(
                      'Page ${_page + 1}',
                      style: const TextStyle(color: AppColors.mutedText),
                    ),
                    OutlinedButton.icon(
                      onPressed:
                          loading ||
                              snapshot.hasError ||
                              (_page + 1) * _pageSize >= total
                          ? null
                          : () => _changePage(_page + 1),
                      icon: const Icon(Icons.chevron_right),
                      label: const Text('Next'),
                    ),
                  ],
                ),
                const SizedBox(height: 24),
              ],
            );
          },
        );
      },
    );
  }
}
