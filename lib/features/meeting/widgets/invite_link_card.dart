import 'package:avcall/core/constants/app_strings.dart';
import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';

import '../../../core/theme/app_theme.dart';

/// Card that displays the shareable deep-link URL for a meeting.
class InviteLinkCard extends StatelessWidget {
  final String deepLink;

  const InviteLinkCard({super.key, required this.deepLink});

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: HipsterColors.bgCard,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: HipsterColors.teal.withValues(alpha: 0.3)),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              const Icon(
                Icons.link_rounded,
                size: 14,
                color: HipsterColors.teal,
              ),
              const SizedBox(width: 6),
              Text(
                AppStrings.inviteLinkLabel,
                style: GoogleFonts.poppins(
                  fontSize: 12,
                  fontWeight: FontWeight.w600,
                  color: HipsterColors.teal,
                ),
              ),
            ],
          ),
          const SizedBox(height: 8),
          Text(
            deepLink,
            style: GoogleFonts.sourceCodePro(
              fontSize: 10,
              color: HipsterColors.textSecondary,
            ),
            maxLines: 3,
            overflow: TextOverflow.ellipsis,
          ),
        ],
      ),
    );
  }
}
