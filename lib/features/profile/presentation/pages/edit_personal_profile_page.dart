import 'package:flutter/material.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import '../../../../core/theme/app_colors.dart';
import 'family_dependants_page.dart';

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

  InputDecoration _decoration({required String label, required IconData icon}) {
    return InputDecoration(
      labelText: label,
      prefixIcon: Icon(icon, color: AppColors.primaryBlue),
      filled: true,
      fillColor: Colors.white,
      border: OutlineInputBorder(
        borderRadius: BorderRadius.circular(16),
        borderSide: BorderSide.none,
      ),
      enabledBorder: OutlineInputBorder(
        borderRadius: BorderRadius.circular(16),
        borderSide: BorderSide.none,
      ),
      focusedBorder: OutlineInputBorder(
        borderRadius: BorderRadius.circular(16),
        borderSide: const BorderSide(color: AppColors.primaryBlue, width: 1.5),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: AppColors.background,
      appBar: AppBar(
        title: const Text('Personal details'),
        backgroundColor: AppColors.background,
        foregroundColor: const Color(0xFF173042),
        elevation: 0,
      ),
      body: SafeArea(
        top: false,
        child: Form(
          key: _formKey,
          child: ListView(
            padding: const EdgeInsets.fromLTRB(20, 12, 20, 32),
            children: [
              const Text(
                'About you',
                style: TextStyle(
                  fontSize: 22,
                  fontWeight: FontWeight.w700,
                  color: Color(0xFF173042),
                ),
              ),
              const SizedBox(height: 8),
              const Text(
                'Keep your personal information up to date.',
                style: TextStyle(color: Color(0xFF62747D)),
              ),
              const SizedBox(height: 28),
              TextFormField(
                controller: _fullNameController,
                textCapitalization: TextCapitalization.words,
                decoration: _decoration(
                  label: 'Full name',
                  icon: Icons.person_outline,
                ),
                validator: (value) {
                  if (value == null || value.trim().isEmpty) {
                    return 'Enter your full name.';
                  }
                  return null;
                },
              ),
              const SizedBox(height: 16),
              InkWell(
                onTap: _selectDateOfBirth,
                borderRadius: BorderRadius.circular(16),
                child: InputDecorator(
                  decoration: _decoration(
                    label: 'Date of birth',
                    icon: Icons.cake_outlined,
                  ),
                  child: Text(
                    _formatDate(_dateOfBirth),
                    style: TextStyle(
                      color: _dateOfBirth == null
                          ? const Color(0xFF62747D)
                          : const Color(0xFF173042),
                    ),
                  ),
                ),
              ),
              const SizedBox(height: 16),
              DropdownButtonFormField<String>(
                value: _dayBorn,
                decoration: _decoration(
                  label: 'Day born',
                  icon: Icons.calendar_today_outlined,
                ),
                items: _days
                    .map(
                      (day) => DropdownMenuItem(value: day, child: Text(day)),
                    )
                    .toList(),
                onChanged: (value) {
                  setState(() {
                    _dayBorn = value;
                  });
                },
              ),
              const SizedBox(height: 16),

              DropdownButtonFormField<String>(
                value: _maritalStatus,
                decoration: _decoration(
                  label: 'Marital status',
                  icon: Icons.favorite_border,
                ),
                items: _maritalStatuses
                    .map(
                      (status) =>
                          DropdownMenuItem(value: status, child: Text(status)),
                    )
                    .toList(),
                onChanged: (value) {
                  setState(() {
                    _maritalStatus = value;
                  });
                },
              ),
              const SizedBox(height: 16),
              TextFormField(
                controller: _occupationController,
                textCapitalization: TextCapitalization.words,
                decoration: _decoration(
                  label: 'Occupation / school',
                  icon: Icons.work_outline,
                ),
              ),
              const SizedBox(height: 24),
              const Text(
                'My groups',
                style: TextStyle(
                  fontSize: 16,
                  fontWeight: FontWeight.w700,
                  color: Color(0xFF173042),
                ),
              ),
              const SizedBox(height: 8),
              const Text(
                'Select every church group you belong to.',
                style: TextStyle(color: Color(0xFF62747D)),
              ),
              const SizedBox(height: 12),
              if (_isLoadingGroups)
                const Center(
                  child: Padding(
                    padding: EdgeInsets.all(16),
                    child: CircularProgressIndicator(),
                  ),
                )
              else
                Wrap(
                  spacing: 8,
                  runSpacing: 8,
                  children: _groups.map((group) {
                    final groupId = group['id'] as String;
                    final groupName = group['name'] as String;
                    final selected = _selectedGroupIds.contains(groupId);

                    return FilterChip(
                      label: Text(groupName),
                      selected: selected,
                      selectedColor: AppColors.primaryBlue.withValues(
                        alpha: 0.18,
                      ),
                      checkmarkColor: AppColors.primaryBlue,
                      onSelected: (isSelected) {
                        setState(() {
                          if (isSelected) {
                            _selectedGroupIds.add(groupId);
                          } else {
                            _selectedGroupIds.remove(groupId);
                          }
                        });
                      },
                    );
                  }).toList(),
                ),
              const SizedBox(height: 24),

              TextFormField(
                controller: _addressController,
                minLines: 3,
                maxLines: 4,
                textCapitalization: TextCapitalization.sentences,
                decoration: _decoration(
                  label: 'Residential address',
                  icon: Icons.home_outlined,
                ),
              ),

              const SizedBox(height: 28),
              Material(
                color: Colors.white,
                borderRadius: BorderRadius.circular(16),
                child: ListTile(
                  contentPadding: const EdgeInsets.symmetric(
                    horizontal: 16,
                    vertical: 8,
                  ),
                  leading: const Icon(
                    Icons.family_restroom_outlined,
                    color: AppColors.primaryBlue,
                  ),
                  title: const Text('Family & dependants'),
                  subtitle: const Text(
                    'Add a spouse, child, or emergency contact',
                  ),
                  trailing: const Icon(Icons.chevron_right),
                  onTap: () {
                    Navigator.of(context).push(
                      MaterialPageRoute(
                        builder: (_) => const FamilyDependantsPage(),
                      ),
                    );
                  },
                ),
              ),
              const SizedBox(height: 28),

              SizedBox(
                height: 54,
                child: ElevatedButton(
                  onPressed: _isSaving ? null : _save,
                  style: ElevatedButton.styleFrom(
                    backgroundColor: AppColors.primaryBlue,
                    foregroundColor: Colors.white,
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(27),
                    ),
                  ),

                  child: _isSaving
                      ? const SizedBox(
                          height: 22,
                          width: 22,
                          child: CircularProgressIndicator(
                            strokeWidth: 2,
                            color: Colors.white,
                          ),
                        )
                      : const Text('Save personal details'),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
