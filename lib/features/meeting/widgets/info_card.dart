import 'package:flutter/material.dart';

import '../../../core/theme/app_theme.dart';

/// A labelled read-only card row used on AgentScreen to display meeting info
/// (e.g. Meeting ID) with an icon, a label, and a value string.
class InfoCard extends StatelessWidget {
  const InfoCard({
    super.key,
    required this.label,
    required this.value,
    required this.icon,
  });

  final String   label;
  final String   value;
  final IconData icon;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 14),
      decoration: BoxDecoration(
        color: HipsterColors.bgCard,
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: HipsterColors.bgMint),
      ),
      child: Row(
        children: [
          Icon(icon, size: 18, color: HipsterColors.teal),
          const SizedBox(width: 10),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  label,
                  style: const TextStyle(
                    fontSize: 11,
                    color: HipsterColors.textSecondary,
                    fontWeight: FontWeight.w500,
                    letterSpacing: 0.4,
                  ),
                ),
                const SizedBox(height: 2),
                Text(
                  value,
                  style: const TextStyle(
                    fontSize: 14,
                    fontWeight: FontWeight.w600,
                    color: HipsterColors.textPrimary,
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}
