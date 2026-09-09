import 'package:flutter/material.dart';
import '../../../../shared/widgets/section_page_template.dart';

class GivingPage extends StatelessWidget {
  const GivingPage({super.key});

  @override
  Widget build(BuildContext context) {
    return const SectionPageTemplate(
      title: 'Giving',
      message: 'Tithes, offering, and giving history will appear here',
      icon: Icons.volunteer_activism_outlined,
    );
  }
}
