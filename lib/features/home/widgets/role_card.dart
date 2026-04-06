import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';

import '../../../core/theme/app_theme.dart';

/// Tappable role selection card shown on [HomeScreen].
class RoleCard extends StatelessWidget {
  final IconData icon;
  final String title;
  final String subtitle;
  final bool filled;
  final VoidCallback onTap;

  const RoleCard({
    super.key,
    required this.icon,
    required this.title,
    required this.subtitle,
    required this.filled,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    return GestureDetector(
      onTap: onTap,
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 24, vertical: 22),
        decoration: BoxDecoration(
          color: filled ? HipsterColors.teal : HipsterColors.bgWhite,
          borderRadius: BorderRadius.circular(20),
          border: filled
              ? null
              : Border.all(color: HipsterColors.teal, width: 1.5),
          boxShadow: [
            BoxShadow(
              color: HipsterColors.teal.withValues(alpha: filled ? 0.25 : 0.08),
              blurRadius: 16,
              offset: const Offset(0, 6),
            ),
          ],
        ),
        child: Row(
          children: [
            Container(
              padding: const EdgeInsets.all(12),
              decoration: BoxDecoration(
                color: filled
                    ? HipsterColors.textOnDark.withValues(alpha: 0.15)
                    : HipsterColors.bgCard,
                borderRadius: BorderRadius.circular(12),
              ),
              child: Icon(
                icon,
                size: 26,
                color: filled ? HipsterColors.textOnDark : HipsterColors.teal,
              ),
            ),
            const SizedBox(width: 18),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    title,
                    style: GoogleFonts.poppins(
                      fontSize: 15,
                      fontWeight: FontWeight.w600,
                      color: filled
                          ? HipsterColors.textOnDark
                          : HipsterColors.textPrimary,
                    ),
                  ),
                  const SizedBox(height: 3),
                  Text(
                    subtitle,
                    style: GoogleFonts.poppins(
                      fontSize: 12,
                      color: filled
                          ? HipsterColors.textOnDark.withValues(alpha: 0.8)
                          : HipsterColors.textSecondary,
                    ),
                  ),
                ],
              ),
            ),
            Icon(
              Icons.arrow_forward_ios_rounded,
              size: 16,
              color: filled
                  ? HipsterColors.textOnDark.withValues(alpha: 0.7)
                  : HipsterColors.teal,
            ),
          ],
        ),
      ),
    );
  }
}
