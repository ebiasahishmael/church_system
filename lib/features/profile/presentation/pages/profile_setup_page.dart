import 'package:flutter/material.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import '../../../../core/theme/app_colors.dart';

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

  InputDecoration _decoration({required String hint, required IconData icon}) {
    return InputDecoration(
      hintText: hint,
      prefixIcon: Icon(icon),
      filled: true,
      fillColor: const Color(0xFFF5F8FA),
      border: OutlineInputBorder(
        borderRadius: BorderRadius.circular(25),
        borderSide: BorderSide.none,
      ),
      enabledBorder: OutlineInputBorder(
        borderRadius: BorderRadius.circular(25),
        borderSide: BorderSide.none,
      ),
      focusedBorder: OutlineInputBorder(
        borderRadius: BorderRadius.circular(25),
        borderSide: const BorderSide(color: AppColors.primaryBlue, width: 1.2),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      extendBodyBehindAppBar: true,
      appBar: AppBar(
        foregroundColor: Colors.white,
        backgroundColor: Colors.black.withValues(alpha: 0.30),
        surfaceTintColor: Colors.transparent,
        elevation: 0,
        title: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            Image.asset(
              'assets/images/Miracle-Manna-Icon.png',
              width: 30,
              height: 30,
            ),
            SizedBox(width: 8),
            Text(
              'Miracle Manna',
              style: TextStyle(
                color: Colors.white,
                fontSize: 18,
                fontWeight: FontWeight.w700,
              ),
            ),
          ],
        ),
        actions: [
          if (widget.allowSkip)
            TextButton(
              onPressed: _isSaving ? null : _skipForNow,
              child: const Text(
                'Skip',
                style: TextStyle(
                  color: Colors.white,
                  fontWeight: FontWeight.w600,
                ),
              ),
            ),
          const SizedBox(width: 8),
        ],
      ),
      body: Stack(
        children: [
          Positioned.fill(
            child: Image.asset(
              'assets/images/church_profile.jpeg',
              fit: BoxFit.cover,
            ),
          ),
          Positioned.fill(
            child: Container(
              decoration: BoxDecoration(
                gradient: LinearGradient(
                  colors: [
                    Colors.black.withValues(alpha: 0.18),
                    Colors.black.withValues(alpha: 0.68),
                  ],
                  begin: Alignment.topCenter,
                  end: Alignment.bottomCenter,
                ),
              ),
            ),
          ),
          Align(
            alignment: Alignment.bottomCenter,
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 520),
              child: Container(
                width: double.infinity,
                decoration: const BoxDecoration(
                  color: Colors.white,
                  borderRadius: BorderRadius.vertical(top: Radius.circular(32)),
                ),
                child: SafeArea(
                  top: false,
                  child: SingleChildScrollView(
                    padding: const EdgeInsets.fromLTRB(24, 24, 24, 20),
                    child: Form(
                      key: _formKey,
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.stretch,
                        children: [
                          const Text(
                            'Complete your profile',
                            textAlign: TextAlign.center,
                            style: TextStyle(
                              color: AppColors.darkText,
                              fontSize: 23,
                              fontWeight: FontWeight.w700,
                            ),
                          ),
                          const SizedBox(height: 7),
                          const Text(
                            'These details are required before QR check-in.',
                            textAlign: TextAlign.center,
                            style: TextStyle(
                              color: AppColors.mutedText,
                              fontSize: 13,
                            ),
                          ),
                          const SizedBox(height: 22),
                          const Text(
                            'Full name',
                            style: TextStyle(
                              color: AppColors.darkText,
                              fontSize: 12,
                              fontWeight: FontWeight.w600,
                            ),
                          ),
                          const SizedBox(height: 6),
                          TextFormField(
                            controller: _fullNameController,
                            textCapitalization: TextCapitalization.words,
                            decoration: _decoration(
                              hint: 'Enter your full name',
                              icon: Icons.person_outline,
                            ),
                            validator: (value) {
                              if (value == null || value.trim().length < 2) {
                                return 'Please enter your full name.';
                              }
                              return null;
                            },
                          ),
                          const SizedBox(height: 14),
                          const Text(
                            'Phone number',
                            style: TextStyle(
                              color: AppColors.darkText,
                              fontSize: 12,
                              fontWeight: FontWeight.w600,
                            ),
                          ),
                          const SizedBox(height: 6),
                          TextFormField(
                            controller: _phoneController,
                            keyboardType: TextInputType.phone,
                            decoration: _decoration(
                              hint: '+233XXXXXXXXX',
                              icon: Icons.phone_outlined,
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
                          const SizedBox(height: 14),
                          const Text(
                            'Your branch',
                            style: TextStyle(
                              color: AppColors.darkText,
                              fontSize: 12,
                              fontWeight: FontWeight.w600,
                            ),
                          ),
                          const SizedBox(height: 6),
                          DropdownButtonFormField<String>(
                            initialValue: _branchId,
                            decoration: _decoration(
                              hint: _isLoadingBranches
                                  ? 'Loading branches...'
                                  : 'Select your branch',
                              icon: Icons.location_city_outlined,
                            ),
                            items: _branches.map((branch) {
                              return DropdownMenuItem<String>(
                                value: branch['id'] as String,
                                child: Text(branch['name'] as String),
                              );
                            }).toList(),
                            onChanged: _isLoadingBranches
                                ? null
                                : (value) {
                                    setState(() => _branchId = value);
                                  },
                          ),
                          const SizedBox(height: 14),
                          const Text(
                            'Attendance group',
                            style: TextStyle(
                              color: AppColors.darkText,
                              fontSize: 12,
                              fontWeight: FontWeight.w600,
                            ),
                          ),
                          const SizedBox(height: 6),
                          DropdownButtonFormField<String>(
                            initialValue: _memberCategory,
                            decoration: _decoration(
                              hint: 'Select your attendance group',
                              icon: Icons.groups_outlined,
                            ),
                            items: const [
                              DropdownMenuItem(
                                value: 'male',
                                child: Text('Male'),
                              ),
                              DropdownMenuItem(
                                value: 'female',
                                child: Text('Female'),
                              ),
                              DropdownMenuItem(
                                value: 'child',
                                child: Text('Child'),
                              ),
                            ],
                            onChanged: (value) {
                              setState(() => _memberCategory = value);
                            },
                          ),
                          const SizedBox(height: 24),
                          SizedBox(
                            height: 52,
                            child: ElevatedButton(
                              onPressed: _isSaving || _isLoadingBranches
                                  ? null
                                  : _saveProfile,
                              style: ElevatedButton.styleFrom(
                                backgroundColor: AppColors.primaryBlue,
                                foregroundColor: Colors.white,
                                shape: const StadiumBorder(),
                              ),
                              child: _isSaving
                                  ? const SizedBox(
                                      width: 22,
                                      height: 22,
                                      child: CircularProgressIndicator(
                                        color: Colors.white,
                                        strokeWidth: 2.5,
                                      ),
                                    )
                                  : const Text('Save and continue'),
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }
}
