import 'package:flutter/material.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import '../../../../core/theme/app_colors.dart';
import '../../../../shared/widgets/member_page_background.dart';
import '../../../../shared/widgets/member_form_section.dart';

class ProfileSetupPage extends StatefulWidget {
  const ProfileSetupPage({
    super.key,
    required this.profile,
    this.onCompleted,
    this.allowSkip = true,
  });

  final Map<String, dynamic> profile;
  final VoidCallback? onCompleted;
  final bool allowSkip;

  @override
  State<ProfileSetupPage> createState() => _ProfileSetupPageState();
}

class _ProfileSetupPageState extends State<ProfileSetupPage> {
  final _formKey = GlobalKey<FormState>();
  final _fullNameController = TextEditingController();
  final _phoneController = TextEditingController();

  List<Map<String, dynamic>> _branches = [];
  String? _branchId;
  String? _memberCategory;
  bool _isLoadingBranches = true;
  bool _isSaving = false;

  @override
  void initState() {
    super.initState();

    _fullNameController.text = widget.profile['full_name'] as String? ?? '';
    _phoneController.text = widget.profile['phone'] as String? ?? '';
    _branchId = widget.profile['home_branch_id'] as String?;
    _memberCategory = widget.profile['member_category'] as String?;

    _loadBranches();
  }

  @override
  void dispose() {
    _fullNameController.dispose();
    _phoneController.dispose();
    super.dispose();
  }

  Future<void> _loadBranches() async {
    final data = await Supabase.instance.client
        .from('branches')
        .select('id, name')
        .order('name');

    if (!mounted) return;

    setState(() {
      _branches = List<Map<String, dynamic>>.from(data);
      _isLoadingBranches = false;
    });
  }

  Future<void> _saveProfile() async {
    if (!_formKey.currentState!.validate()) return;

    if (_branchId == null || _memberCategory == null) {
      _showMessage('Please select your branch and attendance group.');
      return;
    }

    setState(() => _isSaving = true);

    try {
      await Supabase.instance.client
          .from('profiles')
          .update({
            'full_name': _fullNameController.text.trim(),
            'phone': _phoneController.text.trim(),
            'home_branch_id': _branchId,
            'member_category': _memberCategory,
            'onboarding_skipped': false,
          })
          .eq('id', Supabase.instance.client.auth.currentUser!.id);

      if (!mounted) return;
      _finish(true);
    } on PostgrestException catch (error) {
      _showMessage(error.message);
    } finally {
      if (mounted) setState(() => _isSaving = false);
    }
  }

  Future<void> _skipForNow() async {
    setState(() => _isSaving = true);

    try {
      await Supabase.instance.client
          .from('profiles')
          .update({'onboarding_skipped': true})
          .eq('id', Supabase.instance.client.auth.currentUser!.id);

      if (!mounted) return;
      _finish(false);
    } finally {
      if (mounted) setState(() => _isSaving = false);
    }
  }

  void _finish(bool completed) {
    if (widget.onCompleted != null) {
      widget.onCompleted!();
    } else {
      Navigator.of(context).pop(completed);
    }
  }

  void _showMessage(String message) {
    ScaffoldMessenger.of(
      context,
    ).showSnackBar(SnackBar(content: Text(message)));
  }

  // InputDecoration _decoration({required String hint, required IconData icon}) {
  //   return InputDecoration(
  //     hintText: hint,
  //     prefixIcon: Icon(icon),
  //     filled: true,
  //     fillColor: const Color(0xFFF5F8FA),
  //     border: OutlineInputBorder(
  //       borderRadius: BorderRadius.circular(25),
  //       borderSide: BorderSide.none,
  //     ),
  //     enabledBorder: OutlineInputBorder(
  //       borderRadius: BorderRadius.circular(25),
  //       borderSide: BorderSide.none,
  //     ),
  //     focusedBorder: OutlineInputBorder(
  //       borderRadius: BorderRadius.circular(25),
  //       borderSide: const BorderSide(color: AppColors.primaryBlue, width: 1.2),
  //     ),
  //   );
  // }

