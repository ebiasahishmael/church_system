import 'dart:async';
import 'package:flutter/material.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import '../../../../core/routing/responsive_app_shell.dart';
import '../../../profile/presentation/pages/profile_setup_page.dart';
import 'auth_page.dart';
import 'forgot_password_page.dart';
import 'password_editor_page.dart';
import 'package:flutter/foundation.dart';
import '../../../splash/presentation/pages/splash_page.dart';

class AuthGate extends StatefulWidget {
  const AuthGate({super.key});
  @override
  State<AuthGate> createState() => _AuthGateState();
}

class _AuthGateState extends State<AuthGate> {
  StreamSubscription<AuthState>? _subscription;
  bool _recovering = false;
  bool _callbackFailed = false;
  String? _recoveryUser;

  @override
  void initState() {
    super.initState();
    // The installed SDK replays auth events, including a cold-start recovery.
    _subscription = Supabase.instance.client.auth.onAuthStateChange.listen(
      (state) {
        if (!mounted) return;
        if (state.event == AuthChangeEvent.passwordRecovery &&
            state.session != null) {
          setState(() {
            _recovering = true;
            _callbackFailed = false;
            _recoveryUser = state.session!.user.id;
          });
          _returnToRoot();
        } else {
          setState(() {
            if (state.session == null ||
                (_recoveryUser != null &&
                    state.session!.user.id != _recoveryUser)) {
              _recovering = false;
              _recoveryUser = null;
            }
          });
        }
        if (state.event == AuthChangeEvent.signedOut) {
          _returnToRoot();
        }
      },
      onError: (Object error, StackTrace stack) {
        if (!mounted) return;
        if (error is AuthException &&
            const {
              'otp_expired',
              'flow_state_not_found',
              'flow_state_expired',
              'bad_code_verifier',
            }.contains(error.code)) {
          setState(() {
            _callbackFailed = true;
            _recovering = false;
          });
          _returnToRoot();
        }
      },
    );
  }

  void _returnToRoot() {
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted) Navigator.of(context).popUntil((route) => route.isFirst);
    });
  }

  @override
  void dispose() {
    _subscription?.cancel();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final session = Supabase.instance.client.auth.currentSession;
    if (_callbackFailed) {
      return ForgotPasswordPage(
        initialError:
            'This link has expired, was already used, or could not be verified. Request a new email, or use the email code.',
        onCancel: () => setState(() => _callbackFailed = false),
      );
    }
    if (_recovering && session != null && session.user.id == _recoveryUser) {
      return PasswordEditorPage(
        recovery: true,
        onCompleted: () => setState(() {
          _recovering = false;
          _recoveryUser = null;
        }),
      );
    }
    if (session == null) return const AuthPage();
    return _ProfileGate(
      key: ValueKey(session.user.id),
      userId: session.user.id,
    );
  }
}

class _ProfileGate extends StatefulWidget {
  const _ProfileGate({super.key, required this.userId});

  final String userId;

  @override
  State<_ProfileGate> createState() => _ProfileGateState();
}

class _ProfileGateState extends State<_ProfileGate> {
  late Future<Map<String, dynamic>> _profileFuture;
  RealtimeChannel? _profileChannel;

  @override
  void initState() {
    super.initState();

    _profileFuture = _loadProfile();

    _profileChannel = Supabase.instance.client
        .channel('my-profile-${widget.userId}')
        .onPostgresChanges(
          event: PostgresChangeEvent.update,
          schema: 'public',
          table: 'profiles',
          filter: PostgresChangeFilter(
            type: PostgresChangeFilterType.eq,
            column: 'id',
            value: widget.userId,
          ),
          callback: (_) {
            if (!mounted) return;
            _reloadProfile();
          },
        )
        .subscribe();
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
  void dispose() {
    final channel = _profileChannel;

    if (channel != null) {
      Supabase.instance.client.removeChannel(channel);
    }

    super.dispose();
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
          return const SplashPage();
        }

        final profile = snapshot.data!;
        final role = profile['role'] as String? ?? 'member';
        final skipped = profile['onboarding_skipped'] as bool? ?? false;

        // Staff can manage the church without completing their
        // personal attendance details first.
        if (!kIsWeb && !_isComplete(profile) && !skipped) {
          return ProfileSetupPage(
            profile: profile,
            onCompleted: _reloadProfile,
          );
        }

        return ResponsiveAppShell(
          key: ValueKey('$role-${profile['home_branch_id']}'),
          role: role,
        );
      },
    );
  }
}
