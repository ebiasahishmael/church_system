import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:share_plus/share_plus.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import '../../../../core/theme/app_colors.dart';
import '../../../../core/services/avatar_service.dart';
import '../../../../core/services/manual_member_service.dart';
import '../../../../core/services/r2_media_service.dart';
import 'manual_member_dialog.dart';
import '../../printing/member_print_platform.dart';
import '../../printing/member_print_report.dart';
import '../../printing/member_print_service.dart';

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
  bool _printingMembers = false;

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
    final response = await Supabase.instance.client.rpc(
      'list_church_members',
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
        data['avatar_url'] = await AvatarService.getAvatarUrl(
          data['avatar_path'] as String?,
        );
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
                  child: _detailField('Gender', _gender(member['gender'])),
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
                SizedBox(
                  width: fieldWidth,
                  child: _detailField(
                    'Attendance category',
                    _category(member['member_category']),
                  ),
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

  String _gender(dynamic value) => switch (value?.toString().toLowerCase()) {
    'male' => 'Male',
    'female' => 'Female',
    _ => 'Not recorded',
  };

  Widget _summaryField(String label, dynamic value) => Column(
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

  Future<void> _openRegistration({Map<String, dynamic>? member}) async {
    final saved = await showDialog<bool>(
      context: context,
      barrierDismissible: false,
      builder: (_) => ManualMemberDialog(member: member),
    );
    if (saved != true || !mounted) return;
    _page = 0;
    _refresh();
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text(
          member == null
              ? 'Church member registered.'
              : 'Manual member updated.',
        ),
      ),
    );
  }

  Future<void> _linkAccount(Map<String, dynamic> member) async {
    try {
      final preview = await ManualMemberService.previewLink(
        member['id'] as String,
      );
      if (!mounted) return;
      final confirmed = await showDialog<bool>(
        context: context,
        builder: (dialogContext) => AlertDialog(
          title: const Text('Link verified app account?'),
          content: SizedBox(
            width: 520,
            child: SingleChildScrollView(
              child: Text(
                'Confirm these records belong to the same person.\n\n'
                'Manual record: ${preview['manual_name']}\nPhone: ${preview['manual_phone']}\n\n'
                'App account: ${preview['app_name'] ?? 'Name not added'}\nPhone: ${preview['app_phone'] ?? 'Not added'}\n'
                'Verified email: ${preview['email']}\n\n'
                'Manual personal details will be copied to the app profile. Existing groups and family contacts '
                'will be combined. An existing app picture is kept; otherwise the manual picture is transferred. '
                'Login credentials and management permissions are unchanged.',
              ),
            ),
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(dialogContext, false),
              child: const Text('Cancel'),
            ),
            TextButton(
              onPressed: () => Navigator.pop(dialogContext, true),
              child: const Text('Link account'),
            ),
          ],
        ),
      );
      if (confirmed != true || !mounted) return;
      await ManualMemberService.linkAccount(
        member['id'] as String,
        preview['profile_id'] as String,
        preview['manual_updated_at'] as String,
      );
      await R2MediaService.cleanupUnusedImages();
      if (!mounted) return;
      _page = 0;
      _refresh();
      ScaffoldMessenger.of(
        context,
      ).showSnackBar(const SnackBar(content: Text('App account linked.')));
    } on PostgrestException catch (error) {
      if (!mounted) return;
      ScaffoldMessenger.of(
        context,
      ).showSnackBar(SnackBar(content: Text(error.message)));
    } catch (_) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Could not link the app account.')),
      );
    }
  }

  Future<void> _choosePrintLayout() async {
    var layout = MemberPrintLayout.fullTable;
    final search = _search;
    await showDialog<void>(
      context: context,
      builder: (dialogContext) => StatefulBuilder(
        builder: (context, update) => AlertDialog(
          title: const Text('Print members'),
          content: SizedBox(
            width: 510,
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  search.isEmpty
                      ? 'Print all members you have access to.'
                      : 'Print every member matching: "$search".',
                ),
                const SizedBox(height: 12),
                const Text(
                  'Includes all results pages, personal details, church groups and family contacts.',
                ),
                const SizedBox(height: 16),
                DropdownButtonFormField<MemberPrintLayout>(
                  initialValue: layout,
                  isExpanded: true,
                  decoration: const InputDecoration(labelText: 'Print layout'),
                  items: const [
                    DropdownMenuItem(
                      value: MemberPrintLayout.fullTable,
                      child: Text('Full table - A3 landscape'),
                    ),
                    DropdownMenuItem(
                      value: MemberPrintLayout.readable,
                      child: Text('Readable tables - A4 landscape'),
                    ),
                  ],
                  onChanged: (value) => update(() => layout = value!),
                ),
                const SizedBox(height: 12),
                const Text(
                  'A4 separates contact, personal and family information into tables '
                  'with matching member numbers. You can save either layout as PDF.',
                ),
              ],
            ),
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(dialogContext),
              child: const Text('Cancel'),
            ),
            FilledButton.icon(
              onPressed: () {
                Navigator.pop(dialogContext);
                // Open the browser window during this button's user gesture.
                _printMembers(layout, search);
              },
              icon: const Icon(Icons.print_outlined),
              label: const Text('Open print view'),
            ),
          ],
        ),
      ),
    );
  }

  Future<void> _printMembers(MemberPrintLayout layout, String search) async {
    if (_printingMembers || !mounted) return;
    MemberPrintWindow? printWindow;
    setState(() => _printingMembers = true);
    try {
      printWindow = openMemberPrintWindow();
      if (printWindow == null) {
        throw StateError(
          'Allow browser pop-ups for this app, then try Print members again.',
        );
      }
      final handle = printWindow;
      final members = await MemberPrintService.loadAll(
        search,
        progress: handle.progress,
        cancelled: () => !mounted || handle.isClosed,
      );
      if (handle.isClosed) return;
      if (!mounted) {
        handle.error(
          'The Members page was closed. Please open it and try again.',
        );
        return;
      }
      if (members.isEmpty) throw StateError('No members match this search.');
      handle.render(
        buildMemberPrintReport(members, search: search, layout: layout),
      );
    } catch (error) {
      final message = error is StateError
          ? error.message.toString()
          : 'Could not prepare the member report. Please try again.';
      try {
        printWindow?.error(message);
      } catch (_) {
        /* Window was closed or navigated away. */
      }
      if (!mounted) return;
      ScaffoldMessenger.of(
        context,
      ).showSnackBar(SnackBar(content: Text(message)));
    } finally {
      if (mounted) setState(() => _printingMembers = false);
    }
  }

  bool _sharingForm = false;
  Future<void> _registrationForm(BuildContext buttonContext) async {
    if (_sharingForm) return;
    _sharingForm = true;
    final box = buttonContext.findRenderObject() as RenderBox?;
    final origin = box == null
        ? null
        : box.localToGlobal(Offset.zero) & box.size;
    try {
      final data = await rootBundle.load(
        'assets/forms/miracle-manna-member-registration.pdf',
      );
      if (!mounted) return;
      await SharePlus.instance.share(
        ShareParams(
          files: [
            XFile.fromData(
              data.buffer.asUint8List(data.offsetInBytes, data.lengthInBytes),
              mimeType: 'application/pdf',
            ),
          ],
          fileNameOverrides: ['miracle-manna-member-registration.pdf'],
          sharePositionOrigin: origin,
          downloadFallbackEnabled: true,
        ),
      );
    } catch (_) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text(
            'Could not open the registration form. Check assets/forms/ and pubspec.yaml.',
          ),
        ),
      );
    } finally {
      _sharingForm = false;
    }
  }

  Widget _membersTable(List<Map<String, dynamic>> members) => Column(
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
              key: PageStorageKey(
                'member-${member['record_source']}-${member['id']}',
              ),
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
                  final widths = [0.24, 0.16, 0.13, 0.12, 0.10, 0.25]
                      .map(
                        (fraction) =>
                            singleRow ? usableWidth * fraction : fieldWidth,
                      )
                      .toList();
                  final name = _text(member['full_name'], 'Church member');
                  final avatarUrl = member['avatar_url'] as String?;
                  return Wrap(
                    spacing: singleRow ? 16 : 24,
                    runSpacing: 20,
                    crossAxisAlignment: WrapCrossAlignment.center,
                    children: [
                      SizedBox(
                        width: widths[0],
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
                                  : (error, stack) {},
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
                                    ),
                                  ),
                                  if (member['record_source'] == 'manual')
                                    const Text(
                                      'Manual record',
                                      style: TextStyle(
                                        color: AppColors.primaryBlue,
                                        fontSize: 11,
                                      ),
                                    ),
                                ],
                              ),
                            ),
                          ],
                        ),
                      ),
                      SizedBox(
                        width: widths[1],
                        child: _summaryField('Phone', member['phone']),
                      ),
                      SizedBox(
                        width: widths[2],
                        child: _summaryField(
                          'Marital status',
                          member['marital_status'],
                        ),
                      ),
                      SizedBox(
                        width: widths[3],
                        child: _summaryField('Day born', member['day_born']),
                      ),
                      SizedBox(
                        width: widths[4],
                        child: _summaryField(
                          'Gender',
                          _gender(member['gender']),
                        ),
                      ),
                      SizedBox(
                        width: widths[5],
                        child: _summaryField('Address', member['residence']),
                      ),
                    ],
                  );
                },
              ),
              children: [
                if (member['record_source'] == 'manual') ...[
                  const Text(
                    'Manual church record. No app login is created by this registration.',
                  ),
                  Wrap(
                    spacing: 12,
                    runSpacing: 8,
                    children: [
                      TextButton.icon(
                        onPressed: () => _openRegistration(member: member),
                        icon: const Icon(Icons.edit_outlined),
                        label: const Text('Edit member'),
                      ),
                      if ((member['email'] as String? ?? '').isNotEmpty)
                        TextButton.icon(
                          onPressed: () => _linkAccount(member),
                          icon: const Icon(Icons.link),
                          label: const Text('Link verified app account'),
                        ),
                    ],
                  ),
                  const SizedBox(height: 16),
                ],
                _memberDetails(member),
              ],
            ),
          ),
        ),
    ],
  );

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
                Wrap(
                  spacing: 16,
                  runSpacing: 12,
                  alignment: WrapAlignment.spaceBetween,
                  crossAxisAlignment: WrapCrossAlignment.center,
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
                    Wrap(
                      spacing: 12,
                      runSpacing: 8,
                      children: [
                        Builder(
                          builder: (buttonContext) => OutlinedButton.icon(
                            onPressed: () => _registrationForm(buttonContext),
                            icon: const Icon(Icons.file_download),
                            label: const Text('Registration form'),
                          ),
                        ),
                        OutlinedButton.icon(
                          onPressed:
                              loading ||
                                  snapshot.hasError ||
                                  members.isEmpty ||
                                  _printingMembers
                              ? null
                              : _choosePrintLayout,
                          icon: const Icon(Icons.print_outlined),
                          label: Text(
                            _printingMembers
                                ? 'Preparing report…'
                                : 'Print members',
                          ),
                        ),
                        FilledButton.icon(
                          onPressed: () => _openRegistration(),
                          icon: const Icon(Icons.person_add_outlined),
                          label: const Text('Add member'),
                        ),
                      ],
                    ),
                  ],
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
                        maxLength: 100,
                        textInputAction: TextInputAction.search,
                        onSubmitted: (_) => _applySearch(),
                        decoration: InputDecoration(
                          hintText: 'Search members',
                          counterText: '',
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