  @override
  Widget build(BuildContext context) {
    final width = MediaQuery.sizeOf(context).width;
    final horizontalPadding = width > 640 ? (width - 600) / 2 : 20.0;

    return Scaffold(
      backgroundColor: const Color(0xFFEAF6FB),
      appBar: AppBar(
        title: const Text('Attendance profile'),
        backgroundColor: const Color(0xFFEAF6FB),
        surfaceTintColor: Colors.transparent,
        elevation: 0,
        scrolledUnderElevation: 0,
        actions: [
          if (widget.allowSkip)
            TextButton(
              onPressed: _isSaving ? null : _skipForNow,
              child: const Text('Skip'),
            ),
          const SizedBox(width: 8),
        ],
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
                  'Ready for check-in',
                  style: TextStyle(
                    fontSize: 26,
                    fontWeight: FontWeight.w700,
                    letterSpacing: -0.6,
                    color: AppColors.darkText,
                  ),
                ),
                const SizedBox(height: 8),
                Text(
                  widget.allowSkip
                      ? 'You can explore the app now. Complete these details '
                            'before your first QR check-in.'
                      : 'Keep these details accurate so your attendance '
                            'is recorded correctly.',
                  style: const TextStyle(
                    color: AppColors.mutedText,
                    height: 1.5,
                  ),
                ),
                const SizedBox(height: 24),

                MemberFormSection(
                  title: 'Your attendance details',
                  children: [
                    TextFormField(
                      controller: _fullNameController,
                      enabled: !_isSaving,
                      textCapitalization: TextCapitalization.words,
                      decoration: memberFieldDecoration(
                        label: 'Full name',
                        icon: Icons.person_outline,
                        hint: 'Enter your full name',
                      ),
                      validator: (value) {
                        return value == null || value.trim().length < 2
                            ? 'Please enter your full name.'
                            : null;
                      },
                    ),
                    const SizedBox(height: 16),
                    TextFormField(
                      controller: _phoneController,
                      enabled: !_isSaving,
                      keyboardType: TextInputType.phone,
                      decoration: memberFieldDecoration(
                        label: 'Phone number',
                        icon: Icons.phone_outlined,
                        hint: '+233XXXXXXXXX',
                      ),
                      validator: (value) {
                        if (!RegExp(
                          r'^\+233\d{9}$',
                        ).hasMatch(value?.trim() ?? '')) {
                          return 'Use Ghana format: +233XXXXXXXXX';
                        }

                        return null;
                      },
                    ),
                    const SizedBox(height: 16),
                    if (_isLoadingBranches)
                      const Padding(
                        padding: EdgeInsets.all(16),
                        child: Center(child: CircularProgressIndicator()),
                      )
                    else
                      DropdownButtonFormField<String>(
                        initialValue: _branchId,
                        isExpanded: true,
                        decoration: memberFieldDecoration(
                          label: 'Your branch',
                          icon: Icons.location_city_outlined,
                        ),
                        items: _branches
                            .map(
                              (branch) => DropdownMenuItem(
                                value: branch['id'] as String,
                                child: Text(branch['name'] as String),
                              ),
                            )
                            .toList(),
                        onChanged: _isSaving
                            ? null
                            : (value) {
                                setState(() => _branchId = value);
                              },
                        validator: (value) =>
                            value == null ? 'Select your branch.' : null,
                      ),
                    const SizedBox(height: 16),
                    DropdownButtonFormField<String>(
                      initialValue: _memberCategory,
                      isExpanded: true,
                      decoration: memberFieldDecoration(
                        label: 'Attendance group',
                        icon: Icons.groups_outlined,
                      ),
                      items: const [
                        DropdownMenuItem(value: 'male', child: Text('Male')),
                        DropdownMenuItem(
                          value: 'female',
                          child: Text('Female'),
                        ),
                        DropdownMenuItem(value: 'child', child: Text('Child')),
                      ],
                      onChanged: _isSaving
                          ? null
                          : (value) {
                              setState(() => _memberCategory = value);
                            },
                      validator: (value) => value == null
                          ? 'Select your attendance group.'
                          : null,
                    ),
                  ],
                ),

                const SizedBox(height: 16),
                const Padding(
                  padding: EdgeInsets.symmetric(horizontal: 4),
                  child: Text(
                    'Your branch determines the branch announcements and '
                    'events shown in your member account.',
                    style: TextStyle(
                      fontSize: 12,
                      height: 1.5,
                      color: AppColors.mutedText,
                    ),
                  ),
                ),
                const SizedBox(height: 26),
                FilledButton(
                  onPressed: _isSaving || _isLoadingBranches
                      ? null
                      : _saveProfile,
                  child: _isSaving
                      ? const SizedBox(
                          width: 20,
                          height: 20,
                          child: CircularProgressIndicator(
                            color: Colors.white,
                            strokeWidth: 2,
                          ),
                        )
                      : const Text('Save and continue'),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
