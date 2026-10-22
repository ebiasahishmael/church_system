import 'package:flutter/material.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import '../../../../core/theme/app_colors.dart';
import '../../data/profile_completion_service.dart';
import 'profile_setup_page.dart';
import 'dart:typed_data';

import 'package:image_picker/image_picker.dart';

import '../../data/avatar_service.dart';
import 'edit_personal_profile_page.dart';

class ProfilePage extends StatefulWidget {
  const ProfilePage({super.key});

  @override
  State<ProfilePage> createState() => _ProfilePageState();
}

class _ProfilePageState extends State<ProfilePage> {
  late Future<Map<String, dynamic>> _profileFuture;
  bool _isLoading = false;

  @override
  void initState() {
    super.initState();
    _profileFuture = _loadProfile();
  }

  Future<void> _changeAvatar() async {
    final image = await ImagePicker().pickImage(
      source: ImageSource.gallery,
      imageQuality: 80,
      maxWidth: 1000,
    );

    if (image == null) return;

    try {
      final Uint8List bytes = await image.readAsBytes();

      setState(() {
        _isLoading = true;
      });

      await AvatarService.uploadAvatar(bytes);

      if (!mounted) return;

      setState(() {
        _profileFuture = _loadProfile();
      });

      ScaffoldMessenger.of(
        context,
      ).showSnackBar(const SnackBar(content: Text('Profile photo updated.')));
    } catch (_) {
      if (!mounted) return;

      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('We could not update your profile photo. Try again.'),
        ),
      );
    } finally {
      if (mounted) {
        setState(() {
          _isLoading = false;
        });
      }
    }
  }

  Future<void> _openPersonalDetails(Map<String, dynamic> profile) async {
    final didSave = await Navigator.of(context).push<bool>(
      MaterialPageRoute(
        builder: (_) => EditPersonalProfilePage(profile: profile),
      ),
    );

    if (didSave == true && mounted) {
      setState(() {
        _profileFuture = _loadProfile();
      });
    }
  }

  Future<Map<String, dynamic>> _loadProfile() async {
    final profile = await ProfileCompletionService.loadMyProfile();

    final avatarPath = profile['avatar_path'] as String?;
    profile['avatar_url'] = await AvatarService.getAvatarUrl(avatarPath);

    final branchId = profile['home_branch_id'] as String?;

    if (branchId != null) {
      final branch = await Supabase.instance.client
          .from('branches')
          .select('name')
          .eq('id', branchId)
          .maybeSingle();

      profile['branch_name'] = branch?['name'] as String? ?? 'Not assigned';
    } else {
      profile['branch_name'] = 'Not assigned';
    }

    final membershipRows = await Supabase.instance.client
        .from('group_memberships')
        .select('groups(name)')
        .eq('member_id', Supabase.instance.client.auth.currentUser!.id);

    final groupNames = <String>[];

    for (final membership in membershipRows) {
      final group = membership['groups'];

      if (group is Map && group['name'] is String) {
        groupNames.add(group['name'] as String);
      }
    }

    profile['group_names'] = groupNames;

    final familyRows = await Supabase.instance.client
        .from('member_dependants')
        .select('full_name, relationship, phone')
        .eq('member_id', Supabase.instance.client.auth.currentUser!.id)
        .order('created_at');

    profile['family_contacts'] = List<Map<String, dynamic>>.from(familyRows);

    return profile;
  }

  Future<void> _reloadProfile() async {
    setState(() {
      _profileFuture = _loadProfile();
    });

    await _profileFuture;
  }

  bool _isComplete(Map<String, dynamic> profile) {
    return ProfileCompletionService.isComplete(profile);
  }

  String _initials(String name) {
    final names = name
        .trim()
        .split(' ')
        .where((part) => part.isNotEmpty)
        .toList();

    if (names.isEmpty) return '?';

    if (names.length == 1) {
      return names.first.substring(0, 1).toUpperCase();
    }

    return '${names.first[0]}${names.last[0]}'.toUpperCase();
  }

  String _formatCategory(String? category) {
    if (category == null || category.isEmpty) {
      return 'Not selected';
    }

    return '${category[0].toUpperCase()}${category.substring(1)}';
  }

  Future<void> _openProfileSetup(Map<String, dynamic> profile) async {
    final completed = await Navigator.of(context).push<bool>(
      MaterialPageRoute(
        builder: (_) => ProfileSetupPage(profile: profile, allowSkip: false),
      ),
    );

    if (completed == true && mounted) {
      _reloadProfile();
    }
  }

  Future<void> _signOut() async {
    await Supabase.instance.client.auth.signOut();
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: AppColors.background,
      appBar: AppBar(title: const Text('Profile')),
      body: FutureBuilder<Map<String, dynamic>>(
        future: _profileFuture,
        builder: (context, snapshot) {
          if (snapshot.hasError) {
            return Center(
              child: Padding(
                padding: const EdgeInsets.all(24),
                child: Text(
                  'Could not load your profile.\n\n${snapshot.error}',
                  textAlign: TextAlign.center,
                ),
              ),
            );
          }

          if (!snapshot.hasData) {
            return const Center(child: CircularProgressIndicator());
          }

          final profile = snapshot.data!;
          final fullName = profile['full_name'] as String? ?? 'Church Member';
          final avatarUrl = profile['avatar_url'] as String?;

          final groupNames = List<String>.from(
            profile['group_names'] as List? ?? const [],
          );
          final familyContacts = List<Map<String, dynamic>>.from(
            profile['family_contacts'] as List? ?? const [],
          );
          final email = Supabase.instance.client.auth.currentUser?.email ?? '';
          final complete = _isComplete(profile);

          return RefreshIndicator(
            onRefresh: _reloadProfile,
            child: ListView(
              padding: const EdgeInsets.all(20),
              children: [
                Center(
                  child: Stack(
                    clipBehavior: Clip.none,
                    children: [
                      CircleAvatar(
                        radius: 46,
                        backgroundColor: AppColors.primaryBlue,
                        backgroundImage: avatarUrl != null
                            ? NetworkImage(avatarUrl)
                            : null,
                        child: avatarUrl == null
                            ? Text(
                                _initials(fullName),
                                style: const TextStyle(
                                  color: Colors.white,
                                  fontSize: 28,
                                  fontWeight: FontWeight.w700,
                                ),
                              )
                            : null,
                      ),
                      Positioned(
                        right: -2,
                        bottom: -2,
                        child: Material(
                          color: AppColors.primaryBlue,
                          shape: const CircleBorder(),
                          child: InkWell(
                            onTap: _isLoading ? null : _changeAvatar,
                            customBorder: const CircleBorder(),
                            child: Padding(
                              padding: const EdgeInsets.all(8),
                              child: _isLoading
                                  ? const SizedBox(
                                      width: 16,
                                      height: 16,
                                      child: CircularProgressIndicator(
                                        strokeWidth: 2,
                                        color: Colors.white,
                                      ),
                                    )
                                  : const Icon(
                                      Icons.camera_alt_outlined,
                                      size: 17,
                                      color: Colors.white,
                                    ),
                            ),
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
                const SizedBox(height: 14),
                Text(
                  fullName,
                  textAlign: TextAlign.center,
                  style: const TextStyle(
                    color: AppColors.darkText,
                    fontSize: 22,
                    fontWeight: FontWeight.w700,
                  ),
                ),
                const SizedBox(height: 4),
                Text(
                  email,
                  textAlign: TextAlign.center,
                  style: const TextStyle(
                    color: AppColors.mutedText,
                    fontSize: 13,
                  ),
                ),
                const SizedBox(height: 24),

                if (!complete) ...[
                  Container(
                    padding: const EdgeInsets.all(16),
                    decoration: BoxDecoration(
                      color: AppColors.primaryBlue.withValues(alpha: 0.10),
                      borderRadius: BorderRadius.circular(16),
                    ),
                    child: Row(
                      children: [
                        const Icon(
                          Icons.info_outline,
                          color: AppColors.primaryBlue,
                        ),
                        const SizedBox(width: 12),
                        const Expanded(
                          child: Text(
                            'Complete your profile before using QR check-in.',
                            style: TextStyle(
                              color: AppColors.darkText,
                              fontSize: 13,
                            ),
                          ),
                        ),
                        TextButton(
                          onPressed: () => _openProfileSetup(profile),
                          child: const Text('Complete'),
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(height: 18),
                ],

                _ProfileInfoCard(
                  title: 'Personal details',
                  children: [
                    _ProfileInfoRow(
                      icon: Icons.phone_outlined,
                      label: 'Phone number',
                      value: profile['phone'] as String? ?? 'Not added',
                    ),
                    const Divider(height: 26),
                    _ProfileInfoRow(
                      icon: Icons.location_city_outlined,
                      label: 'Branch',
                      value:
                          profile['branch_name'] as String? ?? 'Not assigned',
                    ),
                    const Divider(height: 26),
                    _ProfileInfoRow(
                      icon: Icons.person_2_outlined,
                      label: 'Attendance group',
                      value: _formatCategory(
                        profile['member_category'] as String?,
                      ),
                    ),
                    const Divider(height: 26),
                    _ProfileInfoRow(
                      icon: Icons.favorite_border,
                      label: 'Marital status',
                      value:
                          profile['marital_status'] as String? ?? 'Not added',
                    ),
                    const Divider(height: 26),
                    _ProfileInfoRow(
                      icon: Icons.work_outline,
                      label: 'Occupation / school',
                      value:
                          profile['occupation_or_school'] as String? ??
                          'Not added',
                    ),
                    const Divider(height: 26),
                    _ProfileInfoRow(
                      icon: Icons.groups_outlined,
                      label: 'My groups',
                      value: groupNames.isEmpty
                          ? 'Not added'
                          : groupNames.join(', '),
                    ),
                    const Divider(height: 26),
                    _ProfileInfoRow(
                      icon: Icons.home_outlined,
                      label: 'Residential address',
                      value:
                          profile['residential_address'] as String? ??
                          'Not added',
                    ),
                  ],
                ),
                const SizedBox(height: 7),

                _ProfileInfoCard(
                  title: 'Family & dependants',
                  children: [
                    if (familyContacts.isEmpty)
                      const Text(
                        'No spouse or dependant contact added yet.',
                        style: TextStyle(color: Color(0xFF62747D)),
                      )
                    else
                      ...familyContacts.map((contact) {
                        final name =
                            contact['full_name'] as String? ??
                            'Unnamed contact';
                        final relationship =
                            contact['relationship'] as String? ?? 'Dependant';
                        final phone = contact['phone'] as String? ?? '';

                        return Padding(
                          padding: const EdgeInsets.only(bottom: 14),
                          child: Row(
                            children: [
                              const CircleAvatar(
                                radius: 20,
                                backgroundColor: Color(0x1F1198CC),
                                child: Icon(
                                  Icons.person_outline,
                                  color: AppColors.primaryBlue,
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
                                        fontWeight: FontWeight.w700,
                                        color: Color(0xFF173042),
                                      ),
                                    ),
                                    const SizedBox(height: 2),
                                    Text(
                                      phone.isEmpty
                                          ? relationship
                                          : '$relationship · $phone',
                                      style: const TextStyle(
                                        color: Color(0xFF62747D),
                                      ),
                                    ),
                                  ],
                                ),
                              ),
                            ],
                          ),
                        );
                      }),
                  ],
                ),
                const SizedBox(height: 18),

                _ProfileInfoCard(
                  title: 'Account Settings',
                  children: [
                    ListTile(
                      contentPadding: EdgeInsets.zero,
                      leading: const Icon(
                        Icons.person_outlined,
                        color: AppColors.primaryBlue,
                      ),
                      title: const Text('Personal details'),
                      //subtitle: const Text('Date of birth and day born'),
                      trailing: const Icon(Icons.chevron_right),
                      onTap: () => _openPersonalDetails(profile),
                    ),
                    const Divider(height: 1),
                    ListTile(
                      contentPadding: EdgeInsets.zero,
                      leading: const Icon(
                        Icons.edit_outlined,
                        color: AppColors.primaryBlue,
                      ),
                      title: const Text('Edit attendance profile'),
                      trailing: const Icon(Icons.chevron_right),
                      onTap: () => _openProfileSetup(profile),
                    ),
                    const Divider(height: 1),
                    ListTile(
                      contentPadding: EdgeInsets.zero,
                      leading: const Icon(Icons.logout, color: Colors.red),
                      title: const Text(
                        'Sign out',
                        style: TextStyle(color: Colors.red),
                      ),
                      onTap: _signOut,
                    ),
                  ],
                ),
                const SizedBox(height: 10.0),
              ],
            ),
          );
        },
      ),
    );
  }
}

class _ProfileInfoCard extends StatelessWidget {
  const _ProfileInfoCard({required this.title, required this.children});

  final String title;
  final List<Widget> children;

  @override
  Widget build(BuildContext context) {
    return Card(
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              title,
              style: const TextStyle(
                color: AppColors.darkText,
                fontSize: 16,
                fontWeight: FontWeight.w700,
              ),
            ),
            const SizedBox(height: 12),
            ...children,
          ],
        ),
      ),
    );
  }
}

class _ProfileInfoRow extends StatelessWidget {
  const _ProfileInfoRow({
    required this.icon,
    required this.label,
    required this.value,
  });

  final IconData icon;
  final String label;
  final String value;

  @override
  Widget build(BuildContext context) {
    return Row(
      children: [
        Icon(icon, color: AppColors.primaryBlue),
        const SizedBox(width: 12),
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                label,
                style: const TextStyle(
                  color: AppColors.mutedText,
                  fontSize: 12,
                ),
              ),
              const SizedBox(height: 3),
              Text(
                value,
                style: const TextStyle(
                  color: AppColors.darkText,
                  fontSize: 14,
                  fontWeight: FontWeight.w600,
                ),
              ),
            ],
          ),
        ),
      ],
    );
  }
}
