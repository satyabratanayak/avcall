import 'dart:async';

import 'package:app_links/app_links.dart';
import 'package:avcall/core/constants/app_strings.dart';
import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';

import '../../core/constants/app_constants.dart';
import '../../core/theme/app_theme.dart';
import '../meeting/screens/agent_screen.dart';
import '../meeting/screens/client_screen.dart';
import 'widgets/role_card.dart';

/// Entry screen — lets the user pick their role (Agent or Client).
///
/// Also handles deep links: a `hipstercall://join?data=…` URI received
/// while the app is running routes directly to [ClientScreen].
class HomeScreen extends StatefulWidget {
  const HomeScreen({super.key});

  @override
  State<HomeScreen> createState() => _HomeScreenState();
}

class _HomeScreenState extends State<HomeScreen> {
  late final AppLinks _appLinks;
  StreamSubscription<Uri>? _linkSub;

  @override
  void initState() {
    super.initState();
    _initDeepLinks();
  }

  Future<void> _initDeepLinks() async {
    _appLinks = AppLinks();

    final initialUri = await _appLinks.getInitialLink();
    if (initialUri != null) _handleDeepLink(initialUri);

    _linkSub = _appLinks.uriLinkStream.listen(_handleDeepLink);
  }

  void _handleDeepLink(Uri uri) {
    if (uri.scheme == AppConstants.deepLinkScheme &&
        uri.host == AppConstants.deepLinkHost) {
      final data = uri.queryParameters[AppConstants.deepLinkDataParam];
      if (data != null && mounted) {
        Navigator.push(
          context,
          MaterialPageRoute(
            builder: (_) => ClientScreen(initialDeepLinkData: data),
          ),
        );
      }
    }
  }

  @override
  void dispose() {
    _linkSub?.cancel();
    super.dispose();
  }

  // ── Build ────────────────────────────────────────────────────────────────

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: HipsterColors.bgMint,
      appBar: _buildAppBar(),
      // TODO: Check buildBody scrollview working or not ?
      body: _buildBody(),
    );
  }

  AppBar _buildAppBar() {
    return AppBar(
      title: Row(
        children: [
          Text(
            AppStrings.appName,
            style: GoogleFonts.poppins(
              fontSize: 20,
              fontWeight: FontWeight.w700,
              color: HipsterColors.teal,
              letterSpacing: 1.2,
            ),
          ),
          Text(
            AppStrings.appNameSuffix,
            style: GoogleFonts.poppins(
              fontSize: 20,
              fontWeight: FontWeight.w300,
              color: HipsterColors.textOnDark,
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildBody() {
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 28),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const SizedBox(height: 52),
          Text(
            AppStrings.homeTitle,
            style: GoogleFonts.poppins(
              fontSize: 36,
              fontWeight: FontWeight.w700,
              color: HipsterColors.textPrimary,
              height: 1.15,
            ),
          ),
          const SizedBox(height: 10),
          Text(
            AppStrings.sdkBadge,
            style: GoogleFonts.poppins(
              fontSize: 13,
              color: HipsterColors.textSecondary,
            ),
          ),
          const SizedBox(height: 56),
          RoleCard(
            icon: Icons.support_agent_rounded,
            title: AppStrings.roleAgent,
            subtitle: AppStrings.agentSubtitle,
            filled: true,
            onTap: () => Navigator.push(
              context,
              MaterialPageRoute(builder: (_) => const AgentScreen()),
            ),
          ),
          const SizedBox(height: 16),
          RoleCard(
            icon: Icons.person_rounded,
            title: AppStrings.roleClient,
            subtitle: AppStrings.clientSubtitle,
            filled: false,
            onTap: () => Navigator.push(
              context,
              MaterialPageRoute(builder: (_) => const ClientScreen()),
            ),
          ),
          const Spacer(),
          Center(
            child: Text(
              AppStrings.appFooter,
              style: GoogleFonts.poppins(
                fontSize: 11,
                color: HipsterColors.textMuted,
                letterSpacing: 0.5,
              ),
            ),
          ),
          const SizedBox(height: 20),
        ],
      ),
    );
  }
}
