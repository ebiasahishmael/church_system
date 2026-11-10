import 'package:flutter/material.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import '../../../../core/theme/app_colors.dart';
import 'family_dependants_page.dart';
import '../../../../shared/widgets/member_form_section.dart';
import '../../../../shared/widgets/member_page_background.dart';

class EditPersonalProfilePage extends StatefulWidget {
  const EditPersonalProfilePage({super.key, required this.profile});

  final Map<String, dynamic> profile;

  @override
  State<EditPersonalProfilePage> createState() =>
      _EditPersonalProfilePageState();
}

class _EditPersonalProfilePageState extends State<EditPersonalProfilePage> {
  final _formKey = GlobalKey<FormState>();

  late final TextEditingController _fullNameController;
  late final TextEditingController _addressController;

  DateTime? _dateOfBirth;
  String? _dayBorn;
  bool _isSaving = false;

  static const _days = [
    'Sunday',
    'Monday',
    'Tuesday',
    'Wednesday',
    'Thursday',
    'Friday',
    'Saturday',
  ];
  late final TextEditingController _occupationController;

  String? _maritalStatus;

  List<Map<String, dynamic>> _groups = [];
  Set<String> _selectedGroupIds = {};
  bool _isLoadingGroups = true;

  static const _maritalStatuses = [
    'Single',
    'Married',
    'Engaged',
    'Divorced',
    'Widowed',
    'Prefer not to say',
  ];

  @override
  void initState() {
    super.initState();

    _fullNameController = TextEditingController(
      text: widget.profile['full_name'] as String? ?? '',
    );

    _addressController = TextEditingController(
      text: widget.profile['residential_address'] as String? ?? '',
    );
    _occupationController = TextEditingController(
      text: widget.profile['occupation_or_school'] as String? ?? '',
    );

    _maritalStatus = widget.profile['marital_status'] as String?;

    _loadGroups();

    final savedDate = widget.profile['date_of_birth'] as String?;
    _dateOfBirth = savedDate == null ? null : DateTime.tryParse(savedDate);

    _dayBorn = widget.profile['day_born'] as String?;
  }

  @override
  void dispose() {
    _fullNameController.dispose();
    _addressController.dispose();
    _occupationController.dispose();
    super.dispose();
  }

  Future<void> _loadGroups() async {
    final supabase = Supabase.instance.client;
    final userId = supabase.auth.currentUser!.id;

    final groupRows = await supabase
        .from('groups')
        .select('id, name')
        .order('name');

    final membershipRows = await supabase
        .from('group_memberships')
        .select('group_id')
        .eq('member_id', userId);

    if (!mounted) return;

    setState(() {
      _groups = List<Map<String, dynamic>>.from(groupRows);
      _selectedGroupIds = membershipRows
          .map((row) => row['group_id'] as String)
          .toSet();
      _isLoadingGroups = false;
    });
  }

  Future<void> _selectDateOfBirth() async {
    final selectedDate = await showDatePicker(
      context: context,
      initialDate: _dateOfBirth ?? DateTime(2000),
      firstDate: DateTime(1900),
      lastDate: DateTime.now(),
    );

    if (selectedDate == null) return;

    setState(() {
      _dateOfBirth = selectedDate;
    });
  }

