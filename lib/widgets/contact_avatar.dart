import 'package:flutter/material.dart';

import '../models/contact.dart';

const List<Color> _contactTints = [
  Color(0xFF8B5CF6),
  Color(0xFF3B82F6),
  Color(0xFF10B981),
  Color(0xFFF59E0B),
  Color(0xFFF43F5E),
  Color(0xFF06B6D4),
  Color(0xFFEC4899),
  Color(0xFF84CC16),
];

int get contactTintCount => _contactTints.length;

Color contactTint(int index) => _contactTints[index % _contactTints.length];

class ContactAvatar extends StatelessWidget {
  final Contact contact;
  final double size;

  const ContactAvatar({super.key, required this.contact, this.size = 40});

  @override
  Widget build(BuildContext context) {
    final tint = contactTint(contact.avatarColorIndex);
    return Container(
      width: size,
      height: size,
      decoration: BoxDecoration(
        color: tint.withValues(alpha: 0.18),
        shape: BoxShape.circle,
        border: Border.all(color: tint.withValues(alpha: 0.4)),
      ),
      alignment: Alignment.center,
      child: Text(
        contact.initials,
        style: TextStyle(
          fontSize: size * 0.34,
          fontWeight: FontWeight.w600,
          color: tint,
        ),
      ),
    );
  }
}
