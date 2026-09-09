import 'package:flutter/material.dart';
import '../../../../shared/widgets/section_page_template.dart';

class SettingsPage extends StatelessWidget {
  const SettingsPage({super.key});

  @override
  Widget build(BuildContext context) {
    return const SectionPageTemplate(
      title: 'Settings',
      message: 'Church, branch, and account settings will appear here',
      icon: Icons.settings_outlined,
    );
  }
}
