import 'package:flutter/material.dart';
import '../../../../shared/widgets/section_page_template.dart';

class MembersPage extends StatelessWidget {
  const MembersPage({super.key});

  @override
  Widget build(BuildContext context) {
    return const SectionPageTemplate(
      title: 'Members',
      message: 'Member profiles and households will appear here',
      icon: Icons.people_outline,
    );
  }
}
