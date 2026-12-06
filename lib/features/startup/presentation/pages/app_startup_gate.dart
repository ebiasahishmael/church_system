import '../../../../core/services/android_push_service.dart';
import 'package:flutter/material.dart';
import 'package:supabase_flutter/supabase_flutter.dart';
import 'package:miracle_manna/core/constants/supabase_config.dart';
import 'package:miracle_manna/core/theme/app_colors.dart';
import 'package:miracle_manna/features/auth/presentation/pages/auth_gate.dart';
import 'package:miracle_manna/features/splash/presentation/pages/splash_page.dart';

class AppStartupGate extends StatefulWidget {
  const AppStartupGate({super.key});
  @override
  State<AppStartupGate> createState() => _AppStartupGateState();
}

class _AppStartupGateState extends State<AppStartupGate> {
  late Future<void> _startup;
  bool _cleanupNeeded = false;
  @override
  void initState() {
    super.initState();
    _startup = _initialise();
  }

  Future<void> _initialise() async {
    // Paint SplashPage before SDK/session-storage initialisation starts.
    await WidgetsBinding.instance.endOfFrame;
    if (!mounted) return;
    if (_cleanupNeeded) {
      // Failed initialisation can leave a partially initialised singleton.
      await Supabase.instance.dispose();
      _cleanupNeeded = false;
    }
    if (!mounted) return;
    try {
      await Supabase.initialize(
        url: SupabaseConfig.projectUrl,
        publishableKey: SupabaseConfig.publishableKey,
      );
    } catch (_) {
      try {
        _cleanupNeeded = Supabase.instance.isInitialized;
      } catch (_) {
        // The SDK may have failed before creating its client.
        _cleanupNeeded = false;
      }
      rethrow;
    }
  }

  void _retry() => setState(() => _startup = _initialise());

  @override
  Widget build(BuildContext context) => FutureBuilder<void>(
    future: _startup,
    builder: (context, snapshot) {
      if (snapshot.connectionState != ConnectionState.done) {
        return const SplashPage();
      }
      if (snapshot.hasError) {
        return Scaffold(
          backgroundColor: AppColors.primaryBlue,
          body: SafeArea(
            child: Center(
              child: SingleChildScrollView(
                padding: const EdgeInsets.all(28),
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Image.asset(
                      'assets/images/Miracle-Manna-Icon.png',
                      width: 112,
                      height: 112,
                    ),
                    const SizedBox(height: 24),
                    const Text(
                      'We couldn’t start the app.',
                      textAlign: TextAlign.center,
                      style: TextStyle(
                        color: Colors.white,
                        fontSize: 21,
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                    const SizedBox(height: 12),
                    const Text(
                      'Please try again. If this continues, close and reopen the app.',
                      textAlign: TextAlign.center,
                      style: TextStyle(color: Colors.white, height: 1.5),
                    ),
                    const SizedBox(height: 24),
                    FilledButton.icon(
                      onPressed: _retry,
                      style: FilledButton.styleFrom(
                        backgroundColor: Colors.white,
                        foregroundColor: AppColors.primaryBlue,
                      ),
                      icon: const Icon(Icons.refresh),
                      label: const Text('Try again'),
                    ),
                  ],
                ),
              ),
            ),
          ),
        );
      }
      // Preserve existing sign-in, saved-session and role checks.
      return const AndroidPushReceiver(child: AuthGate());
    },
  );
}
