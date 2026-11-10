import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';

import 'app_shell.dart';
import 'web_admin_shell.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

class ResponsiveAppShell extends StatelessWidget {
  const ResponsiveAppShell({super.key, required this.role});

  final String role;

  static const managementRoles = {
    'super_admin',
    'admin',
    'branch_admin',
    'pastor',
    'finance_officer',
    'attendance_officer',
    'communications_officer',
  };

  @override
  Widget build(BuildContext context) {
    if (kIsWeb) {
      if (managementRoles.contains(role)) {
        return WebAdminShell(role: role);
      }

      return Scaffold(
        body: Center(
          child: Padding(
            padding: const EdgeInsets.all(24),
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 420),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  const Icon(Icons.admin_panel_settings_outlined, size: 56),
                  const SizedBox(height: 20),
                  const Text(
                    'Staff access required',
                    textAlign: TextAlign.center,
                    style: TextStyle(fontSize: 24, fontWeight: FontWeight.w700),
                  ),
                  const SizedBox(height: 12),
                  const Text(
                    'This web portal is for authorised church staff. '
                    'Please use the Miracle Manna mobile app for your '
                    'member account, or contact an administrator '
                    'if you need staff access.',
                    textAlign: TextAlign.center,
                  ),
                  const SizedBox(height: 24),
                  FilledButton(
                    onPressed: () async {
                      try {
                        await Supabase.instance.client.auth.signOut();
                      } catch (_) {
                        if (!context.mounted) return;

                        ScaffoldMessenger.of(context).showSnackBar(
                          const SnackBar(
                            content: Text(
                              'Could not sign out. Please try again.',
                            ),
                          ),
                        );
                      }
                    },
                    child: const Text('Return to sign in'),
                  ),
                ],
              ),
            ),
          ),
        ),
      );
    }

    return const AppShell();
  }
}
