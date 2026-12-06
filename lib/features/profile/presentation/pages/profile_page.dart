import '../../../auth/presentation/pages/password_editor_page.dart';
import 'package:flutter/material.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import '../../../../core/theme/app_colors.dart';
import '../../data/profile_completion_service.dart';
import 'profile_setup_page.dart';
import 'dart:typed_data';

import 'package:image_picker/image_picker.dart';

import '../../../../core/services/avatar_service.dart';
import 'edit_personal_profile_page.dart';
import '../../../../shared/widgets/member_page_background.dart';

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
    } catch (error) {
      if (!mounted) return;

      String message;

      if (error is FunctionsHttpException) {
        final details = error.details;

        final serverMessage = details is Map
            ? details['error'] ?? details['message']
            : details;

        message =
            'Photo upload failed (${error.status}): '
            '${serverMessage ?? error.reasonPhrase ?? 'Unknown server error'}';
      } else if (error is StateError) {
        message = error.message.toString();
      } else {
        message = error.toString();
      }

      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text(message), duration: const Duration(seconds: 15)),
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
      backgroundColor: const Color(0xFFEAF6FB),
      appBar: AppBar(
        title: const Text('Profile'),
        backgroundColor: const Color(0xFFEAF6FB),
        surfaceTintColor: Colors.transparent,
        elevation: 0,
        scrolledUnderElevation: 0,
      ),
      body: MemberPageBackground(
        child: FutureBuilder<Map<String, dynamic>>(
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
            final email =
                Supabase.instance.client.auth.currentUser?.email ?? '';
            final complete = _isComplete(profile);

            return RefreshIndicator(
              onRefresh: _reloadProfile,
              child: ListView(
                physics: const AlwaysScrollableScrollPhysics(),
                padding: EdgeInsets.fromLTRB(
                  MediaQuery.sizeOf(context).width > 680
                      ? (MediaQuery.sizeOf(context).width - 640) / 2
                      : 20,
                  12,
                  MediaQuery.sizeOf(context).width > 680
                      ? (MediaQuery.sizeOf(context).width - 640) / 2
                      : 20,
                  100,
                ),
                children: [
                  _ProfileIdentityCard(
                    fullName: fullName,
                    email: email,
                    initials: _initials(fullName),
                    avatarUrl: avatarUrl,
                    uploading: _isLoading,
                    onChangePhoto: _changeAvatar,
                  ),
                  const SizedBox(height: 22),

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
                  const SizedBox(height: 18),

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
                                    crossAxisAlignment:
                                        CrossAxisAlignment.start,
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
                        leading: const Icon(
                          Icons.lock_outline,
                          color: AppColors.primaryBlue,
                        ),
                        title: const Text('Change password'),
                        trailing: const Icon(Icons.chevron_right),
                        onTap: () => Navigator.of(context).push<void>(
                          MaterialPageRoute(
                            builder: (_) => const PasswordEditorPage(),
                          ),
                        ),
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
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(20),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(22),
        border: Border.all(color: const Color(0xFFE4EDF2)),
      ),
      child: Material(
        color: Colors.transparent,
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              title,
              style: const TextStyle(
                color: AppColors.darkText,
                fontSize: 17,
                fontWeight: FontWeight.w700,
                letterSpacing: -0.25,
              ),
            ),
            const SizedBox(height: 18),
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
    final displayValue = value.trim().isEmpty ? 'Not added' : value;

    return Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Container(
          width: 36,
          height: 36,
          decoration: BoxDecoration(
            color: const Color(0xFFF0F7FB),
            borderRadius: BorderRadius.circular(12),
          ),
          child: Icon(icon, size: 19, color: AppColors.primaryBlue),
        ),
        const SizedBox(width: 13),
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
              const SizedBox(height: 4),
              Text(
                displayValue,
                style: const TextStyle(
                  color: AppColors.darkText,
                  fontSize: 14,
                  height: 1.4,
                  fontWeight: FontWeight.w500,
                ),
              ),
            ],
          ),
        ),
      ],
    );
  }
}

class _ProfileIdentityCard extends StatelessWidget {
  const _ProfileIdentityCard({
    required this.fullName,
    required this.email,
    required this.initials,
    required this.avatarUrl,
    required this.uploading,
    required this.onChangePhoto,
  });

  final String fullName;
  final String email;
  final String initials;
  final String? avatarUrl;
  final bool uploading;
  final VoidCallback onChangePhoto;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 24),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(26),
        border: Border.all(color: const Color(0xFFE4EDF2)),
        boxShadow: [
          BoxShadow(
            color: const Color(0xFF153343).withValues(alpha: 0.035),
            blurRadius: 24,
            offset: const Offset(0, 8),
          ),
        ],
      ),
      child: Column(
        children: [
          Stack(
            clipBehavior: Clip.none,
            children: [
              Container(
                padding: const EdgeInsets.all(5),
                decoration: BoxDecoration(
                  shape: BoxShape.circle,
                  border: Border.all(color: const Color(0xFFE3F2F9), width: 2),
                ),
                child: CircleAvatar(
                  radius: 42,
                  backgroundColor: const Color(0xFFE5F3FA),
                  foregroundImage: avatarUrl == null
                      ? null
                      : NetworkImage(avatarUrl!),
                  child: Text(
                    initials,
                    style: const TextStyle(
                      color: AppColors.primaryBlue,
                      fontSize: 26,
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                ),
              ),
              Positioned(
                right: -4,
                bottom: -4,
                child: Tooltip(
                  message: 'Change profile photo',
                  child: Material(
                    color: AppColors.primaryBlue,
                    shape: const CircleBorder(
                      side: BorderSide(color: Colors.white, width: 3),
                    ),
                    child: InkWell(
                      onTap: uploading ? null : onChangePhoto,
                      customBorder: const CircleBorder(),
                      child: SizedBox(
                        width: 44,
                        height: 44,
                        child: Center(
                          child: uploading
                              ? const SizedBox(
                                  width: 17,
                                  height: 17,
                                  child: CircularProgressIndicator(
                                    strokeWidth: 2,
                                    color: Colors.white,
                                  ),
                                )
                              : const Icon(
                                  Icons.camera_alt_outlined,
                                  color: Colors.white,
                                  size: 18,
                                ),
                        ),
                      ),
                    ),
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 20),
          Text(
            fullName,
            textAlign: TextAlign.center,
            style: const TextStyle(
              color: AppColors.darkText,
              fontSize: 23,
              height: 1.25,
              fontWeight: FontWeight.w700,
              letterSpacing: -0.5,
            ),
          ),
          if (email.isNotEmpty) ...[
            const SizedBox(height: 6),
            Text(
              email,
              textAlign: TextAlign.center,
              style: const TextStyle(color: AppColors.mutedText, fontSize: 13),
            ),
          ],
        ],
      ),
    );
  }
}
