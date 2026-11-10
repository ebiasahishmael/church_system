import 'package:flutter/material.dart';

import 'core/theme/app_theme.dart';
import 'features/auth/presentation/pages/auth_gate.dart';

class MiracleMannaApp extends StatelessWidget {
  const MiracleMannaApp({super.key});

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      title: 'Miracle Manna Church',
      debugShowCheckedModeBanner: false,
      theme: AppTheme.lightTheme(),
      home: const AuthGate(),
    );
  }
}

// import 'package:flutter/material.dart';

// import 'core/theme/app_theme.dart';
// //import 'features/auth/presentation/pages/auth_gate.dart';
// import 'features/splash/presentation/pages/splash_page.dart';
// //import 'core/routing/app_shell.dart';
// //import 'core/routing/responsive_app_shell.dart';
// //import 'features/home/presentation/pages/home_page.dart';

// class MiracleMannaApp extends StatelessWidget {
//   const MiracleMannaApp({super.key});

//   @override
//   Widget build(BuildContext context) {
//     return MaterialApp(
//       title: 'Miracle Manna Church',
//       debugShowCheckedModeBanner: false,
//       theme: AppTheme.lightTheme(),
//       home: const SplashPage(),
//       //home: const ResponsiveAppShell(),
//     );
//   }
// }
