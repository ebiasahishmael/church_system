import 'package:flutter/material.dart';

class MemberPageBackground extends StatelessWidget {
  const MemberPageBackground({super.key, required this.child});

  final Widget child;

  @override
  Widget build(BuildContext context) {
    return Container(
      decoration: const BoxDecoration(
        gradient: LinearGradient(
          begin: Alignment.topCenter,
          end: Alignment.bottomCenter,
          colors: [Color(0xFFEAF6FB), Color(0xFFF5F9FC), Color(0xFFFFFFFF)],
          stops: [0, 0.45, 1],
        ),
      ),
      child: child,
    );
  }
}
