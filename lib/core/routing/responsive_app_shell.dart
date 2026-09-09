import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';

import '../responsive/app_breakpoints.dart';
import 'app_shell.dart';
import 'web_admin_shell.dart';

class ResponsiveAppShell extends StatelessWidget {
  const ResponsiveAppShell({super.key});

  @override
  Widget build(BuildContext context) {
    return LayoutBuilder(
      builder: (context, constraints) {
        final isDesktopWeb =
            kIsWeb && constraints.maxWidth >= AppBreakpoints.desktop;

        if (isDesktopWeb) {
          return const WebAdminShell();
        }

        return const AppShell();
      },
    );
  }
}
