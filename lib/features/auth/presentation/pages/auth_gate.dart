import 'package:flutter/material.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import '../../../../core/routing/responsive_app_shell.dart';
import '../../../profile/presentation/pages/profile_setup_page.dart';
import 'auth_page.dart';

class AuthGate extends StatelessWidget {
  const AuthGate({super.key});

  @override
  Widget build(BuildContext context) {
    final supabase = Supabase.instance.client;

    return StreamBuilder<AuthState>(
      stream: supabase.auth.onAuthStateChange,
      builder: (context, snapshot) {
        final session = snapshot.data?.session ?? supabase.auth.currentSession;

        if (session == null) {
          return const AuthPage();
        }

        return _ProfileGate(userId: session.user.id);
      },
    );
  }
}

class _ProfileGate extends StatefulWidget {
  const _ProfileGate({required this.userId});

  final String userId;

  @override
  State<_ProfileGate> createState() => _ProfileGateState();
}

class _ProfileGateState extends State<_ProfileGate> {
  late Future<Map<String, dynamic>> _profileFuture;

  @override
  void initState() {
    super.initState();
    _profileFuture = _loadProfile();
  }

  Future<Map<String, dynamic>> _loadProfile() async {
    final profile = await Supabase.instance.client
        .from('profiles')
        .select()
        .eq('id', widget.userId)
        .maybeSingle();

    if (profile == null) {
      throw StateError(
        'Your profile could not be found. Confirm the Supabase profile trigger was created.',
      );
    }

    return profile;
  }

  bool _isComplete(Map<String, dynamic> profile) {
    final fullName = profile['full_name'] as String? ?? '';
    final phone = profile['phone'] as String? ?? '';

    return fullName.trim().isNotEmpty &&
        phone.trim().isNotEmpty &&
        profile['home_branch_id'] != null &&
        profile['member_category'] != null;
  }

  void _reloadProfile() {
    setState(() {
      _profileFuture = _loadProfile();
    });
  }

  @override
  Widget build(BuildContext context) {
    return FutureBuilder<Map<String, dynamic>>(
      future: _profileFuture,
      builder: (context, snapshot) {
        if (snapshot.hasError) {
          return Scaffold(
            body: Center(
              child: Padding(
                padding: const EdgeInsets.all(24),
                child: Text(
                  'We could not load your member profile.\n\n${snapshot.error}',
                  textAlign: TextAlign.center,
                ),
              ),
            ),
          );
        }

        if (!snapshot.hasData) {
          return const Scaffold(
            body: Center(child: CircularProgressIndicator()),
          );
        }

        final profile = snapshot.data!;
        final skipped = profile['onboarding_skipped'] as bool? ?? false;
        if (!_isComplete(profile) && !skipped) {
          return ProfileSetupPage(
            profile: profile,
            onCompleted: _reloadProfile,
          );
        }

        return const ResponsiveAppShell();
      },
    );
  }
}
