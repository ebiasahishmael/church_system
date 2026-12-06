import '../../features/auth/presentation/pages/password_editor_page.dart';
import 'package:flutter/material.dart';
import 'package:supabase_flutter/supabase_flutter.dart';
import '../../core/services/avatar_service.dart';
import '../../core/theme/app_colors.dart';

class AdminAccountFooter extends StatefulWidget {
  const AdminAccountFooter({super.key});

  @override
  State<AdminAccountFooter> createState() => _AdminAccountFooterState();
}

class _AdminAccountFooterState extends State<AdminAccountFooter> {
  late Future<Map<String, dynamic>?> _profileFuture;
  bool _signingOut = false;

  @override
  void initState() {
    super.initState();
    _profileFuture = _loadProfile();
  }

  Future<Map<String, dynamic>?> _loadProfile() async {
    final client = Supabase.instance.client;
    final user = client.auth.currentUser;

    if (user == null) return null;

    final profile = await client
        .from('profiles')
        .select('full_name, role, avatar_path')
        .eq('id', user.id)
        .maybeSingle();

    if (profile == null) return null;

    profile['avatar_url'] = await AvatarService.getAvatarUrl(
      profile['avatar_path'] as String?,
    );

    return profile;
  }

  String _roleLabel(String role) {
    return role
        .split('_')
        .map(
          (word) => word.isEmpty
              ? ''
              : '${word[0].toUpperCase()}${word.substring(1)}',
        )
        .join(' ');
  }

  Future<void> _signOut() async {
    if (_signingOut) return;

    final confirmed = await showDialog<bool>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        title: const Text('Sign out?'),
        content: const Text('Are you sure you want to sign out?'),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(dialogContext, false),
            child: const Text('Cancel'),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(dialogContext, true),
            child: const Text('Sign out'),
          ),
        ],
      ),
    );

    if (confirmed != true || !mounted) return;

    setState(() {
      _signingOut = true;
    });

    try {
      await Supabase.instance.client.auth.signOut();
    } catch (_) {
      if (!mounted) return;

      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Could not sign out. Please try again.')),
      );
    } finally {
      if (mounted) {
        setState(() {
          _signingOut = false;
        });
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.all(16),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          FutureBuilder<Map<String, dynamic>?>(
            future: _profileFuture,
            builder: (context, snapshot) {
              final profile = snapshot.data;
              final avatarUrl = profile?['avatar_url'] as String?;

              final savedName = (profile?['full_name'] as String? ?? '').trim();

              final name = savedName.isEmpty ? 'Staff account' : savedName;
              final role = profile?['role'] as String? ?? '';

              return Row(
                children: [
                  CircleAvatar(
                    radius: 20,
                    backgroundColor: const Color(0xFFE4F4FB),
                    foregroundImage: avatarUrl == null
                        ? null
                        : NetworkImage(avatarUrl),
                    child: const Icon(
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
                          maxLines: 2,
                          overflow: TextOverflow.ellipsis,
                          style: const TextStyle(fontWeight: FontWeight.w700),
                        ),
                        Text(
                          _roleLabel(role),
                          style: const TextStyle(
                            fontSize: 12,
                            color: AppColors.mutedText,
                          ),
                        ),
                      ],
                    ),
                  ),
                ],
              );
            },
          ),
          const SizedBox(height: 8),
          SizedBox(
            width: double.infinity,
            child: TextButton.icon(
              style: TextButton.styleFrom(alignment: Alignment.centerLeft),
              onPressed: _signingOut
                  ? null
                  : () => Navigator.of(context).push<void>(
                      MaterialPageRoute(
                        builder: (_) => const PasswordEditorPage(),
                      ),
                    ),
              icon: const Icon(Icons.lock_outline, size: 20),
              label: const Text('Change password'),
            ),
          ),
          Padding(
            padding: EdgeInsets.zero,
            child: Align(
              alignment: Alignment.centerLeft,
              widthFactor: null,
              child: SizedBox(
                width: double.infinity,
                child: TextButton.icon(
                  onPressed: _signingOut ? null : _signOut,
                  style: TextButton.styleFrom(
                    minimumSize: const Size.fromHeight(44),
                    backgroundColor: const Color(0xFFEAF6FB),
                    padding: const EdgeInsets.symmetric(horizontal: 16),
                    alignment: Alignment.centerLeft,
                  ),
                  icon: const Icon(Icons.logout, size: 20),
                  label: Text(_signingOut ? 'Signing out...' : 'Sign out'),
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }
}
