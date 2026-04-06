import 'package:avcall/core/constants/app_strings.dart';
import 'package:dio/dio.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:google_fonts/google_fonts.dart';

import '../../../core/constants/app_constants.dart';
import '../../../core/theme/app_theme.dart';
import '../models/meeting_models.dart';
import '../services/api_service.dart';
import '../widgets/error_banner.dart';
import '../widgets/role_badge.dart';
import 'call_screen.dart';

class ClientScreen extends StatefulWidget {
  /// Pre-filled when the app is cold-started via a deep link URI.
  final String? initialDeepLinkData;

  const ClientScreen({super.key, this.initialDeepLinkData});

  @override
  State<ClientScreen> createState() => _ClientScreenState();
}

class _ClientScreenState extends State<ClientScreen> {
  late final TextEditingController _controller;
  bool _loading = false;
  String? _error;

  @override
  void initState() {
    super.initState();
    _controller = TextEditingController(text: widget.initialDeepLinkData ?? '');
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  // ── Actions ────────────────────────────────────────────────────────────────

  Future<void> _pasteFromClipboard() async {
    final data = await Clipboard.getData(Clipboard.kTextPlain);
    if (data?.text != null) {
      _controller.text = data!.text!;
      setState(() => _error = null);
    }
  }

  Future<void> _joinMeeting() async {
    final raw = _controller.text.trim();
    if (raw.isEmpty) {
      setState(() => _error = AppStrings.emptyLinkError);
      return;
    }

    setState(() {
      _loading = true;
      _error = null;
    });

    try {
      // Accept all three formats:
      //  1. GitHub Pages share link: https://satyabratanayak.github.io/hipster-join/?data=eyJ...
      //  2. TinyURL short link:      https://tinyurl.com/xxxxxxxx (handled by redirect, arrives as format 1)
      //  3. Direct deep link:        hipstercall://join?data=...
      //  4. Raw Base64 string
      String encoded = raw;
      if (raw.startsWith(AppConstants.shareBaseUrl)) {
        final uri = Uri.parse(raw);
        encoded = uri.queryParameters[AppConstants.deepLinkDataParam] ?? raw;
      } else if (raw.startsWith('${AppConstants.deepLinkScheme}://')) {
        final uri = Uri.parse(raw);
        encoded = uri.queryParameters[AppConstants.deepLinkDataParam] ?? raw;
      }

      final payload = DeepLinkPayload.fromBase64(encoded);
      final meeting = payload.meeting;
      final attendee = await ApiService.getClientToken(meeting.meetingId);

      if (!mounted) return;
      Navigator.push(
        context,
        MaterialPageRoute(
          builder: (_) => CallScreen(
            meeting: meeting,
            attendee: attendee,
            role: AppStrings.roleClient,
          ),
        ),
      );
    } catch (e) {
      setState(() => _error = _friendlyError(e));
    } finally {
      if (mounted) setState(() => _loading = false);
    }
  }

  String _friendlyError(Object e) {
    // DioException.message is already a clean string mapped by _ErrorInterceptor.
    if (e is DioException && (e.message?.isNotEmpty ?? false)) {
      return e.message!;
    }
    // Fallback for non-Dio errors (e.g. FormatException from bad deep link).
    final msg = e.toString().toLowerCase();
    if (msg.contains('socketexception') ||
        msg.contains('network') ||
        msg.contains('connection')) {
      return 'No internet connection. Please check your network and try again.';
    }
    if (msg.contains('timeout')) return 'Request timed out. Please try again.';
    if (msg.contains('formatexception') ||
        msg.contains('invalid') ||
        msg.contains('bad state')) {
      return 'The invite link appears to be invalid or corrupted. Please ask the agent to share a new link.';
    }
    if (msg.contains('404') || msg.contains('not found')) {
      return 'This meeting no longer exists. Please ask the agent to create a new one.';
    }
    if (msg.contains('401') ||
        msg.contains('403') ||
        msg.contains('unauthorized')) {
      return 'Access denied. Please ask the agent to share a fresh invite link.';
    }
    if (msg.contains('500') || msg.contains('server')) {
      return 'Something went wrong on our end. Please try again in a moment.';
    }
    return 'Unable to join the meeting. Please try again.';
  }

  // ── Build ──────────────────────────────────────────────────────────────────

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: HipsterColors.bgMint,
      appBar: AppBar(
        title: const Text(AppStrings.clientPageTitle),
        leading: IconButton(
          icon: const Icon(Icons.arrow_back_ios_rounded, size: 18),
          onPressed: () => Navigator.pop(context),
        ),
      ),
      body: SafeArea(
        child: SingleChildScrollView(
          padding: const EdgeInsets.all(24),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              const SizedBox(height: 8),
              const Center(
                child: RoleBadge(
                  icon: Icons.person_rounded,
                  label: AppStrings.roleClient,
                ),
              ),
              const SizedBox(height: 28),
              _buildHeadline(),
              const SizedBox(height: 36),
              _buildLinkField(),
              if (_error != null) ...[
                const SizedBox(height: 12),
                ErrorBanner(message: _error!, margin: EdgeInsets.zero),
              ],
              const SizedBox(height: 24),
              _buildJoinButton(),
            ],
          ),
        ),
      ),
    );
  }

  // ── Sub-sections ──────────────────────────────────────────────────────────

  Widget _buildHeadline() {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          AppStrings.clientHeadline,
          style: GoogleFonts.poppins(
            fontSize: 28,
            fontWeight: FontWeight.w700,
            color: HipsterColors.textPrimary,
            height: 1.2,
          ),
        ),
        const SizedBox(height: 8),
        Text(
          AppStrings.clientSubheadline,
          style: GoogleFonts.poppins(
            fontSize: 13,
            color: HipsterColors.textSecondary,
          ),
        ),
      ],
    );
  }

  Widget _buildLinkField() {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Row(
          mainAxisAlignment: MainAxisAlignment.spaceBetween,
          children: [
            Text(
              AppStrings.joinCallLabel,
              style: GoogleFonts.poppins(
                fontSize: 12,
                fontWeight: FontWeight.w600,
                color: HipsterColors.textPrimary,
              ),
            ),
            TextButton.icon(
              onPressed: _loading ? null : _pasteFromClipboard,
              icon: const Icon(Icons.content_paste_rounded, size: 14),
              label: const Text(AppStrings.pasteBtn),
              style: TextButton.styleFrom(
                padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
                tapTargetSize: MaterialTapTargetSize.shrinkWrap,
              ),
            ),
          ],
        ),
        const SizedBox(height: 8),
        TextField(
          controller: _controller,
          maxLines: 4,
          enabled: !_loading,
          style: GoogleFonts.poppins(
            fontSize: 12,
            color: HipsterColors.textPrimary,
          ),
          decoration: const InputDecoration(hintText: AppStrings.joinHintText),
        ),
      ],
    );
  }

  Widget _buildJoinButton() {
    return SizedBox(
      height: 52,
      child: ElevatedButton.icon(
        onPressed: _loading ? null : _joinMeeting,
        icon: _loading
            ? const SizedBox(
                height: 18,
                width: 18,
                child: CircularProgressIndicator(
                  strokeWidth: 2,
                  color: HipsterColors.textOnDark,
                ),
              )
            : const Icon(Icons.call_rounded, size: 18),
        label: const Text(AppStrings.joinCallBtnLabel),
      ),
    );
  }
}