  Future<void> _save() async {
    if (!_formKey.currentState!.validate()) return;

    try {
      setState(() {
        _isSaving = true;
      });

      await Supabase.instance.client
          .from('profiles')
          .update({
            'full_name': _fullNameController.text.trim(),
            'residential_address': _addressController.text.trim(),
            'date_of_birth': _dateOfBirth?.toIso8601String().split('T').first,
            'day_born': _dayBorn,
            'marital_status': _maritalStatus,
            'occupation_or_school': _occupationController.text.trim(),
          })
          .eq('id', Supabase.instance.client.auth.currentUser!.id);

      final supabase = Supabase.instance.client;
      final userId = supabase.auth.currentUser!.id;

      await supabase.from('group_memberships').delete().eq('member_id', userId);

      if (_selectedGroupIds.isNotEmpty) {
        await supabase
            .from('group_memberships')
            .insert(
              _selectedGroupIds
                  .map((groupId) => {'member_id': userId, 'group_id': groupId})
                  .toList(),
            );
      }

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

  String _formatDate(DateTime? date) {
    if (date == null) return 'Select your date of birth';

    final day = date.day.toString().padLeft(2, '0');
    final month = date.month.toString().padLeft(2, '0');

    return '$day/$month/${date.year}';
  }

  // InputDecoration _decoration({required String label, required IconData icon}) {
  //   return InputDecoration(
  //     labelText: label,
  //     prefixIcon: Icon(icon, color: AppColors.primaryBlue),
  //     filled: true,
  //     fillColor: Colors.white,
  //     border: OutlineInputBorder(
  //       borderRadius: BorderRadius.circular(16),
  //       borderSide: BorderSide.none,
  //     ),
  //     enabledBorder: OutlineInputBorder(
  //       borderRadius: BorderRadius.circular(16),
  //       borderSide: BorderSide.none,
  //     ),
  //     focusedBorder: OutlineInputBorder(
  //       borderRadius: BorderRadius.circular(16),
  //       borderSide: const BorderSide(color: AppColors.primaryBlue, width: 1.5),
  //     ),
  //   );
  // }

  @override
  Widget build(BuildContext context) {
    final width = MediaQuery.sizeOf(context).width;
    final horizontalPadding = width > 680 ? (width - 640) / 2 : 20.0;

    return Scaffold(
      backgroundColor: const Color(0xFFEAF6FB),
      appBar: AppBar(
        title: const Text('Personal details'),
        backgroundColor: const Color(0xFFEAF6FB),
        surfaceTintColor: Colors.transparent,
        elevation: 0,
        scrolledUnderElevation: 0,
      ),
      body: MemberPageBackground(
        child: SafeArea(
          top: false,
          child: Form(
            key: _formKey,
            child: ListView(
              padding: EdgeInsets.fromLTRB(
                horizontalPadding,
                12,
                horizontalPadding,
                32,
              ),
              children: [
                const Text(
                  'About you',
                  style: TextStyle(
                    fontSize: 26,
                    fontWeight: FontWeight.w700,
                    letterSpacing: -0.6,
                    color: AppColors.darkText,
                  ),
                ),
                const SizedBox(height: 8),
                const Text(
                  'Keep your church profile up to date.',
                  style: TextStyle(color: AppColors.mutedText),
                ),
                const SizedBox(height: 24),

                MemberFormSection(
                  title: 'Personal information',
                  children: [
                    TextFormField(
                      controller: _fullNameController,
                      enabled: !_isSaving,
                      textCapitalization: TextCapitalization.words,
                      decoration: memberFieldDecoration(
                        label: 'Full name',
                        icon: Icons.person_outline,
                      ),
                      validator: (value) {
                        return value == null || value.trim().isEmpty
                            ? 'Enter your full name.'
                            : null;
                      },
                    ),
                    const SizedBox(height: 16),
                    InkWell(
                      onTap: _isSaving ? null : _selectDateOfBirth,
                      borderRadius: BorderRadius.circular(15),
                      child: InputDecorator(
                        decoration:
                            memberFieldDecoration(
                              label: 'Date of birth',
                              icon: Icons.cake_outlined,
                            ).copyWith(
                              suffixIcon: const Icon(
                                Icons.calendar_today_outlined,
                                size: 18,
                              ),
                            ),
                        child: Text(
                          _formatDate(_dateOfBirth),
                          style: const TextStyle(color: AppColors.darkText),
                        ),
                      ),
                    ),
                    const SizedBox(height: 16),
                    DropdownButtonFormField<String>(
                      initialValue: _dayBorn,
                      isExpanded: true,
                      decoration: memberFieldDecoration(
                        label: 'Day born',
                        icon: Icons.calendar_month_outlined,
                      ),
                      items: _days
                          .map(
                            (day) =>
                                DropdownMenuItem(value: day, child: Text(day)),
                          )
                          .toList(),
                      onChanged: _isSaving
                          ? null
                          : (value) {
                              setState(() => _dayBorn = value);
                            },
                    ),
                    const SizedBox(height: 16),
                    DropdownButtonFormField<String>(
                      initialValue: _maritalStatus,
                      isExpanded: true,
                      decoration: memberFieldDecoration(
                        label: 'Marital status',
                        icon: Icons.favorite_border,
                      ),
                      items: _maritalStatuses
                          .map(
                            (status) => DropdownMenuItem(
                              value: status,
                              child: Text(status),
                            ),
                          )
                          .toList(),
                      onChanged: _isSaving
                          ? null
                          : (value) {
                              setState(() => _maritalStatus = value);
                            },
                    ),
                    const SizedBox(height: 16),
                    TextFormField(
                      controller: _occupationController,
                      enabled: !_isSaving,
                      textCapitalization: TextCapitalization.words,
                      decoration: memberFieldDecoration(
                        label: 'Occupation / school',
                        icon: Icons.work_outline,
                      ),
                    ),
                    const SizedBox(height: 16),
                    TextFormField(
                      controller: _addressController,
                      enabled: !_isSaving,
                      minLines: 2,
                      maxLines: 4,
                      textCapitalization: TextCapitalization.sentences,
                      decoration: memberFieldDecoration(
                        label: 'Residential address',
                        icon: Icons.home_outlined,
                      ),
                    ),
                  ],
                ),

                const SizedBox(height: 18),
                MemberFormSection(
                  title: 'My groups',
                  subtitle: 'Select every church group you belong to.',
                  children: [
                    if (_isLoadingGroups)
                      const Center(child: CircularProgressIndicator())
                    else if (_groups.isEmpty)
                      const Text(
                        'No groups are available yet.',
                        style: TextStyle(color: AppColors.mutedText),
                      )
                    else
                      Wrap(
                        spacing: 8,
                        runSpacing: 8,
                        children: _groups.map((group) {
                          final id = group['id'] as String;
                          final selected = _selectedGroupIds.contains(id);

                          return FilterChip(
                            label: Text(group['name'] as String),
                            selected: selected,
                            backgroundColor: const Color(0xFFF5F9FC),
                            selectedColor: const Color(0xFFE1F2FA),
                            checkmarkColor: AppColors.primaryBlue,
                            labelStyle: TextStyle(
                              color: selected
                                  ? AppColors.primaryBlue
                                  : AppColors.darkText,
                              fontSize: 13,
                            ),
                            side: BorderSide(
                              color: selected
                                  ? const Color(0xFFB9DEEE)
                                  : const Color(0xFFE4EDF2),
                            ),
                            shape: RoundedRectangleBorder(
                              borderRadius: BorderRadius.circular(12),
                            ),
                            onSelected: _isSaving
                                ? null
                                : (value) {
                                    setState(() {
                                      if (value) {
                                        _selectedGroupIds.add(id);
                                      } else {
                                        _selectedGroupIds.remove(id);
                                      }
                                    });
                                  },
                          );
                        }).toList(),
                      ),
                  ],
                ),

                const SizedBox(height: 18),
                Material(
                  color: Colors.white,
                  borderRadius: BorderRadius.circular(20),
                  clipBehavior: Clip.antiAlias,
                  child: ListTile(
                    contentPadding: const EdgeInsets.symmetric(
                      horizontal: 20,
                      vertical: 10,
                    ),
                    leading: const Icon(
                      Icons.family_restroom_outlined,
                      color: AppColors.primaryBlue,
                    ),
                    title: const Text(
                      'Family & dependants',
                      style: TextStyle(fontWeight: FontWeight.w600),
                    ),
                    subtitle: const Text(
                      'Spouse, children and emergency contacts',
                      style: TextStyle(
                        fontSize: 12,
                        color: AppColors.mutedText,
                      ),
                    ),
                    trailing: const Icon(Icons.arrow_forward_rounded, size: 18),
                    onTap: _isSaving
                        ? null
                        : () {
                            Navigator.of(context).push(
                              MaterialPageRoute(
                                builder: (_) => const FamilyDependantsPage(),
                              ),
                            );
                          },
                  ),
                ),

                const SizedBox(height: 26),
                FilledButton(
                  onPressed: _isSaving || _isLoadingGroups ? null : _save,
                  child: _isSaving
                      ? const SizedBox(
                          width: 20,
                          height: 20,
                          child: CircularProgressIndicator(
                            color: Colors.white,
                            strokeWidth: 2,
                          ),
                        )
                      : const Text('Save personal details'),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
