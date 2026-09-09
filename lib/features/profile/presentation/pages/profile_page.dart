import 'package:flutter/material.dart';
import '../../../../shared/widgets/section_page_template.dart';

class ProfilePage extends StatelessWidget {
  const ProfilePage({super.key});

  @override
  Widget build(BuildContext context) {
    return const SectionPageTemplate(
      title: 'Profile',
      message:
          'Your profile, receipts, and attendance history will appear here',
      icon: Icons.person_outline,
    );
  }
}
