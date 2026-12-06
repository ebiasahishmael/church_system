import 'package:flutter/material.dart';
import 'core/theme/app_theme.dart';
import 'features/startup/presentation/pages/app_startup_gate.dart';

class MiracleMannaApp extends StatelessWidget {
  const MiracleMannaApp({super.key});
  @override
  Widget build(BuildContext context) => MaterialApp(
    title: 'Miracle Manna Church',
    debugShowCheckedModeBanner: false,
    theme: AppTheme.lightTheme(),
    home: const AppStartupGate(),
  );
}
